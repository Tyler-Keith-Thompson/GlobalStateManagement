/// A key for a value in global state, and the value read when nobody has set one.
///
/// Declare a key as a type, then extend ``GlobalStateValues`` with a computed property that reads
/// and writes it, so callers name the value by key path (`\.retryLimit`):
///
/// ```swift
/// private struct RetryLimitKey: GlobalStateKey {
///     static let defaultValue = 3
/// }
///
/// extension GlobalStateValues {
///     var retryLimit: Int {
///         get { self[RetryLimitKey.self] }
///         set { self[RetryLimitKey.self] = newValue }
///     }
/// }
/// ```
///
/// The property's access level decides who may write: `public internal(set) var` lets every
/// module read the value and only the declaring module write it.
public protocol GlobalStateKey {
    /// The type of the value stored under this key.
    ///
    /// Any type may be stored. Containers are read and written from any thread, and the library
    /// keeps its own storage safe: every read and write of a container happens under its lock,
    /// and a read returns a copy of what is stored.
    ///
    /// A `Sendable` value needs nothing more. For a value that isn't `Sendable`, the compiler
    /// can't check how it crosses threads, so the caller must: a value type's copy is safe to use
    /// on the thread that read it, while a reference type (a class) that two threads reach
    /// through global state is shared, and its owner must synchronize it (its state behind a
    /// `Mutex`, say) or keep every use on one thread or actor.
    /// ``GlobalStateContainer/values(at:)`` streams `Sendable` values only.
    associatedtype Value

    /// The value read under this key when nobody has set one.
    static var defaultValue: Value { get }
}
