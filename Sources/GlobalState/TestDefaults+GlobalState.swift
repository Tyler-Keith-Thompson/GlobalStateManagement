public import DependencyInjection

extension TestDefaults {
    /// Test defaults that give each test container a fresh, empty ``GlobalStateContainer``.
    ///
    /// Tests that run in parallel never share state, and nothing a test writes outlives it:
    ///
    /// ```swift
    /// withTestContainer(defaults: .globalState) {
    ///     Container.globalStateContainer().set(\.retryLimit, to: 5)
    /// }
    /// ```
    ///
    /// To start a test from state it builds, register a container in the test, such as a child
    /// of one holding the test's starting values. A registration replaces the default:
    ///
    /// ```swift
    /// withTestContainer(defaults: .globalState) {
    ///     let start = GlobalStateContainer()
    ///     start.set(\.retryLimit, to: 1)
    ///     Container.globalStateContainer.register { GlobalStateContainer(parent: start) }
    /// }
    /// ```
    public static let globalState = TestDefaults {
        TestDefault {
            Container.globalStateContainer.testValue { GlobalStateContainer() }
        }
    }
}
