import Synchronization

// A class, where the house rules ask for value types: it ends the observation when released, so
// a copy that outlived its original would stop an observation someone still holds.
/// An observation of a value in a ``GlobalStateContainer``, from
/// ``GlobalStateContainer/observe(_:onChange:)``.
///
/// The observer is told of changes until ``cancel()`` is called or the observation is released,
/// whichever comes first. Keep it for as long as you want to be told.
public final class GlobalStateObservation: Sendable {
    private let stop: Mutex<(@Sendable () -> Void)?>

    init(stop: @escaping @Sendable () -> Void) {
        self.stop = Mutex(stop)
    }

    deinit {
        cancel()
    }

    /// Stops the observation: no change made after this returns calls its observer.
    ///
    /// A write on another thread that races this call may still tell the observer once.
    /// Cancelling an observation already cancelled does nothing.
    public func cancel() {
        let stop = stop.withLock { stop in
            defer { stop = nil }
            return stop
        }
        stop?()
    }
}
