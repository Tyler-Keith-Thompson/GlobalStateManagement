// SwiftUI is on Apple platforms alone; on Linux this module builds empty, so the package still does.
#if canImport(SwiftUI)
public import GlobalState
public import SwiftUI

extension EnvironmentValues {
    // Optional with no default container: a default would have to be one process-wide root,
    // shared global state no caller chose. Without one, a view reads each key's default.
    /// The container that ``GlobalStateValue`` reads from, or `nil` for none.
    @Entry public var globalStateContainer: GlobalStateContainer?
}

extension View {
    /// Gives this view, and every view below it, `container` to read global state from.
    ///
    /// A view below that sets another container, such as a child of this one, reads from that one
    /// instead.
    ///
    /// - Parameter container: The container the views read from.
    /// - Returns: The view, reading from `container`.
    public func globalStateContainer(_ container: GlobalStateContainer) -> some View {
        environment(\.globalStateContainer, container)
    }
}
#endif
