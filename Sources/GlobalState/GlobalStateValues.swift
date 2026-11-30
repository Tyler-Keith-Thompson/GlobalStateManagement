/// The values in global state, read by key.
///
/// Each ``GlobalStateKey`` adds a computed property to this type that reads it, so a value is
/// named by key path (`\.retryLimit`) wherever it is read. A key nobody has set reads as its
/// ``GlobalStateKey/defaultValue``.
///
/// ```swift
/// let values = GlobalStateValues()
/// values.retryLimit  // 3, RetryLimitKey's default
/// ```
public struct GlobalStateValues: Sendable {
    /// Values in which every key reads as its default.
    public init() {}

    /// The value under `key`: its ``GlobalStateKey/defaultValue`` while nobody has set one.
    ///
    /// - Parameter key: The key to read.
    /// - Returns: The value under `key`.
    /// - Complexity: O(1).
    public subscript<Key: GlobalStateKey>(key: Key.Type) -> Key.Value {
        Key.defaultValue
    }
}
