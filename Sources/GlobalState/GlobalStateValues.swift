import Synchronization

// @unchecked: values of any type are stored (charter D8, changed on GSM-30), so the compiler can't
// prove the storage Sendable. The storage is a copy-on-write value only mutated through `inout`
// under a container's lock; what a non-Sendable value refers to is its owner's to synchronize, as
// GlobalStateKey.Value documents. A Sendable key's value keeps the compiler's checks wherever the
// caller uses it.
/// The values in global state, read and written by key.
///
/// Each ``GlobalStateKey`` adds a computed property to this type, so a value is named by key path
/// (`\.retryLimit`) wherever it is read or written. A key nobody has set reads as its
/// ``GlobalStateKey/defaultValue``.
///
/// ```swift
/// var values = GlobalStateValues()
/// values.retryLimit  // 3, RetryLimitKey's default
/// values.retryLimit = 5
/// values.retryLimit  // 5
/// ```
///
/// `GlobalStateValues` is a value: a copy keeps the values it had when it was made. To share
/// values between callers, keep them in a ``GlobalStateContainer``.
public struct GlobalStateValues: @unchecked Sendable {
    // Keyed by the key's type, holding a `Key.Value`: only the typed subscript below writes here.
    private var storage: [ObjectIdentifier: Any] = [:]
    // The storage of each ancestor container, nearest first, read when `storage` lacks a key. An
    // array of dictionaries, not a merged dictionary, so a read copies no ancestor's entries.
    private var inherited: [[ObjectIdentifier: Any]] = []
    // Set only on the empty values `keys(readBy:)` reads through, to learn which keys a key
    // path's property reads.
    private var readKeys: KeyLog?
    // Set only on the empty values `keyNames(writtenBy:)` writes through, to learn the names of
    // the keys a key path's property writes.
    private var writtenKeys: KeyLog?

    /// Values in which every key reads as its default.
    public init() {}

    /// The value stored under `key`, or its ``GlobalStateKey/defaultValue`` when nobody has set
    /// one.
    ///
    /// Values read from a child ``GlobalStateContainer`` fall back to its ancestors' before the
    /// default.
    ///
    /// - Parameter key: The key to read or write.
    /// - Returns: The value under `key`.
    /// - Complexity: O(*d*) on average to read, where *d* is the number of ancestors; O(1) on
    ///   average to write.
    public subscript<Key: GlobalStateKey>(key: Key.Type) -> Key.Value {
        get {
            let id = ObjectIdentifier(key)
            // Optional chaining skips the arguments when nothing records, so a plain read names nothing.
            readKeys?.record(id, named: String(describing: key))
            for level in [storage] + inherited {
                // Unwrap the entry before the cast: a missing entry cast to an optional Value would read as nil.
                if let value = level[id].flatMap({ $0 as? Key.Value }) {
                    return value
                }
            }
            return Key.defaultValue
        }
        set {
            let id = ObjectIdentifier(key)
            writtenKeys?.record(id, named: String(describing: key))
            storage[id] = newValue
        }
    }
}

extension GlobalStateValues {
    /// These values over `ancestors`' values, nearest first: a key unset here reads as the
    /// nearest ancestor that has it.
    ///
    /// Only each ancestor's own values count, not what it inherits; pass every ancestor.
    ///
    /// - Complexity: O(*d*), where *d* is the number of ancestors. Each ancestor's values are
    ///   copy-on-write, so none of their entries is copied.
    func inheriting(from ancestors: [GlobalStateValues]) -> GlobalStateValues {
        var copy = self
        copy.inherited = ancestors.map(\.storage)
        return copy
    }

    /// Whether a value is written here, not inherited, for the key `id` identifies.
    func hasOwnValue(for id: ObjectIdentifier) -> Bool {
        storage[id] != nil
    }

    /// Drops the values written for the keys `ids` identifies.
    mutating func removeValues(for ids: Set<ObjectIdentifier>) {
        for id in ids {
            storage.removeValue(forKey: id)
        }
    }

    /// The keys a write through `keyPath` lands on.
    ///
    /// A key path doesn't name the key its property writes, so this writes through it into empty
    /// values and sees which keys the write lands on.
    static func keys<Value>(writtenBy keyPath: WritableKeyPath<GlobalStateValues, Value>) -> Set<ObjectIdentifier> {
        var probe = GlobalStateValues()
        probe[keyPath: keyPath] = probe[keyPath: keyPath]
        return Set(probe.storage.keys)
    }

    /// The keys a read through `keyPath` reads.
    ///
    /// A read-only key path (a `public internal(set)` property seen from another module) can't be
    /// written through, so this reads through it and records each key the read touches.
    static func keys<Value>(readBy keyPath: KeyPath<GlobalStateValues, Value>) -> Set<ObjectIdentifier> {
        var probe = GlobalStateValues()
        let log = KeyLog()
        probe.readKeys = log
        _ = probe[keyPath: keyPath]
        return log.ids
    }

    /// The names of the keys a write through `keyPath` lands on, by key: each key type's name.
    ///
    /// Costs a write into empty values, so callers ask only when they use the names (a log
    /// message that the log level lets through).
    static func keyNames<Value>(writtenBy keyPath: WritableKeyPath<GlobalStateValues, Value>) -> [ObjectIdentifier: String] {
        var probe = GlobalStateValues()
        let log = KeyLog()
        probe.writtenKeys = log
        probe[keyPath: keyPath] = probe[keyPath: keyPath]
        return log.names
    }
}

// A class so the subscript's getter, which can't mutate the values it reads, can record into it.
// The Mutex makes it Sendable, as GlobalStateValues is; a probe is read on one thread only.
/// The keys a read or write touched, recorded as it runs, with each key type's name.
private final class KeyLog: Sendable {
    private let recorded = Mutex([ObjectIdentifier: String]())

    var ids: Set<ObjectIdentifier> {
        recorded.withLock { Set($0.keys) }
    }

    var names: [ObjectIdentifier: String] {
        recorded.withLock { $0 }
    }

    func record(_ id: ObjectIdentifier, named name: String) {
        recorded.withLock { $0[id] = name }
    }
}
