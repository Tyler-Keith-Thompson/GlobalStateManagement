# GlobalStateManagement

GlobalStateManagement is a global state library in the spirit of SwiftUI's environment. You
declare a value by key, read it from anywhere and observe it as it changes, and only the code that
owns a value writes it. Values live in nested containers, so a child scope inherits its parent's
state and can override any of it. That gives you a SwiftUI-style hierarchy in a command-line
tool, a server or a test as well as in an app. The core module doesn't depend on a UI framework or
a platform. Companion modules connect it to frameworks, starting with SwiftUI, where views read
values and redraw when they change.

[Documentation](https://tyler-keith-thompson.github.io/GlobalStateManagement/documentation/)

## Installation

GlobalStateManagement requires Swift 6.4 and supports macOS 15, iOS 18, tvOS 18, watchOS 11 and visionOS 2
or later.

```swift
dependencies: [
    .package(url: "https://github.com/Tyler-Keith-Thompson/GlobalStateManagement", from: "0.0.1"),
],
```

Then add a product to your target, either the umbrella or individual modules:

```swift
.target(name: "MyApp", dependencies: [
    .product(name: "GlobalStateManagement", package: "GlobalStateManagement"),
    // or, for example:
    // .product(name: "GlobalState", package: "GlobalStateManagement"),
]),
```

## Usage

Every example here is a test in `Tests/GlobalStateManagementTests`, so it cannot drift from the code.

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
```

Async code can follow a value as it changes. The stream starts with the current value:

```swift
let session = GlobalStateContainer()
var limits = session.values(at: \.retryLimit).makeAsyncIterator()

print(try await limits.next())  // Optional(3), the current value
session.set(\.retryLimit, to: 7)
print(try await limits.next())  // Optional(7)
```

A part of the program that needs its own values makes a child container, which reads its
parent's until it writes its own:

```swift
let app = GlobalStateContainer()
let checkout = GlobalStateContainer(parent: app)

print(checkout[\.retryLimit])  // 3, the key's default
app.set(\.retryLimit, to: 5)
print(checkout[\.retryLimit])  // 5, inherited from app
checkout.set(\.retryLimit, to: 1)
print(checkout[\.retryLimit])  // 1, checkout's own override
print(app[\.retryLimit])       // 5, app is unchanged
```

In tests, `withTestContainer(defaults: .globalState) { … }` from DependencyInjection gives each
test a shared root of its own, so tests that run in parallel never see each other's values. Keys
may hold any type; the [documentation](https://tyler-keith-thompson.github.io/GlobalStateManagement/documentation/)
covers both.

## Modules

| Module | Holds |
|---|---|
| `GlobalState` | Keys, `GlobalStateValues` and `GlobalStateContainer`: nested containers you read, write and observe |
| `GlobalStateUI` | `GlobalStateValue` and `globalStateContainer(_:)`: SwiftUI views reading state from a container |

## Development

Bazel is the development build; SwiftPM is the published package. Both are generated from
`scripts/modules.py`.

| Command | Does |
|---|---|
| `just test` | Build and run every test |
| `just verify` | The tests under Bazel and under SwiftPM |
| `just modules` | Regenerate `Package.swift` and every `BUILD.bazel` |
| `just docs` | The DocC site into `.build/docs` |
| `just lint` | SwiftLint and a11y-check over every first-party target |
| `just record-snapshots` | Every snapshot reference, re-recorded into the workspace |
| `just generate` | An Xcode project from the Bazel graph, in `xcode/` |

`AGENTS.md` describes the layout, the workflow and the house rules; `docs/agents/` holds its
step-by-step how-tos.

## License

Apache 2.0. See `LICENSE`.
