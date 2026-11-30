// SwiftUI is on Apple platforms alone; on Linux this module builds empty, so the package still does.
#if canImport(SwiftUI)
public import GlobalState
public import SwiftUI

/// A value from global state, read in a view from the container in its environment.
///
/// Give a view hierarchy a container with ``SwiftUICore/View/globalStateContainer(_:)``, then read
/// a key by key path in any view below it:
///
/// ```swift
/// struct RetryLimitLabel: View {
///     @GlobalStateValue(\.retryLimit) private var retryLimit
///
///     var body: some View {
///         Text("Retries: \(retryLimit)")
///     }
/// }
///
/// RetryLimitLabel()
///     .globalStateContainer(container)
/// ```
///
/// A view with no container in its environment reads the key's
/// ``/GlobalState/GlobalStateKey/defaultValue``.
@propertyWrapper
public struct GlobalStateValue<Value: Sendable>: DynamicProperty {
    @Environment(\.globalStateContainer) private var container
    private let keyPath: KeyPath<GlobalStateValues, Value> & Sendable

    /// Reads the value at `keyPath` from the environment's container.
    ///
    /// - Parameter keyPath: The property of `GlobalStateValues` that reads the key.
    public init(_ keyPath: KeyPath<GlobalStateValues, Value> & Sendable) {
        self.keyPath = keyPath
    }

    /// The value the environment's container reads at the key path, or the key's default when the
    /// environment has no container.
    public var wrappedValue: Value {
        if let container {
            return container[keyPath]
        }
        return GlobalStateValues()[keyPath: keyPath]
    }
}
#endif
