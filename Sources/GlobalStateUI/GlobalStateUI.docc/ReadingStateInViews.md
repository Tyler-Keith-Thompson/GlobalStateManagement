# Reading State in Views

Give views a container, read values in them, and know when they redraw.

## Read a value

``SwiftUICore/View/globalStateContainer(_:)`` puts a ``/GlobalState/GlobalStateContainer`` in a
view hierarchy's environment. Any view below it reads a value with ``GlobalStateValue`` and the key
path of the value's property. A view with no container in its environment reads the key's default.

Give part of the hierarchy a child container to override values there. The nearest container wins,
and the child still inherits whatever it doesn't override.

```swift
struct FontSizeLabel: View {
    @GlobalStateValue(\.fontSize) private var fontSize

    var body: some View {
        Text("Font size: \(fontSize)")
    }
}

let app = GlobalStateContainer()
let preview = GlobalStateContainer(parent: app)
preview.set(\.fontSize, to: 24)

let screen = VStack {
    FontSizeLabel()                               // Font size: 14
    FontSizeLabel().globalStateContainer(preview) // Font size: 24
}
.globalStateContainer(app)
```

## When views redraw

A view redraws when the value its container reads at its key path changes, whether the write went
to its own container or to an ancestor it inherits from. After `app.set(\.fontSize, to: 18)`, the
first label shows 18. The second label's container overrides the value, so it keeps 24 and isn't
redrawn.

A view that reads a different key keeps its body. A write may come from any thread; the writer
doesn't need to hop to the main actor for the view to redraw. When a view's environment gives it a
different container, the view reads and observes the new one.
