// The tests run on the Mac; Linux builds this target empty, without the view-test packages.
#if os(macOS)
import GlobalState
import GlobalStateUI
import SwiftUI
import Testing
import ViewInspector

@MainActor
@Suite("GlobalStateValue: reading state in a view", .serialized, .timeLimit(.minutes(1)))
struct GlobalStateValueTests {
    @Test("A view shows a value set in the container it was given")
    func readsGivenContainer() async throws {
        let container = GlobalStateContainer()
        container.set(\.shownRetryLimit, to: 5)
        let expected = "Retries: 5"
        let sut = RetryLimitLabel()

        try await ViewHosting.host(sut.globalStateContainer(container)) {
            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A view under a child container shows the child's override")
    func readsChildOverride() async throws {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        parent.set(\.shownRetryLimit, to: 5)
        child.set(\.shownRetryLimit, to: 1)
        let expected = "Retries: 1"
        let sut = RetryLimitLabel()

        try await ViewHosting.host(sut.globalStateContainer(child)) {
            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A view under a child container shows a value it inherits from the parent")
    func readsInheritedValue() async throws {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        parent.set(\.shownRetryLimit, to: 5)
        let expected = "Retries: 5"
        let sut = RetryLimitLabel()

        try await ViewHosting.host(sut.globalStateContainer(child)) {
            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("The nearest container set in the hierarchy wins")
    func innerContainerWins() async throws {
        let outer = GlobalStateContainer()
        let inner = GlobalStateContainer()
        outer.set(\.shownRetryLimit, to: 5)
        inner.set(\.shownRetryLimit, to: 9)
        let expected = "Retries: 9"
        let sut = RetryLimitLabel()

        try await ViewHosting.host(sut.globalStateContainer(inner).globalStateContainer(outer)) {
            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A view with no container shows the key's default")
    func noContainerReadsDefault() async throws {
        let expected = "Retries: 3"
        let sut = RetryLimitLabel()

        try await ViewHosting.host(sut) {
            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }
}

/// Shows the retry limit it reads from global state.
private struct RetryLimitLabel: View {
    @GlobalStateValue(\.shownRetryLimit) private var retryLimit
    let inspection = Inspection<Self>()

    var body: some View {
        Text("Retries: \(retryLimit)")
            .onReceive(inspection.notice) { inspection.visit(self, $0) }
    }
}

private struct ShownRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate var shownRetryLimit: Int {
        get { self[ShownRetryLimitKey.self] }
        set { self[ShownRetryLimitKey.self] = newValue }
    }
}
#endif
