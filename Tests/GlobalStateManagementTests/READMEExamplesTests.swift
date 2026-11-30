// The README's examples, verbatim, so the README cannot drift from the code.

import GlobalStateManagement
import Testing

struct RetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    var retryLimit: Int { self[RetryLimitKey.self] }
}

@Suite("README examples")
struct READMEExamplesTests {
    @Test("Usage")
    func usage() {
        let values = GlobalStateValues()
        let expected = 3

        let actual = values.retryLimit

        #expect(actual == expected)
    }
}
