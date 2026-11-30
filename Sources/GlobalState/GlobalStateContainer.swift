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
///
/// A container made with ``init(parent:)`` is a child of another. It reads its own value for a
/// key if it has written one, else the nearest ancestor's, else the default. A write to a child
/// overrides the key there and in the child's own children, never in its parent or siblings:
///
/// ```swift
/// let app = GlobalStateContainer()
/// let screen = GlobalStateContainer(parent: app)
/// app.set(\.retryLimit, to: 5)
/// screen[\.retryLimit]  // 5, from app
/// screen.set(\.retryLimit, to: 1)
/// screen[\.retryLimit]  // 1
/// app[\.retryLimit]     // 5
/// screen.removeValue(at: \.retryLimit)
/// screen[\.retryLimit]  // 5, from app again
/// ```
public final class GlobalStateContainer: Sendable {
    // A Mutex rather than an actor: actors have caused trouble with Swift 6 in this project, and
    // a read would cost an await at every call site. Each lock is held for one dictionary access.
    // An actor would become the right choice only if reads had to suspend, which they never do.
    // Only the values written here: a parent's are read from the parent at each read, so a
    // parent's later write reaches every child that hasn't overridden the key.
    private let values = Mutex(GlobalStateValues())
    private let parent: GlobalStateContainer?

    /// An empty container with no parent, in which every key reads as its default.
    public init() {
        parent = nil
    }

    /// An empty child of `parent`, which reads every key from `parent` until it writes its own.
    ///
    /// - Parameter parent: The container whose values the child inherits. The child keeps it
    ///   alive.
    public init(parent: GlobalStateContainer) {
        self.parent = parent
    }

    /// The value at `keyPath`: the one last written in this container, else the nearest
    /// ancestor's, else the key's default.
    ///
    /// Each container in the chain is read under its own lock, one after another, so a read
    /// that races writes at several levels sees each level's value at some moment during the
    /// read.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` that reads the key.
    /// - Returns: The value at `keyPath`.
    /// - Complexity: O(*d*), where *d* is the number of ancestors.
    public subscript<Value: Sendable>(keyPath: KeyPath<GlobalStateValues, Value>) -> Value {
        resolvedValues[keyPath: keyPath]
    }

    /// Writes `value` at `keyPath` in this container, so every later read here, and in children
    /// that haven't written the key themselves, returns it. The parent is unchanged.
    ///
    /// - Parameters:
    ///   - keyPath: The property of ``GlobalStateValues`` that writes the key.
    ///   - value: The value to store.
    /// - Complexity: O(1) on average.
    public func set<Value: Sendable>(_ keyPath: WritableKeyPath<GlobalStateValues, Value>, to value: Value) {
        values.withLock { $0[keyPath: keyPath] = value }
    }

    /// Drops this container's own value at `keyPath`, so reads here fall back to the nearest
    /// ancestor's value, or to the key's default in a container without a parent.
    ///
    /// Removing a key this container never wrote changes nothing. Ancestors and children keep
    /// their own values.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` that writes the key.
    /// - Complexity: O(1) on average.
    public func removeValue<Value: Sendable>(at keyPath: WritableKeyPath<GlobalStateValues, Value>) {
        values.withLock { $0.removeValue(at: keyPath) }
    }
}

extension GlobalStateContainer {
    /// This container's values, falling back to each ancestor's in turn.
    fileprivate var resolvedValues: GlobalStateValues {
        let own = values.withLock { $0 }
        guard let parent else { return own }
        return own.inheriting(from: parent.resolvedValues)
    }
}
