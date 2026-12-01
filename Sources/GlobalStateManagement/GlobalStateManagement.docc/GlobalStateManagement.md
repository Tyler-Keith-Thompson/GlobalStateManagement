# ``GlobalStateManagement``

Global state declared by key, held in nested containers, and read from anywhere, SwiftUI included.

## Overview

Each value has a key, a type with a default, and a computed property on
``/GlobalState/GlobalStateValues`` that names it by key path. Code reads and writes it from
anywhere with ``/GlobalState/GlobalStateContainer``'s static members, which use one shared root
container. Async code follows it with ``/GlobalState/GlobalStateContainer/values(at:)``, a
sequence that starts with the current value.
A part of a program that needs its own values makes a child container: it reads its parent's until
it writes its own, and a write never reaches a parent or a sibling. Keys hold values of any type.
In tests, `withTestContainer(defaults: .globalState)` gives each test a shared root of its own.
`GlobalState` is the core and builds on every Swift platform; `GlobalStateUI` lets SwiftUI views
read values and redraw when they change.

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

GlobalStateContainer.set(\.retryLimit, to: 4)
print(GlobalStateContainer[\.retryLimit])  // 4, from the shared root

let session = GlobalStateContainer()
var limits = session.values(at: \.retryLimit).makeAsyncIterator()

print(try await limits.next())  // Optional(3), the current value
session.set(\.retryLimit, to: 7)
print(try await limits.next())  // Optional(7)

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
