import Synchronization

// A class, where the house rules ask for value types: a container is shared state, and its
// identity (the one place every holder reads) is what it is for. The values themselves stay a
// value, GlobalStateValues, which a read copies out.
/// A place that holds global state, shared by everyone who holds it.
///
/// Write a value by key path, and every reader of the container sees it from then on. A key
/// nobody has written reads as its ``GlobalStateKey/defaultValue``. Reads and writes are safe
/// from any thread or task.
///
/// ```swift
/// let container = GlobalStateContainer()
/// container[\.retryLimit]  // 3, RetryLimitKey's default
/// container.set(\.retryLimit, to: 5)
/// container[\.retryLimit]  // 5
/// ```
public final class GlobalStateContainer: Sendable {
    // A Mutex rather than an actor: actors have caused trouble with Swift 6 in this project, and
    // a read would cost an await at every call site. Each lock is held for one dictionary access.
    // An actor would become the right choice only if reads had to suspend, which they never do.
    private let values = Mutex(GlobalStateValues())

    /// An empty container, in which every key reads as its default.
    public init() {}

    /// The value at `keyPath`: the one last written there, or the key's default.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` that reads the key.
    /// - Returns: The value at `keyPath`.
    /// - Complexity: O(1) on average.
    public subscript<Value: Sendable>(keyPath: KeyPath<GlobalStateValues, Value>) -> Value {
        values.withLock { $0[keyPath: keyPath] }
    }

    /// Writes `value` at `keyPath`, so every later read there returns it.
    ///
    /// - Parameters:
    ///   - keyPath: The property of ``GlobalStateValues`` that writes the key.
    ///   - value: The value to store.
    /// - Complexity: O(1) on average.
    public func set<Value: Sendable>(_ keyPath: WritableKeyPath<GlobalStateValues, Value>, to value: Value) {
        values.withLock { $0[keyPath: keyPath] = value }
    }
}
