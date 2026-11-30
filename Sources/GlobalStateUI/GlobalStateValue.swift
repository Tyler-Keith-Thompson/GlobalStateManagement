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
///
/// The view is redrawn when the value its container reads there changes, whether the change is
/// written to that container or inherited from an ancestor. Views that don't read the key aren't.
@propertyWrapper
public struct GlobalStateValue<Value: Sendable>: DynamicProperty {
    @Environment(\.globalStateContainer) private var container
    @State private var subscription = ValueSubscription()
    private let keyPath: KeyPath<GlobalStateValues, Value> & Sendable

    /// Reads the value at `keyPath` from the environment's container.
    ///
    /// - Parameter keyPath: The property of `GlobalStateValues` that reads the key.
    public init(_ keyPath: KeyPath<GlobalStateValues, Value> & Sendable) {
        self.keyPath = keyPath
    }

    /// The value the environment's container reads at the key path, or the key's default when the
    /// environment has no container.
    @MainActor public var wrappedValue: Value {
        // Read so SwiftUI tracks the subscription: a change bumps it and redraws this view.
        _ = subscription.revision
        if let container {
            return container[keyPath]
        }
        return GlobalStateValues()[keyPath: keyPath]
    }

    /// Observes the key path in the environment's container, before SwiftUI evaluates the body.
    public func update() {
        // SwiftUI calls update() on the main thread, before body, but DynamicProperty doesn't
        // declare it main-actor isolated.
        let (subscription, keyPath, container) = (subscription, keyPath, container)
        MainActor.assumeIsolated {
            subscription.track(keyPath, in: container)
        }
    }
}
#endif
