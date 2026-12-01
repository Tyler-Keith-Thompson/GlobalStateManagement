// The README's examples, verbatim, so the README cannot drift from the code. Each `print` in the
// README is an `#expect` here, with the value its comment shows.

import DependencyInjection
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

@Suite("README examples", .timeLimit(.minutes(1)))
struct READMEExamplesTests {
    // The test container stands in for the app's: the README's code runs as written, against a
    // root of this test's own.
    @Test("Usage: the shared root")
    func sharedRoot() {
        withTestContainer(defaults: .globalState) {
            GlobalStateContainer.set(\.retryLimit, to: 4)
            #expect(GlobalStateContainer[\.retryLimit] == 4)  // 4, from the shared root
        }
    }

    @Test("Usage: following a value as it changes")
    func followValue() async throws {
        let session = GlobalStateContainer()
        var limits = session.values(at: \.retryLimit).makeAsyncIterator()

        #expect(try await limits.next() == 3)  // Optional(3), the current value
        session.set(\.retryLimit, to: 7)
        #expect(try await limits.next() == 7)  // Optional(7)
    }

    @Test("Usage: child containers")
    func childContainers() {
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
