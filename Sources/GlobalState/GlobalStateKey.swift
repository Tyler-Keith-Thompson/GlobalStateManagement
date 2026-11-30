/// A key for a value in global state, and the value read when nobody has set one.
///
/// Declare a key as a type, then extend ``GlobalStateValues`` with a computed property that reads
/// it, so callers read the value by key path (`\.retryLimit`):
///
/// ```swift
/// private struct RetryLimitKey: GlobalStateKey {
///     static let defaultValue = 3
/// }
///
/// extension GlobalStateValues {
///     var retryLimit: Int { self[RetryLimitKey.self] }
/// }
/// ```
public protocol GlobalStateKey {
    /// The type of the value stored under this key.
    ///
    /// Global state is read from any thread, so its values must be `Sendable`.
    associatedtype Value: Sendable

    /// The value read under this key when nobody has set one.
    static var defaultValue: Value { get }
}
