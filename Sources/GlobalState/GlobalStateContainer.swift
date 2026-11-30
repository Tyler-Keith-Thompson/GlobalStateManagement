import Logging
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
///
/// Each write, and each removal that drops a value, logs one entry at debug level through
/// swift-log (label `GlobalState.GlobalStateContainer`) naming the keys and the container, never
/// the value.
public final class GlobalStateContainer: Sendable {
    // A Mutex rather than an actor: actors have caused trouble with Swift 6 in this project, and
    // a read would cost an await at every call site. Each lock is held for one dictionary access.
    // An actor would become the right choice only if reads had to suspend, which they never do.
    // Only the values written here: a parent's are read from the parent at each read, so a
    // parent's later write reaches every child that hasn't overridden the key.
    private let state = Mutex(State())
    private let parent: GlobalStateContainer?
    // Writes and removals at debug level, naming keys and never values.
    private static let logger = Logger(label: "GlobalState.GlobalStateContainer")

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
    /// Observers of the key here, and in children that read it from here, are told the value
    /// before this returns.
    ///
    /// - Parameters:
    ///   - keyPath: The property of ``GlobalStateValues`` that writes the key.
    ///   - value: The value to store.
    /// - Complexity: O(1) on average, plus one read per observer told.
    public func set<Value: Sendable>(_ keyPath: WritableKeyPath<GlobalStateValues, Value>, to value: Value) {
        let keys = GlobalStateValues.keys(writtenBy: keyPath)
        let observers = state.withLock { (state: inout State) -> [Observer] in
            state.values[keyPath: keyPath] = value
            return state.observers(of: keys)
        }
        // Names the keys, never the value, which may be user data.
        Self.logger.debug("Set \(Self.describe(keys, writtenBy: keyPath)) in container \(logIdentity)")
        notify(observers, of: keys)
    }

    /// Drops this container's own value at `keyPath`, so reads here fall back to the nearest
    /// ancestor's value, or to the key's default in a container without a parent.
    ///
    /// Removing a key this container never wrote changes nothing and tells no observer.
    /// Ancestors and children keep their own values.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` that writes the key.
    /// - Complexity: O(1) on average, plus one read per observer told.
    public func removeValue<Value: Sendable>(at keyPath: WritableKeyPath<GlobalStateValues, Value>) {
        let keys = GlobalStateValues.keys(writtenBy: keyPath)
        let (removed, observers) = state.withLock { (state: inout State) -> (Set<ObjectIdentifier>, [Observer]) in
            let removed = keys.filter(state.values.hasOwnValue(for:))
            state.values.removeValues(for: removed)
            return (removed, state.observers(of: removed))
        }
        if !removed.isEmpty {
            Self.logger.debug("Removed \(Self.describe(removed, writtenBy: keyPath)) in container \(logIdentity)")
        }
        notify(observers, of: removed)
    }

    /// Calls `onChange` with the value at `keyPath` each time the value this container reads
    /// there changes, until the returned observation is cancelled or released.
    ///
    /// A change is a write or a removal here, or in an ancestor this container reads the key
    /// from. A write in an ancestor that this container (or a container between them) overrides
    /// changes nothing here, so it tells no one. `onChange` isn't called with the current value.
    ///
    /// `onChange` runs on the writer's thread, before the write returns and outside every lock,
    /// so it may read and write containers itself. Writes that race each other may tell an
    /// observer in either order, each time with a value this container read after the write.
    ///
    /// ```swift
    /// let observation = container.observe(\.retryLimit) { print($0) }
    /// container.set(\.retryLimit, to: 5)  // prints 5
    /// observation.cancel()
    /// container.set(\.retryLimit, to: 6)  // prints nothing
    /// ```
    ///
    /// - Parameters:
    ///   - keyPath: The property of ``GlobalStateValues`` to observe.
    ///   - onChange: Called with the new value after each change.
    /// - Returns: The observation, which stops when cancelled or released. Keep it while you
    ///   want to be told.
    /// - Complexity: O(*d*), where *d* is the number of ancestors.
    public func observe<Value: Sendable>(
        _ keyPath: KeyPath<GlobalStateValues, Value> & Sendable,
        onChange: @escaping @Sendable (Value) -> Void
    ) -> GlobalStateObservation {
        let keys = GlobalStateValues.keys(readBy: keyPath)
        let observer = Observer(origin: self) { container in onChange(container[keyPath]) }
        let chain = ancestry
        for container in chain {
            container.state.withLock { $0.add(observer, for: keys) }
        }
        return GlobalStateObservation { [id = observer.id] in
            for container in chain {
                container.state.withLock { $0.remove(id, for: keys) }
            }
        }
    }
}

extension GlobalStateContainer {
    /// The names of the keys in `keys`, sorted and comma-separated, for a log message.
    fileprivate static func describe<Value>(
        _ keys: Set<ObjectIdentifier>,
        writtenBy keyPath: WritableKeyPath<GlobalStateValues, Value>
    ) -> String {
        let names = GlobalStateValues.keyNames(writtenBy: keyPath)
        return keys.compactMap { names[$0] }.sorted().joined(separator: ", ")
    }

    /// This container's address, which tells containers apart in a log.
    fileprivate var logIdentity: String {
        "0x" + String(UInt(bitPattern: ObjectIdentifier(self).hashValue), radix: 16)
    }

    /// This container's values, falling back to each ancestor's in turn.
    ///
    /// One pass up the ancestry, locking each container once: O(*d*) for *d* ancestors.
    fileprivate var resolvedValues: GlobalStateValues {
        let own = state.withLock { $0.values }
        let ancestors = ancestry.dropFirst().map { container in container.state.withLock { $0.values } }
        return own.inheriting(from: ancestors)
    }

    /// This container, then its parent, then each ancestor in turn.
    fileprivate var ancestry: [GlobalStateContainer] {
        Array(sequence(first: self) { $0.parent })
    }

    /// Whether this container has its own value for a key `id` identifies.
    fileprivate func hasOwnValue(for id: ObjectIdentifier) -> Bool {
        state.withLock { $0.values.hasOwnValue(for: id) }
    }

    /// Tells each observer whose container reads a key in `keys` from this one.
    ///
    /// Runs outside every lock, so an observer that reads or writes a container can't deadlock.
    fileprivate func notify(_ observers: [Observer], of keys: Set<ObjectIdentifier>) {
        for observer in observers {
            guard let origin = observer.origin, origin.readsAny(of: keys, from: self) else { continue }
            observer.deliver(origin)
        }
    }

    /// Whether this container reads a key in `keys` from `source`: `source` is this container or
    /// an ancestor, and nothing from here up to it, `source` excluded, overrides the key.
    fileprivate func readsAny(of keys: Set<ObjectIdentifier>, from source: GlobalStateContainer) -> Bool {
        keys.contains { key in
            for container in ancestry {
                if container === source { return true }
                if container.hasOwnValue(for: key) { return false }
            }
            return false
        }
    }
}

/// One call to ``GlobalStateContainer/observe(_:onChange:)``, registered in the observed
/// container and in each of its ancestors, so a write in any of them finds it.
private struct Observer: Sendable {
    // Weak: an ancestor holds this, and the observed container holds the ancestor, so a strong
    // reference would keep the observed container alive through its own parent.
    weak let origin: GlobalStateContainer?
    let deliver: @Sendable (GlobalStateContainer) -> Void
    let id = ObservationID()

    init(origin: GlobalStateContainer, deliver: @escaping @Sendable (GlobalStateContainer) -> Void) {
        self.origin = origin
        self.deliver = deliver
    }
}

// A class for its identity alone; it holds nothing.
/// An observer's identity, so cancelling removes that observer alone.
private final class ObservationID: Sendable {}

/// A container's values and the observers of its keys, guarded together by one lock.
private struct State {
    var values = GlobalStateValues()
    private var observersByKey: [ObjectIdentifier: [ObjectIdentifier: Observer]] = [:]

    /// The observers of any key in `keys`, each once.
    func observers(of keys: Set<ObjectIdentifier>) -> [Observer] {
        var seen = Set<ObjectIdentifier>()
        return keys.flatMap { observersByKey[$0, default: [:]].values }
            .filter { seen.insert(ObjectIdentifier($0.id)).inserted }
    }

    mutating func add(_ observer: Observer, for keys: Set<ObjectIdentifier>) {
        for key in keys {
            observersByKey[key, default: [:]][ObjectIdentifier(observer.id)] = observer
        }
    }

    mutating func remove(_ id: ObservationID, for keys: Set<ObjectIdentifier>) {
        for key in keys {
            observersByKey[key]?.removeValue(forKey: ObjectIdentifier(id))
        }
    }
}
