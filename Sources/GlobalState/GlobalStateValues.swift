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

    /// Values in which every key reads as its default.
    public init() {}

    /// The value stored under `key`, or its ``GlobalStateKey/defaultValue`` when nobody has set
    /// one.
    ///
    /// - Parameter key: The key to read or write.
    /// - Returns: The value under `key`.
    /// - Complexity: O(1) on average.
    public subscript<Key: GlobalStateKey>(key: Key.Type) -> Key.Value {
        get {
            if let value = storage[ObjectIdentifier(key)] as? Key.Value {
                return value
            }
            return Key.defaultValue
        }
        set {
            storage[ObjectIdentifier(key)] = newValue
        }
    }
}
