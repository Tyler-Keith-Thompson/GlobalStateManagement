// The tests run on the Mac; Linux builds this target empty, without the view-test packages.
#if os(macOS)
import GlobalState
import GlobalStateUI
import SnapshotTesting
import SwiftUI
import Testing

// ImageRenderer draws the view without a window, at a fixed scale, in the color scheme the test
// asks for, so a snapshot doesn't depend on the Mac's own appearance or display. macOS doesn't scale
// text with Dynamic Type, so the Mac pins light and dark only.
@MainActor
@Suite("RetryLimitBadge: snapshots", .timeLimit(.minutes(1)))
struct RetryLimitBadgeSnapshotTests {
    @Test("A badge showing a value from its container", arguments: [ColorScheme.light, .dark])
    func badgeFromContainer(colorScheme: ColorScheme) throws {
        let container = GlobalStateContainer()
        container.set(\.badgeRetryLimit, to: 5)
        let sut = RetryLimitBadge()
            .globalStateContainer(container)
            .background(.background)
            .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: sut)
        renderer.scale = 2

        let actual = try #require(renderer.nsImage)

        assertSnapshot(of: actual, as: .image(perceptualPrecision: 0.98), named: "\(colorScheme)")
    }
}

/// The example view: a retry limit read from global state, with an icon and a caption.
private struct RetryLimitBadge: View {
    @GlobalStateValue(\.badgeRetryLimit) private var retryLimit
    @ScaledMetric(relativeTo: .title) private var spacing = 12

    var body: some View {
        HStack(spacing: spacing) {
            Image(systemName: "arrow.clockwise")
                .accessibilityHidden(true)
            Text("Retries: \(retryLimit)")
        }
        .font(.title)
        .accessibilityElement(children: .combine)
        .padding(spacing * 2)
    }
}

private struct BadgeRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate var badgeRetryLimit: Int {
        get { self[BadgeRetryLimitKey.self] }
        set { self[BadgeRetryLimitKey.self] = newValue }
    }
}
#endif
