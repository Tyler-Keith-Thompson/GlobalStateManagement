# ``GlobalStateUI``

SwiftUI views that read global state and redraw when it changes.

## Overview

The module builds on Apple platforms, where SwiftUI is available. Elsewhere it builds empty, so a
package that depends on it still builds on Linux.

## Topics

### Essentials

- <doc:ReadingStateInViews>

### Reading state

- ``GlobalStateValue``
- ``SwiftUICore/View/globalStateContainer(_:)``
