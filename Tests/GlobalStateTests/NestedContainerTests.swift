// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Testing

@Suite("GlobalStateContainer: nested containers")
struct NestedContainerTests {
    @Test("A child with nothing written reads every key as its default")
    func emptyChildReadsDefault() {
        let parent = GlobalStateContainer()
        let sut = GlobalStateContainer(parent: parent)
        let expected = 3

        let actual = sut[\.nestedRetryLimit]

        #expect(actual == expected)
    }

    @Test("A key set on the parent reads the same from a child and a grandchild")
    func inheritedThroughGenerations() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let grandchild = GlobalStateContainer(parent: child)
        let expected = 5

        parent.set(\.nestedRetryLimit, to: expected)

        #expect(child[\.nestedRetryLimit] == expected)
        #expect(grandchild[\.nestedRetryLimit] == expected)
    }

    @Test("An override in the child leaves the parent reading its own value")
    func overrideStaysInChild() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expectedParent = 5
        let expectedChild = 1
        parent.set(\.nestedRetryLimit, to: expectedParent)

        child.set(\.nestedRetryLimit, to: expectedChild)

        #expect(child[\.nestedRetryLimit] == expectedChild)
        #expect(parent[\.nestedRetryLimit] == expectedParent)
    }

    @Test("An override in the child leaves an unset parent at the default")
    func overrideLeavesParentDefault() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected = 3

        child.set(\.nestedRetryLimit, to: 1)

        #expect(parent[\.nestedRetryLimit] == expected)
    }

    @Test("A child without an override reads the parent's value written after the child was made")
    func laterParentWriteReachesChild() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        parent.set(\.nestedRetryLimit, to: 5)
        let expected = 8

        parent.set(\.nestedRetryLimit, to: expected)

        #expect(child[\.nestedRetryLimit] == expected)
    }

    @Test("A child's override wins over a later write to the parent")
    func overrideWinsOverLaterParentWrite() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected = 1
        child.set(\.nestedRetryLimit, to: expected)

        parent.set(\.nestedRetryLimit, to: 8)

        #expect(child[\.nestedRetryLimit] == expected)
    }

    @Test("A child inherits its parent's value for an optional key")
    func optionalInherited() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected: String? = "Ada"

        parent.set(\.nestedUserName, to: expected)

        #expect(child[\.nestedUserName] == expected)
    }

    @Test("A child's nil override hides the parent's value")
    func nilOverride() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        parent.set(\.nestedUserName, to: "Ada")

        child.set(\.nestedUserName, to: nil)

        #expect(child[\.nestedUserName] == nil)
    }

    @Test("An override in one sibling is not seen by the other")
    func siblingsAreIsolated() {
        let parent = GlobalStateContainer()
        let first = GlobalStateContainer(parent: parent)
        let second = GlobalStateContainer(parent: parent)
        let expectedFirst = 1
        let expectedSecond = 5
        parent.set(\.nestedRetryLimit, to: expectedSecond)

        first.set(\.nestedRetryLimit, to: expectedFirst)

        #expect(first[\.nestedRetryLimit] == expectedFirst)
        #expect(second[\.nestedRetryLimit] == expectedSecond)
    }

    @Test("A grandchild reads the nearest ancestor's override")
    func nearestAncestorWins() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let grandchild = GlobalStateContainer(parent: child)
        let expected = 1
        parent.set(\.nestedRetryLimit, to: 5)

        child.set(\.nestedRetryLimit, to: expected)

        #expect(grandchild[\.nestedRetryLimit] == expected)
    }

    @Test("A grandchild skips an ancestor that hasn't written the key")
    func skipsUnwrittenAncestor() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let grandchild = GlobalStateContainer(parent: child)
        let expectedTimeout = 60
        let expectedRetryLimit = 1
        parent.set(\.nestedTimeoutSeconds, to: expectedTimeout)

        child.set(\.nestedRetryLimit, to: expectedRetryLimit)

        #expect(grandchild[\.nestedTimeoutSeconds] == expectedTimeout)
        #expect(grandchild[\.nestedRetryLimit] == expectedRetryLimit)
    }

    @Test("A child keeps its parent alive")
    func childKeepsParentAlive() {
        let expected = 5
        // The parent is made inside the closure, so nothing but the child holds it.
        let child = GlobalStateContainer(parent: {
            let parent = GlobalStateContainer()
            parent.set(\.nestedRetryLimit, to: expected)
            return parent
        }())

        let actual = child[\.nestedRetryLimit]

        #expect(actual == expected)
    }
}

private struct NestedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct NestedTimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

private struct NestedUserNameKey: GlobalStateKey {
    static let defaultValue: String? = nil
}

extension GlobalStateValues {
    fileprivate var nestedRetryLimit: Int {
        get { self[NestedRetryLimitKey.self] }
        set { self[NestedRetryLimitKey.self] = newValue }
    }

    fileprivate var nestedTimeoutSeconds: Int {
        get { self[NestedTimeoutSecondsKey.self] }
        set { self[NestedTimeoutSecondsKey.self] = newValue }
    }

    fileprivate var nestedUserName: String? {
        get { self[NestedUserNameKey.self] }
        set { self[NestedUserNameKey.self] = newValue }
    }
}
