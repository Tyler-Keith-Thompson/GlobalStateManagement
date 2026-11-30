// The README's examples, verbatim, so the README cannot drift from the code. Each `print` in the
// README is an `#expect` here, with the value its comment shows.

import GlobalStateManagement
import Testing

struct RetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    var retryLimit: Int {
        get { self[RetryLimitKey.self] }
        set { self[RetryLimitKey.self] = newValue }
    }
}

@Suite("README examples")
struct READMEExamplesTests {
    @Test("Usage")
    func usage() {
        let app = GlobalStateContainer()
        let checkout = GlobalStateContainer(parent: app)

        #expect(checkout[\.retryLimit] == 3)  // 3, the key's default
        app.set(\.retryLimit, to: 5)
        #expect(checkout[\.retryLimit] == 5)  // 5, inherited from app
        checkout.set(\.retryLimit, to: 1)
        #expect(checkout[\.retryLimit] == 1)  // 1, checkout's own override
        #expect(app[\.retryLimit] == 5)       // 5, app is unchanged
    }
}
