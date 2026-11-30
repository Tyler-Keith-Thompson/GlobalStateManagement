// SwiftUI is on Apple platforms alone; on Linux this module builds empty, so the package still does.
#if canImport(SwiftUI)
import Foundation
import GlobalState
import Observation

// Main-actor isolated, as SwiftUI reads it from body; @Observable so that a view whose body read
// `revision` is invalidated when it changes, and no other view is.
/// One view's subscription to a key path in a container: it counts the container's changes there
/// so SwiftUI redraws the views that read it.
@MainActor
@Observable
final class ValueSubscription {
    /// The number of changes observed; a body that reads it is redrawn when it changes.
    private(set) var revision = 0
    @ObservationIgnored private var observation: GlobalStateObservation?
    @ObservationIgnored private weak var container: GlobalStateContainer?
    @ObservationIgnored private var keyPath: AnyKeyPath?

    // Nonisolated so a view's property wrapper can make one in its stored property's initializer.
    /// A subscription observing nothing until ``track(_:in:)``.
    nonisolated init() {}

    /// Observes `keyPath` in `container`, replacing what was observed before unless it's the same.
    func track(_ keyPath: KeyPath<GlobalStateValues, some Sendable> & Sendable, in container: GlobalStateContainer?) {
        guard container !== self.container || keyPath != self.keyPath else { return }
        observation?.cancel()
        self.container = container
        self.keyPath = keyPath
        observation = container?.observe(keyPath) { [weak self] _ in
            // The core tells observers on the writer's thread. A write on the main thread bumps the
            // revision before it returns, so the view is invalidated in the same update; any other
            // thread hops to the main actor.
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.revision += 1 }
            } else {
                Task { @MainActor in self?.revision += 1 }
            }
        }
    }
}
#endif
