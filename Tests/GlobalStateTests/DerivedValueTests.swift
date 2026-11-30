import GlobalState
import Synchronization
import Testing

@Suite("Derived values: get-only properties over other keys")
struct DerivedValueTests {
    @Test("Reading a derived value transforms its source's current value")
    func readsTransformedSource() {
        let sut = GlobalStateContainer()
        sut.set(\.derivedLimit, to: 4)
        let expected = 8

        let actual = sut[\.doubledLimit]

        #expect(actual == expected)
    }

    @Test("Observing a derived value fires with the new derived value when its source changes")
    func observerSeesSourceWrite() {
        let sut = GlobalStateContainer()
        let received = DerivedReceived()
        let expected = [8, 10]
        let observation = sut.observe(\.doubledLimit) { received.append($0) }

        sut.set(\.derivedLimit, to: 4)
        sut.set(\.derivedLimit, to: 5)

        let actual = received.values
        #expect(actual == expected)
        observation.cancel()
    }

    @Test("A write to the source in an ancestor fires a child's observer of the derived value")
    func observerSeesAncestorWrite() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let received = DerivedReceived()
        let expected = [14]
        let observation = sut.observe(\.doubledLimit) { received.append($0) }

        parent.set(\.derivedLimit, to: 7)

        let actual = received.values
        #expect(actual == expected)
        observation.cancel()
    }

    @Test("A write to the source in an ancestor doesn't fire a child that overrides the source")
    func overriddenSourceStaysQuiet() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        sut.set(\.derivedLimit, to: 2)
        let received = DerivedReceived()
        let expected: [Int] = []
        let observation = sut.observe(\.doubledLimit) { received.append($0) }

        parent.set(\.derivedLimit, to: 7)

        let actual = received.values
        #expect(actual == expected)
        observation.cancel()
    }

    @Test("A write to one source of a value derived from two keys fires its observer once")
    func twoSourcesFireOncePerWrite() {
        let sut = GlobalStateContainer()
        let received = DerivedReceived()
        let expected = [4 + 30, 4 + 45]
        let observation = sut.observe(\.limitPlusTimeout) { received.append($0) }

        sut.set(\.derivedLimit, to: 4)
        sut.set(\.derivedTimeout, to: 45)

        let actual = received.values
        #expect(actual == expected)
        observation.cancel()
    }
}

/// The values an observer was told, in order.
private final class DerivedReceived: Sendable {
    private let recorded = Mutex<[Int]>([])

    var values: [Int] {
        recorded.withLock { $0 }
    }

    func append(_ value: Int) {
        recorded.withLock { $0.append(value) }
    }
}

private struct DerivedLimitKey: GlobalStateKey {
    static let defaultValue = 1
}

private struct DerivedTimeoutKey: GlobalStateKey {
    static let defaultValue = 30
}

extension GlobalStateValues {
    fileprivate var derivedLimit: Int {
        get { self[DerivedLimitKey.self] }
        set { self[DerivedLimitKey.self] = newValue }
    }

    fileprivate var derivedTimeout: Int {
        get { self[DerivedTimeoutKey.self] }
        set { self[DerivedTimeoutKey.self] = newValue }
    }

    fileprivate var doubledLimit: Int {
        derivedLimit * 2
    }

    fileprivate var limitPlusTimeout: Int {
        derivedLimit + derivedTimeout
    }
}
