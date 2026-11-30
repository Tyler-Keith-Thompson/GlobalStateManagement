public import DependencyInjection

extension Container {
    // Cached, not unique: production code must share one root, and a cached factory keeps one
    // instance per DependencyInjection container, so each test container gets its own root while
    // the app's default container keeps one for its whole life.
    /// The current ``GlobalStateContainer``, resolved through DependencyInjection.
    ///
    /// Outside any test, every resolution returns the same root container, so all of an app's
    /// code reads and writes the same state:
    ///
    /// ```swift
    /// @Injected(Container.globalStateContainer) var state: GlobalStateContainer
    /// state.set(\.retryLimit, to: 5)
    /// ```
    ///
    /// In a test, pass ``DependencyInjection/TestDefaults/globalState`` to
    /// `withTestContainer(defaults:)`, and the test gets a fresh, empty root of its own.
    public static let globalStateContainer = Factory(scope: .cached) { GlobalStateContainer() }
}
