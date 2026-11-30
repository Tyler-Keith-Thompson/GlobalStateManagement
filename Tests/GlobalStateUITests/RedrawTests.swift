// The tests run on the Mac; Linux builds this target empty, without the view-test packages.
#if os(macOS)
import GlobalState
import GlobalStateUI
import Synchronization
import SwiftUI
import Testing
import ViewInspector

@MainActor
@Suite("GlobalStateValue: redrawing when a value changes", .serialized, .timeLimit(.minutes(1)))
struct RedrawTests {
    @Test("A write to the view's container redraws it with the new value")
    func redrawsOnWrite() async throws {
        let container = GlobalStateContainer()
        let expected = "Retries: 8"
        let sut = RedrawnLabel()

        try await ViewHosting.host(sut.globalStateContainer(container)) {
            try await sut.inspection.inspect { view in
                _ = try view.find(text: "Retries: 3")
            }

            container.set(\.redrawnRetryLimit, to: 8)

            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A write from another thread redraws the view")
    func redrawsOnBackgroundWrite() async throws {
        let container = GlobalStateContainer()
        let expected = "Retries: 8"
        let sut = RedrawnLabel()

        try await ViewHosting.host(sut.globalStateContainer(container)) {
            try await sut.inspection.inspect { view in
                _ = try view.find(text: "Retries: 3")
            }

            await Task.detached { container.set(\.redrawnRetryLimit, to: 8) }.value

            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A write to the parent redraws a view under a child container that doesn't override the key")
    func redrawsOnInheritedWrite() async throws {
        let parent = GlobalStateContainer()
        let child = GlobalStateContainer(parent: parent)
        let expected = "Retries: 8"
        let sut = RedrawnLabel()

        try await ViewHosting.host(sut.globalStateContainer(child)) {
            try await sut.inspection.inspect { view in
                _ = try view.find(text: "Retries: 3")
            }

            parent.set(\.redrawnRetryLimit, to: 8)

            try await sut.inspection.inspect { view in
                let actual = try view.find(text: expected).string()

                #expect(actual == expected)
            }
        }
    }

    @Test("A view given another container redraws on writes to the new one")
    func followsNewContainer() async throws {
        let first = GlobalStateContainer()
        let second = GlobalStateContainer()
        let bodies = BodyCount()
        let sut = ContainerSwitcher(first: first, second: second, bodies: bodies)

        try await ViewHosting.host(sut) {
            try await sut.inspection.inspect { view in
                try view.find(button: "Use the second container").tap()
            }
            try await sut.inspection.inspect { _ in }
            let bodiesBefore = bodies.value

            second.set(\.redrawnRetryLimit, to: 8)

            try await sut.inspection.inspect { _ in
                #expect(bodies.value > bodiesBefore)
            }
        }
    }

    @Test("A view that doesn't read the changed key doesn't re-evaluate its body")
    func otherViewsKeepTheirBodies() async throws {
        let container = GlobalStateContainer()
        let retryBodies = BodyCount()
        let timeoutBodies = BodyCount()
        let sut = TwoCountedLabels(retryBodies: retryBodies, timeoutBodies: timeoutBodies)

        // The inspections only wait for SwiftUI to update: searching the labels would evaluate
        // their bodies again and spoil the counts.
        try await ViewHosting.host(sut.globalStateContainer(container)) {
            try await sut.inspection.inspect { _ in }
            let expectedTimeoutBodies = timeoutBodies.value
            let retryBodiesBefore = retryBodies.value

            container.set(\.redrawnRetryLimit, to: 8)

            try await sut.inspection.inspect { _ in
                #expect(retryBodies.value > retryBodiesBefore)
                #expect(timeoutBodies.value == expectedTimeoutBodies)
            }
        }
    }
}

/// Shows the retry limit it reads from global state.
private struct RedrawnLabel: View {
    @GlobalStateValue(\.redrawnRetryLimit) private var retryLimit
    let inspection = Inspection<Self>()

    var body: some View {
        Text("Retries: \(retryLimit)")
            .onReceive(inspection.notice) { inspection.visit(self, $0) }
    }
}

/// A counted label under one of two containers, with a button that switches to the second.
private struct ContainerSwitcher: View {
    let first: GlobalStateContainer
    let second: GlobalStateContainer
    let bodies: BodyCount
    @State private var usesSecond = false
    let inspection = Inspection<Self>()

    var body: some View {
        VStack {
            CountedRetryLabel(bodies: bodies)
            Button("Use the second container") { usesSecond = true }
                .accessibilityLabel("Use the second container")
        }
        .globalStateContainer(usesSecond ? second : first)
        .onReceive(inspection.notice) { inspection.visit(self, $0) }
    }
}

/// Two labels, each reading one key and counting its body's evaluations.
private struct TwoCountedLabels: View {
    let retryBodies: BodyCount
    let timeoutBodies: BodyCount
    let inspection = Inspection<Self>()

    var body: some View {
        VStack {
            CountedRetryLabel(bodies: retryBodies)
            CountedTimeoutLabel(bodies: timeoutBodies)
        }
        .onReceive(inspection.notice) { inspection.visit(self, $0) }
    }
}

private struct CountedRetryLabel: View {
    let bodies: BodyCount
    @GlobalStateValue(\.redrawnRetryLimit) private var retryLimit

    var body: some View {
        bodies.increment()
        return Text("Retries: \(retryLimit)")
    }
}

private struct CountedTimeoutLabel: View {
    let bodies: BodyCount
    @GlobalStateValue(\.redrawnTimeoutSeconds) private var timeoutSeconds

    var body: some View {
        bodies.increment()
        return Text("Timeout: \(timeoutSeconds)")
    }
}

/// How many times a body was evaluated.
private final class BodyCount: Sendable {
    private let count = Mutex(0)

    var value: Int {
        count.withLock { $0 }
    }

    func increment() {
        count.withLock { $0 += 1 }
    }
}

private struct RedrawnRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct RedrawnTimeoutSecondsKey: GlobalStateKey {
    static let defaultValue = 30
}

extension GlobalStateValues {
    fileprivate var redrawnRetryLimit: Int {
        get { self[RedrawnRetryLimitKey.self] }
        set { self[RedrawnRetryLimitKey.self] = newValue }
    }

    fileprivate var redrawnTimeoutSeconds: Int {
        get { self[RedrawnTimeoutSecondsKey.self] }
        set { self[RedrawnTimeoutSecondsKey.self] = newValue }
    }
}
#endif
