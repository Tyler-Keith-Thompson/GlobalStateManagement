// A module that may only read `sessionToken` can't write it through the shared root.

import GlobalState
import ReadOnlyOutsideKey

func overwriteSessionToken() {
    GlobalStateContainer.set(\.sessionToken, to: "replaced")
}
