// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Testing

@Suite("GlobalStateContainer: storing and reading values", .timeLimit(.minutes(1)))
struct GlobalStateContainerTests {
    @Test("An unwritten key reads as its default")
    func unwrittenReadsDefault() {
        let sut = GlobalStateContainer()
        let expected = 3

        let actual = sut[\.retryLimit]

        #expect(actual == expected)
    }

    @Test("A written key reads back the written value")
    func writeThenRead() {
        let sut = GlobalStateContainer()
        let expected = 5

        sut.set(\.retryLimit, to: expected)

        #expect(sut[\.retryLimit] == expected)
    }

    @Test("Two written keys each read back unchanged")
    func twoKeys() {
        let sut = GlobalStateContainer()
        let expectedRetryLimit = 5
        let expectedUserName: String? = "Ada"

        sut.set(\.retryLimit, to: expectedRetryLimit)
        sut.set(\.userName, to: expectedUserName)

        #expect(sut[\.retryLimit] == expectedRetryLimit)
        #expect(sut[\.userName] == expectedUserName)
    }

    @Test("Writing one key leaves another key at its default")
    func writeLeavesOthers() {
        let sut = GlobalStateContainer()
        let expected = 30

        sut.set(\.retryLimit, to: 5)

        #expect(sut[\.timeoutSeconds] == expected)
    }

    @Test("The last write to a key wins")
    func lastWriteWins() {
        let sut = GlobalStateContainer()
        let expected = 7

        sut.set(\.retryLimit, to: 5)
        sut.set(\.retryLimit, to: expected)

        #expect(sut[\.retryLimit] == expected)
    }

    @Test("Writing the default value reads it back")
    func writeDefault() {
        let sut = GlobalStateContainer()
        let expected = 3

        sut.set(\.retryLimit, to: 9)
        sut.set(\.retryLimit, to: expected)

        #expect(sut[\.retryLimit] == expected)
    }

    @Test("Writing nil to an optional key reads back nil")
    func writeNil() {
        let sut = GlobalStateContainer()

        sut.set(\.userName, to: "Ada")
        sut.set(\.userName, to: nil)

        #expect(sut[\.userName] == nil)
    }

    @Test("Separate containers keep separate values")
    func containersAreIndependent() {
        let first = GlobalStateContainer()
        let second = GlobalStateContainer()
        let expectedFirst = 5
        let expectedSecond = 3

        first.set(\.retryLimit, to: expectedFirst)

        #expect(first[\.retryLimit] == expectedFirst)
        #expect(second[\.retryLimit] == expectedSecond)
    }

    @Test("Concurrent writes to one key leave one of the written values")
    func concurrentWrites() async {
        let sut = GlobalStateContainer()
        let written = Set(1 ... 100)

        let reads = await withTaskGroup(of: Int.self, returning: [Int].self) { group in
            for value in written {
                group.addTask {
                    sut.set(\.retryLimit, to: value)
                    return sut[\.retryLimit]
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }

        #expect(reads.allSatisfy(written.contains))
        #expect(written.contains(sut[\.retryLimit]))
    }
}

private struct RetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct TimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

private struct UserNameKey: GlobalStateKey {
    static let defaultValue: String? = nil
}

extension GlobalStateValues {
    fileprivate var retryLimit: Int {
        get { self[RetryLimitKey.self] }
        set { self[RetryLimitKey.self] = newValue }
    }

    fileprivate var timeoutSeconds: Int {
        get { self[TimeoutSecondsKey.self] }
        set { self[TimeoutSecondsKey.self] = newValue }
    }

    fileprivate var userName: String? {
        get { self[UserNameKey.self] }
        set { self[UserNameKey.self] = newValue }
    }
}
