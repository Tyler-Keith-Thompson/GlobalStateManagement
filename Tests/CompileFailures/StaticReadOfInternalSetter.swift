// The control: a module that may only read `sessionToken` reads it through the shared root.

import GlobalState
import ReadOnlyOutsideKey

func readSessionToken() -> String {
    GlobalStateContainer[\.sessionToken]
}
