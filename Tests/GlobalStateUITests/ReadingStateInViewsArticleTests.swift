// The tests run on the Mac; Linux builds this target empty, without the view-test packages.
#if os(macOS)
import GlobalState
import GlobalStateUI
import SwiftUI
import Testing
import ViewInspector

// The sample in GlobalStateUI.docc/ReadingStateInViews.md. FontSizeLabel adds the test's inspection
// hook, and the screen holds the labels in `let`s so the test can inspect each one: ViewInspector
// evaluates a child's body outside its hierarchy, without the container in its environment, so each
// label is inspected through its own hook.
@MainActor
@Suite("Reading State in Views article", .serialized, .timeLimit(.minutes(1)))
struct ReadingStateInViewsArticleTests {
    @Test("A child container overrides a value for its views, and a parent write redraws only the inheriting view")
    func readAndRedraw() async throws {
        let app = GlobalStateContainer()
        let preview = GlobalStateContainer(parent: app)
        preview.set(\.fontSize, to: 24)
        let inheriting = FontSizeLabel()
        let overriding = FontSizeLabel()
        let screen = VStack {
            inheriting                               // Font size: 14
            overriding.globalStateContainer(preview) // Font size: 24
        }
        .globalStateContainer(app)
        let expectedInheriting = "Font size: 18"
        let expectedOverriding = "Font size: 24"

        try await ViewHosting.host(screen) {
            try await inheriting.inspection.inspect { view in
                _ = try view.find(text: "Font size: 14")
            }

            app.set(\.fontSize, to: 18)

            try await inheriting.inspection.inspect { view in
                let actual = try view.find(text: expectedInheriting).string()

                #expect(actual == expectedInheriting)
            }
            try await overriding.inspection.inspect { view in
                let actual = try view.find(text: expectedOverriding).string()

                #expect(actual == expectedOverriding)
            }
        }
    }
}

private struct FontSizeLabel: View {
    @GlobalStateValue(\.fontSize) private var fontSize
    let inspection = Inspection<Self>()

    var body: some View {
        Text("Font size: \(fontSize)")
            .onReceive(inspection.notice) { inspection.visit(self, $0) }
    }
}

private struct FontSizeKey: GlobalStateKey {
    static let defaultValue = 14
}

extension GlobalStateValues {
    fileprivate var fontSize: Int {
        get { self[FontSizeKey.self] }
        set { self[FontSizeKey.self] = newValue }
    }
}
#endif
