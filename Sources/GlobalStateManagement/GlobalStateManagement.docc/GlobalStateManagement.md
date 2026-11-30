# ``GlobalStateManagement``

Global state declared by key, held in nested containers, and read from anywhere, SwiftUI included.

## Overview

Each value has a key, a type with a default, and a computed property on
``/GlobalState/GlobalStateValues`` that names it by key path. A
``/GlobalState/GlobalStateContainer`` holds values; a child container reads its parent's until it
writes its own, and a write never reaches a parent or a sibling. Observers are told when the value
a container reads changes. `GlobalState` is the core and builds on every Swift platform;
`GlobalStateUI` lets SwiftUI views read values and redraw when they change.

`import GlobalStateManagement` imports every module. Each module also has its own documentation and can be
imported on its own.

```swift
import GlobalStateManagement

struct RetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    var retryLimit: Int {
        get { self[RetryLimitKey.self] }
        set { self[RetryLimitKey.self] = newValue }
    }
}

let app = GlobalStateContainer()
let checkout = GlobalStateContainer(parent: app)

print(checkout[\.retryLimit])  // 3, the key's default
app.set(\.retryLimit, to: 5)
print(checkout[\.retryLimit])  // 5, inherited from app
checkout.set(\.retryLimit, to: 1)
print(checkout[\.retryLimit])  // 1, checkout's own override
print(app[\.retryLimit])       // 5, app is unchanged
```

## Topics

### Modules

- ``/GlobalState``
- ``/GlobalStateUI``
