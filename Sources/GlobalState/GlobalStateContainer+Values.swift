import Afluent
import Synchronization

// Named `values(at:)`: `values` is the familiar name for a stream of a source's values (Combine's
// `Publisher.values`, AsyncAlgorithms' and Observation's async sequences), and `at:` matches
// `removeValue(at:)`. Rejected: `publisher(for:)`, which promises Combine, and `stream(of:)`, which
// names the mechanism rather than what it yields. It keeps `Value: Sendable`, unlike the rest of
// the container: Afluent's subject requires it, and a stream hands each value to whichever task
// iterates, a real crossing that observe's synchronous callback doesn't make.
extension GlobalStateContainer {
    /// The value at `keyPath`, then each later change to it, as an asynchronous sequence.
    ///
    /// Each iteration subscribes when it asks for its first element, which is the value this
    /// container reads at that moment. Every change after that follows, in order: a write or a
    /// removal here, or in an ancestor this container reads the key from, as
    /// ``observe(_:onChange:)`` reports them. A write in an ancestor that this container (or a
    /// container between them) overrides yields nothing.
    ///
    /// ```swift
    /// for try await limit in container.values(at: \.retryLimit) {
    ///     print(limit)  // 3, the current value, then each value written afterwards
    /// }
    /// ```
    ///
    /// The sequence never finishes by itself. Cancelling the iterating task ends it (the next
    /// element throws `CancellationError`, or the iteration ends), and so does releasing the
    /// iterator; either one stops observing the container. Changes wait in the iteration's buffer
    /// until it reads them, so a consumer that falls behind still reads every one. Writes that
    /// race the subscription or each other may yield the same value twice, never an older value
    /// after a newer one. The property at `keyPath` is read while the iteration's lock is held,
    /// so its getter must not write the key this sequence observes.
    ///
    /// - Parameter keyPath: The property of ``GlobalStateValues`` to read.
    /// - Returns: A sequence that may be iterated any number of times, each iteration with a
    ///   subscription of its own.
    /// - Complexity: O(*d*) to subscribe and per change yielded, where *d* is the number of
    ///   ancestors.
    public func values<Value: Sendable>(
        at keyPath: KeyPath<GlobalStateValues, Value> & Sendable
    ) -> some AsyncSequence<Value, any Error> & Sendable {
        // Deferred, so each iteration observes from its first `next()` and nothing is observed for
        // a sequence that is never iterated.
        Deferred { [self] in
            let relay = ValueRelay<Value>()
            // Registered before the first read, so no write falls between the read and the
            // observation: a write before registration is in the first read, and one after it
            // reaches the relay.
            // The value observe passes is discarded: reading again under the relay's lock is what
            // keeps the values sent in the order they were read.
            let observation = observe(keyPath) { [weak self] _ in
                guard let self else { return }
                relay.send { self[keyPath] }
            }
            let subject = relay.start { self[keyPath] }
            // The closure holds the observation, and the iterator holds the closure, so releasing
            // the iterator releases the observation, which cancels it. A task cancelled while it
            // waits ends the subject's iteration (nil), which cancels it at once. One cancelled
            // between elements throws CancellationError from Deferred before this sequence is
            // reached, so receiveCancel would never run: releasing the iterator cancels it then.
            return subject.handleEvents(receiveComplete: { observation.cancel() })
        }
    }
}

// A class for its identity: the observer and the iteration share it.
/// Sends one iteration's values into its subject, each read and sent under one lock, so values are
/// sent in the order they were read.
private final class ValueRelay<Value: Sendable>: Sendable {
    // CurrentValueSubject yields its value at subscription, then every send, so the first element
    // is the first read. Buffering: unbounded, Afluent's buffer per subscriber, so every change
    // reaches the consumer in order, as every call reaches an observe(_:onChange:) callback. A
    // consumer that never catches up grows memory without limit; keep only the newest value
    // (an AsyncStream with .bufferingNewest(1)) if a consumer that wants the latest state alone
    // ever needs bounded memory. Nil until started: a change before the first read is in it.
    private let subject = Mutex<CurrentValueSubject<Value>?>(nil)

    /// Makes the subject, starting with the value `read` returns.
    func start(with read: () -> Value) -> CurrentValueSubject<Value> {
        subject.withLock { subject in
            let started = CurrentValueSubject(read())
            subject = started
            return started
        }
    }

    /// Sends the value `read` returns, once started.
    func send(_ read: () -> Value) {
        subject.withLock { subject in
            guard let subject else { return }
            subject.send(read())
        }
    }
}
