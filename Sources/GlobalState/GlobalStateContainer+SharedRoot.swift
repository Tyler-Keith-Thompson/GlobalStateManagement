import DependencyInjection

// Static members on GlobalStateContainer rather than a new `GlobalState` type: a type named like
// its module shadows the module in qualified names (`GlobalState.GlobalStateContainer`), and the
// container is already the type that reads and writes values.
extension GlobalStateContainer {
    /// The value at `keyPath` in the shared root, the container that
    /// ``DependencyInjection/Container/globalStateContainer`` resolves.
    ///
    /// Code that doesn't hold a container reads state here:
    ///
    /// ```swift
    /// let limit = GlobalStateContainer[\.retryLimit]
    /// ```
    ///
    /// Each read resolves the factory again, so inside
    /// `withTestContainer(defaults: .globalState)` it reads the test's own root.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` that reads the key.
    /// - Returns: The value at `keyPath`.
    /// - Complexity: O(1) on the root, which has no ancestors, plus the resolution.
    public static subscript<Value: Sendable>(keyPath: KeyPath<GlobalStateValues, Value>) -> Value {
        Container.globalStateContainer()[keyPath]
    }

    /// Writes `value` at `keyPath` in the shared root, the container that
    /// ``DependencyInjection/Container/globalStateContainer`` resolves.
    ///
    /// ```swift
    /// GlobalStateContainer.set(\.retryLimit, to: 5)
    /// ```
    ///
    /// Only code that may write the property can call it: a `public internal(set)` property gives a
    /// writable key path inside its own module alone. Observers of the key in the root and its
    /// children are told before this returns.
    ///
    /// - Parameters:
    ///   - keyPath: The property of ``GlobalStateValues`` that writes the key.
    ///   - value: The value to store.
    /// - Complexity: O(1) on average, plus one read per observer told, plus the resolution.
    public static func set<Value: Sendable>(_ keyPath: WritableKeyPath<GlobalStateValues, Value>, to value: Value) {
        Container.globalStateContainer().set(keyPath, to: value)
    }
}
