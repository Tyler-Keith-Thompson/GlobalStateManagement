// SwiftUI is on Apple platforms alone; on Linux this module builds empty, so the package still does.
#if canImport(SwiftUI)
import GlobalState
import Observation
import Synchronization

// Observable by hand, through a registrar, rather than with @Observable: the core tells observers
// on the writer's thread, and keeping the state behind a Mutex lets any thread bump the revision
// without hopping to the main actor. SwiftUI picks up the change wherever it happens.
/// One view's subscription to a key path in a container: it counts the container's changes there
/// so SwiftUI redraws the views that read it.
final class ValueSubscription: Observable, Sendable {
    private let registrar = ObservationRegistrar()
    private let state = Mutex(Tracked())

    /// The number of changes observed; a body that reads it is redrawn when it changes.
    var revision: Int {
        registrar.access(self, keyPath: \.revision)
        return state.withLock { $0.revision }
    }

    /// Observes `keyPath` in `container`, replacing what was observed before unless it's the same.
    func track(_ keyPath: KeyPath<GlobalStateValues, some Sendable> & Sendable, in container: GlobalStateContainer?) {
        let isNew = state.withLock { container !== $0.container || keyPath != $0.keyPath }
        guard isNew else { return }
        let observation = container?.observe(keyPath) { [weak self] _ in self?.changed() }
        let replaced = state.withLock { tracked in
            defer {
                tracked.observation = observation
                tracked.container = container
                tracked.keyPath = keyPath
            }
            return tracked.observation
        }
        // Outside the lock: cancelling takes the containers' locks.
        replaced?.cancel()
    }
}

extension ValueSubscription {
    /// Counts a change, telling SwiftUI that `revision` changed.
    fileprivate func changed() {
        registrar.withMutation(of: self, keyPath: \.revision) {
            state.withLock { $0.revision += 1 }
        }
    }
}

/// What a subscription observes, and how many changes it has seen.
private struct Tracked {
    var revision = 0
    var observation: GlobalStateObservation?
    // Weak: the environment owns the container; a subscription only remembers which one it observes.
    weak var container: GlobalStateContainer?
    var keyPath: AnyKeyPath?
}
#endif
