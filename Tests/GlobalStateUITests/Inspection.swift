// The tests run on the Mac; Linux builds this target empty, without the view-test packages.
#if os(macOS)
// https://github.com/nalexn/ViewInspector/blob/0.10.5/guide.md#approach-2
import Combine
import ViewInspector

/// Lets ViewInspector read a test's view after SwiftUI has updated it: a test sends a line
/// number, and the view hands itself to the callback registered for it. The module has no views
/// of its own, so the hook lives with the test views that carry it.
final class Inspection<V>: @unchecked Sendable, InspectionEmissary {
    let notice = PassthroughSubject<UInt, Never>()
    var callbacks = [UInt: (V) -> Void]()

    func visit(_ view: V, _ line: UInt) {
        if let callback = callbacks.removeValue(forKey: line) {
            callback(view)
        }
    }
}
#endif
