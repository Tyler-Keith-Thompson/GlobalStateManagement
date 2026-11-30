// The samples in GlobalState.docc/KeysAndContainers.md, verbatim. Each `print` there is an
// `#expect` here, or a line recorded and compared, with the value its comment shows.

import GlobalState
import Synchronization
import Testing

struct ThemeNameKey: GlobalStateKey {
    static let defaultValue = "Light"
}

extension GlobalStateValues {
    var themeName: String {
        get { self[ThemeNameKey.self] }
        set { self[ThemeNameKey.self] = newValue }
    }
}

extension GlobalStateValues {
    var isDarkTheme: Bool { themeName == "Dark" }
}

@Suite("Keys and Containers article")
struct KeysAndContainersArticleTests {
    @Test("Nest containers")
    func nestContainers() {
        let app = GlobalStateContainer()
        let settings = GlobalStateContainer(parent: app)

        settings.set(\.themeName, to: "Dark")
        app.set(\.themeName, to: "Sepia")
        #expect(settings[\.themeName] == "Dark")  // Dark, settings' own override
        #expect(app[\.themeName] == "Sepia")      // Sepia

        settings.removeValue(at: \.themeName)
        #expect(settings[\.themeName] == "Sepia")  // Sepia, inherited from app again
    }

    @Test("Observe a value")
    func observeValue() {
        let app = GlobalStateContainer()
        let settings = GlobalStateContainer(parent: app)
        let printed = Printed()
        let expected = ["Theme: Contrast"]

        let observation = settings.observe(\.themeName) { name in
            printed.append("Theme: \(name)")
        }
        app.set(\.themeName, to: "Contrast")  // prints "Theme: Contrast"
        observation.cancel()
        app.set(\.themeName, to: "Light")     // prints nothing

        let actual = printed.lines
        #expect(actual == expected)
    }

    @Test("Derive a value")
    func deriveValue() {
        let printed = Printed()
        let expected = ["Dark: true"]

        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let darkObservation = child.observe(\.isDarkTheme) { isDark in
            printed.append("Dark: \(isDark)")
        }
        parent.set(\.themeName, to: "Dark")  // prints "Dark: true"
        #expect(child[\.isDarkTheme])        // true

        let actual = printed.lines
        #expect(actual == expected)
        darkObservation.cancel()
    }
}

/// The lines the article's sample prints.
private final class Printed: Sendable {
    private let storage = Mutex<[String]>([])

    var lines: [String] {
        storage.withLock { $0 }
    }

    func append(_ line: String) {
        storage.withLock { $0.append(line) }
    }
}
