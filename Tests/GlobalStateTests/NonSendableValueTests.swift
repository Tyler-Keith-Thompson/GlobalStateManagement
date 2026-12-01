// Each test is self-contained: it declares its own keys and states its own expectations, so it can
// be copied into another file and still run. Nothing here is shared but the imports.

import GlobalState
import Synchronization
import Testing

@Suite("Keys whose values aren't Sendable")
struct NonSendableValueTests {
    @Test("A non-Sendable value round-trips through a container's set and read")
    func roundTrip() {
        let sut = GlobalStateContainer()
        let expected = "draft"

        sut.set(\.unsentDraft, to: Draft(text: expected))

        let actual = sut[\.unsentDraft].text
        #expect(actual == expected)
    }

    @Test("A read of an unwritten non-Sendable key returns its default")
    func unwrittenReadsDefault() {
        let sut = GlobalStateContainer()
        let expected = ""

        let actual = sut[\.unsentDraft].text

        #expect(actual == expected)
    }

    @Test("A child container inherits its parent's non-Sendable value")
    func childInherits() {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected = "from parent"

        parent.set(\.unsentDraft, to: Draft(text: expected))

        let actual = child[\.unsentDraft].text
        #expect(actual == expected)
    }

    @Test("Removing a non-Sendable value reads the default again")
    func removeReadsDefault() {
        let sut = GlobalStateContainer()
        let expected = ""
        sut.set(\.unsentDraft, to: Draft(text: "gone"))

        sut.removeValue(at: \.unsentDraft)

        let actual = sut[\.unsentDraft].text
        #expect(actual == expected)
    }

    @Test("A stored reference type is shared, not copied: the reader sees the same instance")
    func referenceIsShared() {
        let sut = GlobalStateContainer()
        let expected = Notebook()

        sut.set(\.openNotebook, to: expected)

        let actual = sut[\.openNotebook]
        #expect(actual === expected)
    }

    @Test("An observer of a non-Sendable key is told each new value")
    func observerIsTold() {
        let sut = GlobalStateContainer()
        let expected = ["first", "second"]
        let told = ToldTexts()
        let observation = sut.observe(\.unsentDraft) { told.append($0.text) }

        sut.set(\.unsentDraft, to: Draft(text: "first"))
        sut.set(\.unsentDraft, to: Draft(text: "second"))

        let actual = told.texts
        #expect(actual == expected)
        observation.cancel()
    }
}

/// A value type holding a non-Sendable reference, so it isn't Sendable itself.
private struct Draft {
    let text: String
    let notebook = Notebook()
}

/// A plain class, not Sendable.
private final class Notebook {}

// Sendable so the observer's @Sendable callback can append to it.
private final class ToldTexts: Sendable {
    private let recorded = Mutex<[String]>([])

    var texts: [String] {
        recorded.withLock { $0 }
    }

    func append(_ text: String) {
        recorded.withLock { $0.append(text) }
    }
}

private struct UnsentDraftKey: GlobalStateKey {
    static var defaultValue: Draft { Draft(text: "") }
}

private struct OpenNotebookKey: GlobalStateKey {
    static var defaultValue: Notebook { Notebook() }
}

extension GlobalStateValues {
    fileprivate var unsentDraft: Draft {
        get { self[UnsentDraftKey.self] }
        set { self[UnsentDraftKey.self] = newValue }
    }

    fileprivate var openNotebook: Notebook {
        get { self[OpenNotebookKey.self] }
        set { self[OpenNotebookKey.self] = newValue }
    }
}
