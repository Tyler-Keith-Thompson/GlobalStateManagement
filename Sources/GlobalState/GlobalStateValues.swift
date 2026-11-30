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
public struct GlobalStateValues: Sendable {
    // Keyed by the key's type, holding a `Key.Value`: only the typed subscript below writes here.
    private var storage: [ObjectIdentifier: any Sendable] = [:]
    // The storage of each ancestor container, nearest first, read when `storage` lacks a key. An
    // array of dictionaries, not a merged dictionary, so a read copies no ancestor's entries.
    private var inherited: [[ObjectIdentifier: any Sendable]] = []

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
            for level in [storage] + inherited {
                if let value = level[id] as? Key.Value {
                    return value
                }
            }
            return Key.defaultValue
        }
        set {
            storage[ObjectIdentifier(key)] = newValue
        }
    }
}

extension GlobalStateValues {
    /// These values over `ancestor`'s: a key unset here reads as `ancestor` reads it.
    func inheriting(from ancestor: GlobalStateValues) -> GlobalStateValues {
        var copy = self
        copy.inherited = [ancestor.storage] + ancestor.inherited
        return copy
    }
}
