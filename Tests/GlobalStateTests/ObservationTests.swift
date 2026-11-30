// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Synchronization
import Testing

@Suite("GlobalStateContainer: observing a value")
struct ObservationTests {
    @Test("An observer receives each written value, in order")
    func receivesWritesInOrder() {
        let sut = GlobalStateContainer()
        let received = Received()
        let expected = [5, 8]
        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }

        sut.set(\.observedRetryLimit, to: 5)
        sut.set(\.observedRetryLimit, to: 8)

        #expect(received.values == expected)
        observation.cancel()
    }

    @Test("Observing doesn't deliver the current value")
    func noInitialValue() {
        let sut = GlobalStateContainer()
        let received = Received()
        sut.set(\.observedRetryLimit, to: 5)

        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("An observer on a child receives a value written on the parent")
    func childReceivesParentWrite() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let received = Received()
        let expected = [5]
        let observation = child.observe(\.observedRetryLimit) { received.append($0) }

        parent.set(\.observedRetryLimit, to: 5)

        #expect(received.values == expected)
        observation.cancel()
    }

    @Test("An observer on a grandchild receives a value written on the root")
    func grandchildReceivesRootWrite() {
        let root = GlobalStateContainer()
        let child = GlobalStateContainer(parent: root)
        let grandchild = GlobalStateContainer(parent: child)
        let received = Received()
        let expected = [5]
        let observation = grandchild.observe(\.observedRetryLimit) { received.append($0) }

        root.set(\.observedRetryLimit, to: 5)

        #expect(received.values == expected)
        observation.cancel()
    }

    @Test("An observer on a child that overrides the key receives nothing when the parent writes")
    func overrideHidesParentWrite() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let received = Received()
        child.set(\.observedRetryLimit, to: 1)
        let observation = child.observe(\.observedRetryLimit) { received.append($0) }

        parent.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("An override between the observer and the writer hides the write")
    func middleOverrideHidesRootWrite() {
        let root = GlobalStateContainer()
        let child = GlobalStateContainer(parent: root)
        let grandchild = GlobalStateContainer(parent: child)
        let received = Received()
        child.set(\.observedRetryLimit, to: 1)
        let observation = grandchild.observe(\.observedRetryLimit) { received.append($0) }

        root.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("An observer on a parent receives nothing when a child writes")
    func parentIgnoresChildWrite() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let received = Received()
        let observation = parent.observe(\.observedRetryLimit) { received.append($0) }

        child.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("An observer of one key receives nothing when another key is written")
    func otherKeyIgnored() {
        let sut = GlobalStateContainer()
        let received = Received()
        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }

        sut.set(\.observedTimeoutSeconds, to: 60)

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("An observer receives nothing after it is cancelled")
    func cancelStops() {
        let sut = GlobalStateContainer()
        let received = Received()
        let expected = [5]
        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }
        sut.set(\.observedRetryLimit, to: 5)

        observation.cancel()
        sut.set(\.observedRetryLimit, to: 8)

        #expect(received.values == expected)
    }

    @Test("A cancelled child observer receives nothing from a later parent write")
    func cancelStopsInheritedChanges() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let received = Received()
        let observation = child.observe(\.observedRetryLimit) { received.append($0) }

        observation.cancel()
        parent.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
    }

    @Test("Cancelling twice changes nothing")
    func cancelTwice() {
        let sut = GlobalStateContainer()
        let received = Received()
        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }

        observation.cancel()
        observation.cancel()
        sut.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
    }

    @Test("Releasing the observation stops it")
    func releaseStops() {
        let sut = GlobalStateContainer()
        let received = Received()
        var observation: GlobalStateObservation? = sut.observe(\.observedRetryLimit) { received.append($0) }
        #expect(observation != nil)

        observation = nil
        sut.set(\.observedRetryLimit, to: 5)

        #expect(received.values.isEmpty)
    }

    @Test("Removing an override tells the observer the inherited value")
    func removalDelivers() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let received = Received()
        let expected = [5]
        parent.set(\.observedRetryLimit, to: 5)
        child.set(\.observedRetryLimit, to: 1)
        let observation = child.observe(\.observedRetryLimit) { received.append($0) }

        child.removeValue(at: \.observedRetryLimit)

        #expect(received.values == expected)
        observation.cancel()
    }

    @Test("Removing a key never written tells no one")
    func removingUnsetKeyIsSilent() {
        let sut = GlobalStateContainer()
        let received = Received()
        let observation = sut.observe(\.observedRetryLimit) { received.append($0) }

        sut.removeValue(at: \.observedRetryLimit)

        #expect(received.values.isEmpty)
        observation.cancel()
    }

    @Test("Two observers of one key each receive the value")
    func twoObservers() {
        let sut = GlobalStateContainer()
        let first = Received()
        let second = Received()
        let expected = [5]
        let firstObservation = sut.observe(\.observedRetryLimit) { first.append($0) }
        let secondObservation = sut.observe(\.observedRetryLimit) { second.append($0) }

        sut.set(\.observedRetryLimit, to: 5)

        #expect(first.values == expected)
        #expect(second.values == expected)
        firstObservation.cancel()
        secondObservation.cancel()
    }

    @Test("Cancelling one observer leaves the other observing")
    func cancelOneOfTwo() {
        let sut = GlobalStateContainer()
        let first = Received()
        let second = Received()
        let expected = [5]
        let firstObservation = sut.observe(\.observedRetryLimit) { first.append($0) }
        let secondObservation = sut.observe(\.observedRetryLimit) { second.append($0) }

        firstObservation.cancel()
        sut.set(\.observedRetryLimit, to: 5)

        #expect(first.values.isEmpty)
        #expect(second.values == expected)
        secondObservation.cancel()
    }

    @Test("A property over two keys tells its observer once per write, and on a write to either key")
    func propertyOverTwoKeys() {
        let sut = GlobalStateContainer()
        let received = Received()
        let expected = [5 + 30, 5 + 60]
        let observation = sut.observe(\.observedTotal) { received.append($0) }

        sut.set(\.observedTotal, to: 5)
        sut.set(\.observedTimeoutSeconds, to: 60)

        #expect(received.values == expected)
        observation.cancel()
    }

    @Test("An observer may write to the container it observes")
    func observerWrites() {
        let sut = GlobalStateContainer()
        let expected = 10
        let observation = sut.observe(\.observedRetryLimit) { value in
            sut.set(\.observedTimeoutSeconds, to: value * 2)
        }

        sut.set(\.observedRetryLimit, to: 5)

        #expect(sut[\.observedTimeoutSeconds] == expected)
        observation.cancel()
    }
}

/// The values an observer was told, in order.
private final class Received: Sendable {
    private let recorded = Mutex<[Int]>([])

    var values: [Int] {
        recorded.withLock { $0 }
    }

    func append(_ value: Int) {
        recorded.withLock { $0.append(value) }
    }
}

private struct ObservedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct ObservedTimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

extension GlobalStateValues {
    fileprivate var observedRetryLimit: Int {
        get { self[ObservedRetryLimitKey.self] }
        set { self[ObservedRetryLimitKey.self] = newValue }
    }

    fileprivate var observedTimeoutSeconds: Int {
        get { self[ObservedTimeoutSecondsKey.self] }
        set { self[ObservedTimeoutSecondsKey.self] = newValue }
    }

    // Reads both keys; a write sets the retry limit to the new value and rewrites the timeout
    // unchanged, so one write lands on two keys.
    fileprivate var observedTotal: Int {
        get { self[ObservedRetryLimitKey.self] + self[ObservedTimeoutSecondsKey.self] }
        set {
            self[ObservedRetryLimitKey.self] = newValue
            self[ObservedTimeoutSecondsKey.self] = self[ObservedTimeoutSecondsKey.self]
        }
    }
}
