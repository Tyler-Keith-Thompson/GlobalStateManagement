# Keys and Containers

Declare a value, read and write it from anywhere, nest containers, observe a value, and isolate tests.

## Declare a key

A key is a type that conforms to ``GlobalStateKey``. It names one value and gives its default, which
every container reads until someone writes the value. A computed property on
``GlobalStateValues`` then names the value by key path, which is how every other call refers to it.

```swift
struct ThemeNameKey: GlobalStateKey {
    static let defaultValue = "Light"
}

extension GlobalStateValues {
    var themeName: String {
        get { self[ThemeNameKey.self] }
        set { self[ThemeNameKey.self] = newValue }
    }
}
```

The property's access level controls who may write. Declare it `public internal(set)` and other
modules can read the value, while only the declaring module can write it.

## Read and write from anywhere

``GlobalStateContainer``'s static members read and write the shared root, the container the
program's code shares, so code that holds no container still reaches every value:

```swift
GlobalStateContainer.set(\.themeName, to: "Dark")
print(GlobalStateContainer[\.themeName])  // Dark
```

The shared root is the one `Container.globalStateContainer` resolves through DependencyInjection.
The property's access level still decides who may write: a `public internal(set)` property can't be
written through the static members from another module.

## Nest containers

A ``GlobalStateContainer`` holds values. Create one for the whole program, then a child for each
part that needs its own values. A child reads its own value first, then its parent's, then its
grandparent's, and falls back to the key's default. Parents are read live, so a later write to a
parent shows through every child that hasn't overridden the key.

A write stays in the container it was made to and never reaches a parent or a sibling. Removing a
child's value with ``GlobalStateContainer/removeValue(at:)`` makes the child read its parent's again.

```swift
let app = GlobalStateContainer()
let settings = GlobalStateContainer(parent: app)

settings.set(\.themeName, to: "Dark")
app.set(\.themeName, to: "Sepia")
print(settings[\.themeName])  // Dark, settings' own override
print(app[\.themeName])       // Sepia

settings.removeValue(at: \.themeName)
print(settings[\.themeName])  // Sepia, inherited from app again
```

## Observe a value

``GlobalStateContainer/observe(_:onChange:)`` calls a closure with the new value each time the value
the container reads changes. That includes a write to an ancestor the container inherits from, and
a removal that changes what it reads. A write to an ancestor whose value the container overrides
changes nothing there, so the closure isn't called.

The closure runs synchronously on the thread that wrote, after the container's lock is released, so
it may read or write containers itself. Observation lasts as long as the returned
``GlobalStateObservation``: call ``GlobalStateObservation/cancel()`` or release it to stop.

```swift
let observation = settings.observe(\.themeName) { name in
    print("Theme: \(name)")
}
app.set(\.themeName, to: "Contrast")  // prints "Theme: Contrast"
observation.cancel()
app.set(\.themeName, to: "Light")     // prints nothing
```

## Follow a value from async code

``GlobalStateContainer/values(at:)`` gives the same changes as an asynchronous sequence that starts
with the current value. Each iteration observes the container until it ends, either because its
task is cancelled or because its iterator is released.

```swift
var themes = settings.values(at: \.themeName).makeAsyncIterator()
print(try await themes.next())  // Optional("Light"), the current value
app.set(\.themeName, to: "Sepia")
print(try await themes.next())  // Optional("Sepia")
```

The stream's values must be `Sendable`, since each one reaches the task that iterates.

## Derive a value

A get-only property on ``GlobalStateValues`` can compute a value from other keys. Read and observe
it like any other: a container reads it from the keys it uses, and an observer of it is told each
time a write changes one of those keys, once per write, with the newly computed value.

```swift
extension GlobalStateValues {
    var isDarkTheme: Bool { themeName == "Dark" }
}

let parent = GlobalStateContainer()
let child = GlobalStateContainer(parent: parent)
let darkObservation = child.observe(\.isDarkTheme) { isDark in
    print("Dark: \(isDark)")
}
parent.set(\.themeName, to: "Dark")  // prints "Dark: true"
print(child[\.isDarkTheme])          // true
```

## Store any value

A key's value may be any type. A container guards its own storage with its lock and hands back a
copy on every read, so a value type is safe to use wherever it was read. A class stored in a
container is shared by everyone who reads it, so keep its own state safe across threads, or use it
on one thread or actor. See ``GlobalStateKey/Value``.

## Isolate tests

Swift Testing runs tests in parallel, so tests that share one root would see each other's writes.
Pass ``DependencyInjection/TestDefaults/globalState`` to DependencyInjection's `withTestContainer`
and each test gets a fresh, empty shared root, gone when the test ends:

```swift
withTestContainer(defaults: .globalState) {
    GlobalStateContainer.set(\.themeName, to: "Contrast")
    print(GlobalStateContainer[\.themeName])  // Contrast, in this test alone
}
```
