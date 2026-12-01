# GlobalStateManagement: triage charter

## What it is
A Swift library for global state, modeled loosely on SwiftUI's environment. Values are declared by
key, read from anywhere, observed as they change, and held in nested containers so a child scope
inherits its parent's state and can override it, in SwiftUI or out of it. It is built for a core
that any Swift platform can use, with framework support added as separate modules on top.

## In scope
- The core: keys, default values, reading, writing and observing values.
- Nested containers: a parent-to-child hierarchy with inheritance and overrides, usable without
  SwiftUI (command-line tools, servers, tests).
- Scoping: which container is current for a piece of code, and how a child scope is opened.
- Thread safety of the core without actors (`Mutex`, `Atomic`).
- A SwiftUI module: reading values in views, and views redrawing when the values they read change.
- Test support for adopters: isolating state per test, setting values for a test.
- Docs (README, DocC), tests, mutation specs and WASI runs for all of the above.

## Not in scope
- N1. Actors in the core API or implementation. The owner's experience is that actors cause
  trouble with Swift 6 here. Shared state goes behind `Mutex`; a framework module may use
  `@MainActor` only where that framework requires it (SwiftUI views).
- N2. Importing SwiftUI, UIKit, AppKit, Combine or any other UI or Apple-only framework in the core
  module. The core is framework and platform agnostic; framework glue lives in its own module.
- N4. Platform-specific behavior in the core. The core builds and passes its tests on macOS,
  Linux and wasm32-wasi; anything needing one platform goes in a framework module.

## Rules a request must fit
- The core's public API must work without a UI framework: a request that only makes sense in
  SwiftUI belongs to the SwiftUI module.
- A request that adds a dependency to the core must say why the standard library, Foundation,
  Synchronization or the owner's own libraries (DependencyInjection, Afluent) don't cover it.
- Value types for public types (AGENTS.md house rules); mutation through clearly named methods.
- Tests follow AGENTS.md: Swift Testing, deterministic concurrency, no sleeps, no test-only hooks.
- A SwiftUI request must come with a view test that shows the redraw or the read it claims.

## Belongs elsewhere
- A bug or missing feature in dependency injection itself (factories, containers, scopes) →
  DependencyInjection (github.com/Tyler-Keith-Thompson/DependencyInjection), filed in its project.
- A problem with the build, CI, `scripts/modules.py`'s generator or template machinery →
  ProjectTemplate.
- Async pipelines (retry, debounce, sharing a request) → Afluent.

## Kinds, labels and Ready
- feature: new API or behavior. docs: README, DocC or AGENTS.md only. bug: behavior that
  contradicts the docs or tests. friction: something awkward for an agent or adopter (an API that
  took several tries, a misleading error).
- Ready means the item names the module it touches, the behavior wanted and acceptance criteria a
  test or command can show. An item that depends on an open question below is not Ready until
  that question is answered.

## Decisions
- D1. "Use an actor for the store" → no (N1); `Mutex` from Synchronization.
- D2. "Add SwiftUI or Combine conveniences to the core" → no (N2); put them in the SwiftUI module,
  or a new framework module.
- D3. Nested containers follow DependencyInjection's model: a child sees its parent's values and
  overrides them, and an override never leaks up to the parent.
- D4. The core depends on DependencyInjection (owner's answer on GSM-6: "Use DependencyInjection's
  Container and withTestContainer"). The current `GlobalStateContainer` is a `Factory` on DI's
  `Container`, so tests isolate it with `withTestContainer`. Rejected: a core free of DI with an
  optional bridge module (a second way to find the container, and tests would need their own
  isolation), and no DI at all (it would mean writing scoping and test isolation that DI already
  has). A request to drop the dependency or move it into a bridge module contradicts D4.
- D5. Code outside SwiftUI finds the current container by resolving the `globalStateContainer`
  factory from DependencyInjection (D4), and DI's own scoping (`withTestContainer`, its context
  propagation) decides which container a task sees. Code may also pass a `GlobalStateContainer`
  explicitly or make children of one. Rejected: a task-local of this library's own (a second
  scoping mechanism beside DI's), and explicit passing only (no way to reach state from deep code).
  Changed on GSM-30 (owner's choice): code may also read and write the
  shared root without naming a container, through static access on a type of the library's own
  (`GlobalState[\.key]`), which resolves the same factory, so
  test isolation (GSM-6) still applies. Nesting (D3) stays: the static access reaches the root that
  DI resolves, not a store of its own.
- D6. The core notifies through callbacks: `GlobalStateContainer.observe(_:onChange:)` returns a
  `GlobalStateObservation` that stops on `cancel()` or release (GSM-5). The SwiftUI module builds
  its redraws on them with Observation's `ObservationRegistrar` (GSM-11). Rejected: an
  `AsyncSequence` per key (each consumer needs its own task and a buffering policy, and it can be
  added on top of callbacks later), and `withObservationTracking` in the core (it fires once per
  registration and says nothing about the new value).
  Changed on GSM-30 (owner: "I don't want Combine but we have Afluent that can do this"): beside the
  callbacks, the core offers a key's values as an Afluent stream that starts with the current value
  when subscribed, built on `observe(_:onChange:)`. Combine stays
  out of the core (N2); the stream is Afluent's, not Combine's.
- D7. Who may write a value is set by the access level of its property on `GlobalStateValues`. A
  `public internal(set)` property lets every module read the value and only the declaring module
  write it, and a get-only property makes it read-only. Writing is one plain call
  (`container.set(\.key, to:)`) and isn't made awkward on purpose. Rejected: a separate writer
  token or capability type (a second access mechanism beside Swift's own).
- D8. Values need not be `Sendable` (changed on GSM-30, the owner's
  choice). Earlier, `GlobalStateKey.Value: Sendable` was required and a
  non-`Sendable` type had to be wrapped by its owner; that requirement is dropped. Containers are
  still read and written from any thread, so the item that drops it says how a non-`Sendable`
  value stays safe (what the compiler still checks, and what the library promises), without actors
  (N1).
- D9. SwiftUI views read values through the library's own property wrapper,
  `@GlobalStateValue(\.key)`. SwiftUI's `EnvironmentValues` carries only the container
  (`globalStateContainer`), not each value (GSM-10). Rejected: bridging each key into
  `EnvironmentValues` so `@Environment` reads it (every key would need a SwiftUI `EnvironmentKey`
  of its own, and a write to a container wouldn't redraw an `@Environment` reader), and offering
  both (two ways to read one value).
- D10. A view hierarchy uses the containers code gives it: `.globalStateContainer(_:)` puts a
  container the caller made (often a child, `GlobalStateContainer(parent:)`) in the environment,
  and the nearest one wins. Views never create containers on their own. Rejected: a modifier that
  makes a child container implicitly for each override (its lifetime would follow SwiftUI's view
  identity, so values could reset on a redraw, and code outside the view couldn't reach it).
- D11. Observers run synchronously on the thread that wrote, outside every lock (GSM-5). The
  SwiftUI module doesn't hop either: a view's subscription keeps its state behind `Mutex` and tells
  SwiftUI through a `Sendable` `ObservationRegistrar`, so a write on any thread redraws the view
  (owner's feedback on GSM-11: "it should be using a mutex. So it shouldn't matter what thread").
  Rejected: delivering on the main actor or a queue (it adds a hop and an ordering question to
  every write, and the core has no executor of its own).
- D12. SwiftUI is the only framework module planned. A request for another (UIKit, AppKit, a
  server framework) is in scope as a new module beside `GlobalStateUI`, built on the core's
  `observe(_:onChange:)` as D2 says, once a request names the framework and what it needs.
  Rejected: building UIKit or AppKit modules ahead of a request (code nobody uses yet).
- D13. Values live in memory only. Persisting them (UserDefaults, files) is the adopter's job: read
  from the store at startup and write into a container, and observe the container to save. A
  request to persist values inside the library is not in scope. Rejected: a persistence layer in
  the core (it would reach disk, which the core never does).

## Open questions
- None.
