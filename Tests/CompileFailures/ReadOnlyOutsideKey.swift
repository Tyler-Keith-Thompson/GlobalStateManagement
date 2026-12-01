// A key another module may read but only this one may write (charter D7). The compile-failure
// fixtures import it to show the static members respect that access level.

public import GlobalState

private struct SessionTokenKey: GlobalStateKey {
    static let defaultValue = ""
}

extension GlobalStateValues {
    public internal(set) var sessionToken: String {
        get { self[SessionTokenKey.self] }
        set { self[SessionTokenKey.self] = newValue }
    }
}
