// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Testing

@Suite("GlobalStateContainer: removing a value")
struct RemoveValueTests {
    @Test("Removing a child's override reads the parent's value again")
    func childFallsBackToParent() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expected = 5
        parent.set(\.removableRetryLimit, to: expected)
        sut.set(\.removableRetryLimit, to: 1)

        sut.removeValue(at: \.removableRetryLimit)

        #expect(sut[\.removableRetryLimit] == expected)
    }

    @Test("Removing a key at the root reads the key's default")
    func rootFallsBackToDefault() {
        let sut = GlobalStateContainer()
        let expected = 3
        sut.set(\.removableRetryLimit, to: 5)

        sut.removeValue(at: \.removableRetryLimit)

        #expect(sut[\.removableRetryLimit] == expected)
    }

    @Test("Removing a key the container never set changes nothing")
    func removingUnsetKeyChangesNothing() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expectedRetryLimit = 5
        let expectedTimeout = 60
        parent.set(\.removableRetryLimit, to: expectedRetryLimit)
        sut.set(\.removableTimeoutSeconds, to: expectedTimeout)

        sut.removeValue(at: \.removableRetryLimit)

        #expect(sut[\.removableRetryLimit] == expectedRetryLimit)
        #expect(sut[\.removableTimeoutSeconds] == expectedTimeout)
        #expect(parent[\.removableRetryLimit] == expectedRetryLimit)
    }

    @Test("Removing one key leaves the container's other keys")
    func removingOneKeepsOthers() {
        let sut = GlobalStateContainer()
        let expectedRetryLimit = 3
        let expectedTimeout = 60
        sut.set(\.removableRetryLimit, to: 5)
        sut.set(\.removableTimeoutSeconds, to: expectedTimeout)

        sut.removeValue(at: \.removableRetryLimit)

        #expect(sut[\.removableRetryLimit] == expectedRetryLimit)
        #expect(sut[\.removableTimeoutSeconds] == expectedTimeout)
    }

    @Test("Removing a child's override leaves the parent's value")
    func parentKeepsItsValue() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expected = 5
        parent.set(\.removableRetryLimit, to: expected)
        sut.set(\.removableRetryLimit, to: 1)

        sut.removeValue(at: \.removableRetryLimit)

        #expect(parent[\.removableRetryLimit] == expected)
    }

    @Test("Removing the parent's value leaves a child's override")
    func childKeepsItsOverride() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected = 1
        parent.set(\.removableRetryLimit, to: 5)
        child.set(\.removableRetryLimit, to: expected)

        parent.removeValue(at: \.removableRetryLimit)

        #expect(child[\.removableRetryLimit] == expected)
    }

    @Test("A key can be written again after it is removed")
    func writeAfterRemove() {
        let sut = GlobalStateContainer()
        let expected = 9
        sut.set(\.removableRetryLimit, to: 5)
        sut.removeValue(at: \.removableRetryLimit)

        sut.set(\.removableRetryLimit, to: expected)

        #expect(sut[\.removableRetryLimit] == expected)
    }

    @Test("Removing an optional key written as nil reads the parent's value")
    func removeNilOverride() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expected: String? = "Ada"
        parent.set(\.removableUserName, to: expected)
        sut.set(\.removableUserName, to: nil)

        sut.removeValue(at: \.removableUserName)

        #expect(sut[\.removableUserName] == expected)
    }
}

private struct RemovableRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct RemovableTimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

private struct RemovableUserNameKey: GlobalStateKey {
    static let defaultValue: String? = nil
}

extension GlobalStateValues {
    fileprivate var removableRetryLimit: Int {
        get { self[RemovableRetryLimitKey.self] }
        set { self[RemovableRetryLimitKey.self] = newValue }
    }

    fileprivate var removableTimeoutSeconds: Int {
        get { self[RemovableTimeoutSecondsKey.self] }
        set { self[RemovableTimeoutSecondsKey.self] = newValue }
    }

    fileprivate var removableUserName: String? {
        get { self[RemovableUserNameKey.self] }
        set { self[RemovableUserNameKey.self] = newValue }
    }
}
