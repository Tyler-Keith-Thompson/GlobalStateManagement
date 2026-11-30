import GlobalState
import Logging
import Synchronization
import Testing

// swift-log takes one handler factory per process, and a container's logger is made from it at
// its first log. This target is its own process, and every test reads `bootstrapped` before it
// touches a container, so the capturing handler is in place first. Each test then sets its own
// capture for its task, so the tests can run in parallel.
private let bootstrapped: Void = LoggingSystem.bootstrap { label in CapturingLogHandler(label: label) }

@Suite("GlobalStateContainer: debug logging of writes and removals")
struct ContainerLoggingTests {
    @Test("A write logs one debug entry naming the key and the container")
    func writeLogsOneEntry() {
        _ = bootstrapped
        let capture = LogCapture(level: .debug)
        let sut = GlobalStateContainer()
        let expectedLevel = Logger.Level.debug
        let expectedLabel = "GlobalState.GlobalStateContainer"

        LogCapture.$current.withValue(capture) {
            sut.set(\.loggedRetryLimit, to: 5)
        }

        let actual = capture.entries
        #expect(actual.count == 1)
        #expect(actual.first?.level == expectedLevel)
        #expect(actual.first?.label == expectedLabel)
        #expect(actual.first?.message.hasPrefix("Set LoggedRetryLimitKey in container 0x") == true)
    }

    @Test("A removal that drops a value logs one debug entry naming the key and the container")
    func removalLogsOneEntry() {
        _ = bootstrapped
        let capture = LogCapture(level: .debug)
        let sut = GlobalStateContainer()
        sut.set(\.loggedRetryLimit, to: 5)
        let expectedLevel = Logger.Level.debug

        LogCapture.$current.withValue(capture) {
            sut.removeValue(at: \.loggedRetryLimit)
        }

        let actual = capture.entries
        #expect(actual.count == 1)
        #expect(actual.first?.level == expectedLevel)
        #expect(actual.first?.message.hasPrefix("Removed LoggedRetryLimitKey in container 0x") == true)
    }

    @Test("Removing a value the container doesn't have logs nothing")
    func emptyRemovalLogsNothing() {
        _ = bootstrapped
        let capture = LogCapture(level: .debug)
        let sut = GlobalStateContainer()

        LogCapture.$current.withValue(capture) {
            sut.removeValue(at: \.loggedRetryLimit)
        }

        let actual = capture.entries
        #expect(actual.isEmpty)
    }

    @Test("Entries name the container, so two containers' entries differ")
    func entriesNameTheirContainer() {
        _ = bootstrapped
        let capture = LogCapture(level: .debug)
        let first = GlobalStateContainer()
        let second = GlobalStateContainer()

        LogCapture.$current.withValue(capture) {
            first.set(\.loggedRetryLimit, to: 5)
            second.set(\.loggedRetryLimit, to: 5)
        }

        let actual = capture.entries.map(\.message)
        #expect(actual.count == 2)
        #expect(actual.first != actual.last)
    }

    @Test("No entry includes the value written or removed")
    func entriesNeverIncludeTheValue() {
        _ = bootstrapped
        let capture = LogCapture(level: .debug)
        let sut = GlobalStateContainer()
        let secret = "secret-token-9137"

        LogCapture.$current.withValue(capture) {
            sut.set(\.loggedToken, to: secret)
            sut.removeValue(at: \.loggedToken)
        }

        let actual = capture.entries.map(\.message)
        #expect(actual.count == 2)
        #expect(actual.allSatisfy { !$0.contains(secret) })
    }

    // Naming the keys writes once more through the key path, into empty values, so the key's
    // setter runs once more when the message is built: twice for a write (finding the keys, then
    // the write itself) when the level filters the entry out, three times when it lets it through.
    @Test("A write whose debug entry the log level filters out builds no message")
    func filteredLevelBuildsNoMessage() {
        _ = bootstrapped
        let filtered = LogCapture(level: .info)
        let shown = LogCapture(level: .debug)
        let filteredSetters = SetterCount()
        let shownSetters = SetterCount()
        let sut = GlobalStateContainer()
        let expectedFiltered = 2
        let expectedShown = 3

        SetterCount.$current.withValue(filteredSetters) {
            LogCapture.$current.withValue(filtered) {
                sut.set(\.countedRetryLimit, to: 5)
            }
        }
        SetterCount.$current.withValue(shownSetters) {
            LogCapture.$current.withValue(shown) {
                sut.set(\.countedRetryLimit, to: 6)
            }
        }

        #expect(filtered.entries.isEmpty)
        #expect(filteredSetters.value == expectedFiltered)
        #expect(shownSetters.value == expectedShown)
    }
}

/// One captured log entry.
private struct CapturedEntry: Sendable {
    let label: String
    let level: Logger.Level
    let message: String
}

/// The log level a test sets, and the entries logged in its task.
private final class LogCapture: Sendable {
    @TaskLocal static var current: LogCapture?

    let level: Logger.Level
    private let recorded = Mutex<[CapturedEntry]>([])

    init(level: Logger.Level) {
        self.level = level
    }

    var entries: [CapturedEntry] {
        recorded.withLock { $0 }
    }

    func append(_ entry: CapturedEntry) {
        recorded.withLock { $0.append(entry) }
    }
}

/// A handler that reads its level from the current task's capture and records into it.
private struct CapturingLogHandler: LogHandler {
    let label: String
    var metadata: Logger.Metadata = [:]

    // The level comes from the task's capture; with none, only errors pass, so a stray log from
    // outside a capture records nothing.
    var logLevel: Logger.Level {
        get { LogCapture.current?.level ?? .error }
        set { _ = newValue }
    }

    subscript(metadataKey key: String) -> Logger.Metadata.Value? {
        get { metadata[key] }
        set { metadata[key] = newValue }
    }

    func log(event: LogEvent) {
        LogCapture.current?.append(CapturedEntry(label: label, level: event.level, message: "\(event.message)"))
    }
}

/// How many times the counted key's setter ran in a task.
private final class SetterCount: Sendable {
    @TaskLocal static var current: SetterCount?

    private let count = Mutex(0)

    var value: Int {
        count.withLock { $0 }
    }

    func increment() {
        count.withLock { $0 += 1 }
    }
}

private struct LoggedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

private struct LoggedTokenKey: GlobalStateKey {
    static let defaultValue = ""
}

private struct CountedRetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate var loggedRetryLimit: Int {
        get { self[LoggedRetryLimitKey.self] }
        set { self[LoggedRetryLimitKey.self] = newValue }
    }

    fileprivate var loggedToken: String {
        get { self[LoggedTokenKey.self] }
        set { self[LoggedTokenKey.self] = newValue }
    }

    fileprivate var countedRetryLimit: Int {
        get { self[CountedRetryLimitKey.self] }
        set {
            SetterCount.current?.increment()
            self[CountedRetryLimitKey.self] = newValue
        }
    }
}
