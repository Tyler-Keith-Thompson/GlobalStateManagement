// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.
//
// Every resolution here runs inside a DependencyInjection container: while any test's
// withTestContainer is open, a resolution with no container at all crashes.

import DependencyInjection
import GlobalState
import Testing

@Suite("GlobalStateContainer's static members: the shared root", .timeLimit(.minutes(1)))
struct SharedRootTests {
    @Test("A static write is read back from the container the factory resolves")
    func staticWriteReachesResolvedRoot() {
        let expected = 5

        let actual = withTestContainer(defaults: .globalState) {
            GlobalStateContainer.set(\.sharedRetryLimit, to: expected)
            return Container.globalStateContainer()[\.sharedRetryLimit]
        }

        #expect(actual == expected)
    }

    @Test("A static read returns what was written to the container the factory resolves")
    func staticReadSeesResolvedRoot() {
        let expected = 6

        let actual = withTestContainer(defaults: .globalState) {
            Container.globalStateContainer().set(\.sharedRetryLimit, to: expected)
            return GlobalStateContainer[\.sharedRetryLimit]
        }

        #expect(actual == expected)
    }

    @Test("A static read of an unwritten key returns its default")
    func staticReadOfUnwrittenKeyIsDefault() {
        let expected = 3

        let actual = withTestContainer(defaults: .globalState) {
            GlobalStateContainer[\.sharedRetryLimit]
        }

        #expect(actual == expected)
    }

    @Test("Two tests running at once each read only what they wrote through the static members")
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
                    GlobalStateContainer.set(\.sharedRetryLimit, to: expectedFirst)
                    firstWrote.finish()
                    for await _ in secondWritten {}
                    return (0, GlobalStateContainer[\.sharedRetryLimit])
                }
            }
            group.addTask {
                await withTestContainer(defaults: .globalState) {
                    GlobalStateContainer.set(\.sharedRetryLimit, to: expectedSecond)
                    secondWrote.finish()
                    for await _ in firstWritten {}
                    return (1, GlobalStateContainer[\.sharedRetryLimit])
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

    @Test("A child of the shared root inherits a static write")
    func childInheritsStaticWrite() {
        let expected = 8

        let actual = withTestContainer(defaults: .globalState) {
            let child = GlobalStateContainer(parent: Container.globalStateContainer())
            GlobalStateContainer.set(\.sharedRetryLimit, to: expected)
            return child[\.sharedRetryLimit]
        }

        #expect(actual == expected)
    }
}

private struct SharedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate var sharedRetryLimit: Int {
        get { self[SharedRetryLimitKey.self] }
        set { self[SharedRetryLimitKey.self] = newValue }
    }
}
