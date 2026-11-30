// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Testing

@Suite("GlobalStateValues: reading keys nobody has set")
struct GlobalStateValuesTests {
    @Test("An unset key reads as its defaultValue")
    func unsetKeyReadsDefault() {
        let values = GlobalStateValues()
        let expected = 3

        let actual = values[RetryLimitKey.self]

        #expect(actual == expected)
    }

    @Test("A key's computed property reads it by key path")
    func readByKeyPath() {
        let values = GlobalStateValues()
        let keyPath: KeyPath<GlobalStateValues, Int> = \.retryLimit
        let expected = 3

        let actual = values[keyPath: keyPath]

        #expect(actual == expected)
    }

    @Test("Keys with the same Value type each read their own default")
    func keysAreDistinct() {
        let values = GlobalStateValues()
        let expectedRetryLimit = 3
        let expectedTimeoutSeconds = 30

        let actualRetryLimit = values[RetryLimitKey.self]
        let actualTimeoutSeconds = values[TimeoutSecondsKey.self]

        #expect(actualRetryLimit == expectedRetryLimit)
        #expect(actualTimeoutSeconds == expectedTimeoutSeconds)
    }

    @Test("A nil default reads as nil")
    func nilDefault() {
        let values = GlobalStateValues()

        let actual = values[UserNameKey.self]

        #expect(actual == nil)
    }

    @Test("An empty default reads as empty")
    func emptyDefault() {
        let values = GlobalStateValues()
        let expected: [String] = []

        let actual = values[FeatureFlagsKey.self]

        #expect(actual == expected)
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

private struct FeatureFlagsKey: GlobalStateKey {
    static let defaultValue: [String] = []
}

extension GlobalStateValues {
    fileprivate var retryLimit: Int { self[RetryLimitKey.self] }
}
