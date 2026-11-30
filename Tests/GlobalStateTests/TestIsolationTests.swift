// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.
//
// Every resolution here runs inside a DependencyInjection container: while any test's
// withTestContainer is open, a resolution with no container at all crashes, so the production
// tests use withNestedContainer, which resolves with the production resolver and scope.

import DependencyInjection
import GlobalState
import Testing

@Suite("Container.globalStateContainer: a root per test", .timeLimit(.minutes(1)))
struct TestIsolationTests {
    @Test("Two tests running at once each read only the value they set in their own test container")
    func concurrentTestsReadTheirOwnValue() async {
        let expectedFirst = 1
        let expectedSecond = 2
        let expected = [expectedFirst, expectedSecond]
        // Each side finishes its stream once it has written, and waits for the other's to finish
        // before reading, so both writes land before either read.
        let (firstWritten, firstWrote) = AsyncStream<Never>.makeStream()
        let (secondWritten, secondWrote) = AsyncStream<Never>.makeStream()

        let actual = await withTaskGroup(of: (Int, Int).self) { group in
            group.addTask {
                await withTestContainer(defaults: .globalState) {
                    Container.globalStateContainer().set(\.isolatedRetryLimit, to: expectedFirst)
                    firstWrote.finish()
                    for await _ in secondWritten {}
                    return (0, Container.globalStateContainer()[\.isolatedRetryLimit])
                }
            }
            group.addTask {
                await withTestContainer(defaults: .globalState) {
                    Container.globalStateContainer().set(\.isolatedRetryLimit, to: expectedSecond)
                    secondWrote.finish()
                    for await _ in firstWritten {}
                    return (1, Container.globalStateContainer()[\.isolatedRetryLimit])
                }
            }
            var read = [0, 0]
            for await (side, value) in group {
                read[side] = value
            }
            return read
        }

        #expect(actual == expected)
    }

    @Test("A value set in a test container is gone once the block ends")
    func valueDoesNotOutliveTestContainer() {
        let expected = 3
        withTestContainer(defaults: .globalState) {
            Container.globalStateContainer().set(\.isolatedRetryLimit, to: 7)
        }

        let actual = withTestContainer(defaults: .globalState) {
            return Container.globalStateContainer()[\.isolatedRetryLimit]
        }

        #expect(actual == expected)
    }

    @Test("Two test containers resolve different roots with no setup")
    func testContainersGetTheirOwnRoot() {
        let first = withTestContainer(defaults: .globalState) { Container.globalStateContainer() }
        let second = withTestContainer(defaults: .globalState) { Container.globalStateContainer() }

        #expect(first !== second)
    }

    @Test("Within one test container, two resolutions return the same root")
    func testContainerSharesOneRoot() {
        let (first, second) = withTestContainer(defaults: .globalState) {
            (Container.globalStateContainer(), Container.globalStateContainer())
        }

        #expect(first === second)
    }

    @Test("A test container resolves the container the test registers")
    func registeredContainerIsResolved() {
        let start = GlobalStateContainer()
        let expected = 1
        start.set(\.isolatedRetryLimit, to: expected)

        let actual = withTestContainer(defaults: .globalState) {
            Container.globalStateContainer.register { GlobalStateContainer(parent: start) }
            return Container.globalStateContainer()[\.isolatedRetryLimit]
        }

        #expect(actual == expected)
    }

    @Test("Outside any test container, two resolutions return the same root")
    func productionSharesOneRoot() {
        let (first, second) = withNestedContainer {
            (Container.globalStateContainer(), Container.globalStateContainer())
        }

        #expect(first === second)
    }

    @Test("Outside any test container, a value set survives when no caller holds the root")
    func productionRootOutlivesItsHolders() {
        let expected = 9

        let actual = withNestedContainer {
            Container.globalStateContainer().set(\.isolatedTimeoutSeconds, to: expected)
            return Container.globalStateContainer()[\.isolatedTimeoutSeconds]
        }

        #expect(actual == expected)
    }
}

private struct IsolatedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct IsolatedTimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

extension GlobalStateValues {
    fileprivate var isolatedRetryLimit: Int {
        get { self[IsolatedRetryLimitKey.self] }
        set { self[IsolatedRetryLimitKey.self] = newValue }
    }

    fileprivate var isolatedTimeoutSeconds: Int {
        get { self[IsolatedTimeoutSecondsKey.self] }
        set { self[IsolatedTimeoutSecondsKey.self] = newValue }
    }
}
