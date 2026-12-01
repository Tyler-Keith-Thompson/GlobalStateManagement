// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.
//
// Each test reads the stream through its own iterator, from its own task, so a value it asks for
// next is already buffered or is the subscription's first read: no test waits on another task
// except the one that cancels a consumer, which waits on a stream the consumer finishes.

import GlobalState
import Synchronization
import Testing

@Suite("GlobalStateContainer: a key's values as a stream", .timeLimit(.minutes(1)))
struct ValueStreamTests {
    @Test("The stream yields the current value first, then each later write, in order")
    func currentValueThenWrites() async throws {
        let sut = GlobalStateContainer()
        sut.set(\.streamedRetryLimit, to: 5)
        let expected: [Int?] = [5, 8, 13]
        var iterator = sut.values(at: \.streamedRetryLimit).makeAsyncIterator()
        let first = try await iterator.next()

        sut.set(\.streamedRetryLimit, to: 8)
        sut.set(\.streamedRetryLimit, to: 13)

        let actual = [first, try await iterator.next(), try await iterator.next()]
        #expect(actual == expected)
    }

    @Test("A key never written yields its default first")
    func unwrittenKeyYieldsDefault() async throws {
        let sut = GlobalStateContainer()
        let expected: Int? = 3
        var iterator = sut.values(at: \.streamedRetryLimit).makeAsyncIterator()

        let actual = try await iterator.next()

        #expect(actual == expected)
    }

    @Test("A child's stream yields a parent's write the child doesn't override")
    func childYieldsParentWrite() async throws {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expected: [Int?] = [3, 5]
        var iterator = sut.values(at: \.streamedRetryLimit).makeAsyncIterator()
        let first = try await iterator.next()

        parent.set(\.streamedRetryLimit, to: 5)

        let actual = [first, try await iterator.next()]
        #expect(actual == expected)
    }

    @Test("A child's stream yields nothing for a parent's write the child overrides")
    func overrideHidesParentWrite() async throws {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        sut.set(\.streamedRetryLimit, to: 1)
        // The child's own write follows the parent's, so the parent's would come before it.
        let expected: [Int?] = [1, 2]
        var iterator = sut.values(at: \.streamedRetryLimit).makeAsyncIterator()
        let first = try await iterator.next()

        parent.set(\.streamedRetryLimit, to: 5)
        sut.set(\.streamedRetryLimit, to: 2)

        let actual = [first, try await iterator.next()]
        #expect(actual == expected)
    }

    @Test("Removing a child's override yields the parent's value")
    func removalYieldsInheritedValue() async throws {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        parent.set(\.streamedRetryLimit, to: 5)
        sut.set(\.streamedRetryLimit, to: 1)
        let expected: [Int?] = [1, 5]
        var iterator = sut.values(at: \.streamedRetryLimit).makeAsyncIterator()
        let first = try await iterator.next()

        sut.removeValue(at: \.streamedRetryLimit)

        let actual = [first, try await iterator.next()]
        #expect(actual == expected)
    }

    @Test("Each iteration starts with the value current when it subscribes")
    func eachIterationSubscribesAnew() async throws {
        let sut = GlobalStateContainer()
        let values = sut.values(at: \.streamedRetryLimit)
        let expected: [Int?] = [3, 5]
        var firstIterator = values.makeAsyncIterator()
        let first = try await firstIterator.next()

        sut.set(\.streamedRetryLimit, to: 5)
        var secondIterator = values.makeAsyncIterator()

        let actual = [first, try await secondIterator.next()]
        #expect(actual == expected)
    }

    @Test("Releasing the iterator stops observing the container")
    func releaseStopsObserving() async throws {
        let sut = GlobalStateContainer()
        let reads = ReadCounter()
        sut.set(\.streamReadCounter, to: reads)
        var iterator = Optional(sut.values(at: \.countedRetryLimit).makeAsyncIterator())
        _ = try await iterator?.next()
        let expected = reads.count

        iterator = nil
        sut.set(\.streamedRetryLimit, to: 5)

        let actual = reads.count
        #expect(actual == expected)
    }

    @Test("While the iterator is held, a write reads the value for the stream")
    func heldIteratorKeepsObserving() async throws {
        let sut = GlobalStateContainer()
        let reads = ReadCounter()
        sut.set(\.streamReadCounter, to: reads)
        var iterator = sut.values(at: \.countedRetryLimit).makeAsyncIterator()
        _ = try await iterator.next()
        let readsBeforeWrite = reads.count

        sut.set(\.streamedRetryLimit, to: 5)

        let actual = reads.count
        #expect(actual > readsBeforeWrite)
        _ = try await iterator.next()
    }

    @Test("Once a cancelled iterating task ends, nothing observes the container")
    func cancelStopsObserving() async throws {
        let sut = GlobalStateContainer()
        let reads = ReadCounter()
        sut.set(\.streamReadCounter, to: reads)
        // The consumer finishes this once it holds the first value, so the cancellation below
        // comes after it subscribed.
        let (subscribed, subscription) = AsyncStream<Never>.makeStream()
        let consumer = Task {
            for try await _ in sut.values(at: \.countedRetryLimit) {
                subscription.finish()
            }
        }
        for await _ in subscribed {}

        consumer.cancel()
        _ = await consumer.result
        let expected = reads.count
        sut.set(\.streamedRetryLimit, to: 5)

        let actual = reads.count
        #expect(actual == expected)
    }
}

// A class so a getter, which can't change the values it reads, can count into it.
/// How many times a counted property was read.
private final class ReadCounter: Sendable {
    private let recorded = Mutex(0)

    var count: Int {
        recorded.withLock { $0 }
    }

    func record() {
        recorded.withLock { $0 += 1 }
    }
}

private struct StreamedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct StreamReadCounterKey: GlobalStateKey {
    // Counts the reads of containers no test wrote a counter into (the key probes among them),
    // which no test asserts on.
    static let defaultValue = ReadCounter()
}

extension GlobalStateValues {
    fileprivate var streamedRetryLimit: Int {
        get { self[StreamedRetryLimitKey.self] }
        set { self[StreamedRetryLimitKey.self] = newValue }
    }

    fileprivate var streamReadCounter: ReadCounter {
        get { self[StreamReadCounterKey.self] }
        set { self[StreamReadCounterKey.self] = newValue }
    }

    // The retry limit, counting each read in the container's own counter, so a test sees whether
    // a write still makes the stream read the value.
    fileprivate var countedRetryLimit: Int {
        self[StreamReadCounterKey.self].record()
        return self[StreamedRetryLimitKey.self]
    }
}
