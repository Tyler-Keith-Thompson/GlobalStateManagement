// Property tests of nested containers against a naive reference: a list of nodes, each with an
// optional parent and its own values, where a read walks the parent chain and falls back to the
// key's default. After every step a test compares every key's read at every container, one row
// per container in creation order and one column per Setting, and stops that run at the first
// mismatch so a failing seed reports once. Each test is self-contained; the keys, operations and
// reference below are this file's fixture data. Both tests draw every operation from a seeded
// Xoshiro256StarStar through SwiftPRNG's platform-stable draws, so a failure reproduces from the
// seed in its message alone.

import Generators
import GlobalState
import GlobalStateManagementTestSupport
import PropertyBased
import Sampling
import Testing

@Suite("Nested containers: properties")
struct NestedContainerPropertyTests {
    @Test(
        "After every create, write or removal, each key at every container reads as the reference's",
        .tags(.randomized)
    )
    func matchesReference() async {
        let operationCount = 80
        let values: ClosedRange<Int> = -1_000 ... 1_000

        await propertyCheck(count: 200, input: Gen.uint64()) { seed in
            var generator = Xoshiro256StarStar(seed: seed)
            var containers = [GlobalStateContainer()]
            var reference = ReferenceHierarchy()

            for step in 0 ..< operationCount {
                let operation = generator.nestingOperation(nodeCount: containers.count, values: values)
                switch operation {
                case let .createChild(parent):
                    containers.append(GlobalStateContainer(parent: containers[parent]))
                    reference.addChild(of: parent)
                case let .write(node, setting, value):
                    containers[node].set(setting.keyPath, to: value)
                    reference.nodes[node].values[setting] = value
                case let .remove(node, setting):
                    containers[node].removeValue(at: setting.keyPath)
                    reference.nodes[node].values[setting] = nil
                }

                let expected = containers.indices.map { node in
                    Setting.allCases.map { reference.value(of: $0, at: node) }
                }
                let actual = containers.map { container in
                    Setting.allCases.map { container[$0.keyPath] }
                }
                #expect(actual == expected, "seed \(seed), step \(step), after \(operation)")
                if actual != expected { break }
            }
        }
    }

    @Test(
        "A seeded sequence of creates, writes and removals matches the reference at every container",
        .tags(.randomized)
    )
    func seededMatchesReference() {
        let seeds: Range<UInt64> = 0 ..< 50
        let operationCount = 120
        let values: ClosedRange<Int> = -1_000_000 ... 1_000_000

        for seed in seeds {
            var generator = Xoshiro256StarStar(seed: seed)
            var containers = [GlobalStateContainer()]
            var reference = ReferenceHierarchy()

            for step in 0 ..< operationCount {
                let operation = generator.nestingOperation(nodeCount: containers.count, values: values)
                switch operation {
                case let .createChild(parent):
                    containers.append(GlobalStateContainer(parent: containers[parent]))
                    reference.addChild(of: parent)
                case let .write(node, setting, value):
                    containers[node].set(setting.keyPath, to: value)
                    reference.nodes[node].values[setting] = value
                case let .remove(node, setting):
                    containers[node].removeValue(at: setting.keyPath)
                    reference.nodes[node].values[setting] = nil
                }

                let expected = containers.indices.map { node in
                    Setting.allCases.map { reference.value(of: $0, at: node) }
                }
                let actual = containers.map { container in
                    Setting.allCases.map { container[$0.keyPath] }
                }
                #expect(actual == expected, "seed \(seed), step \(step), after \(operation)")
                if actual != expected { break }
            }
        }
    }
}

/// One of the three Int keys the properties run over, with its key path and default.
private enum Setting: CaseIterable, Hashable, Sendable {
    case pageSize
    case cacheCapacity
    case logLevel

    var keyPath: WritableKeyPath<GlobalStateValues, Int> {
        switch self {
        case .pageSize: \.pageSize
        case .cacheCapacity: \.cacheCapacity
        case .logLevel: \.logLevel
        }
    }

    var defaultValue: Int {
        switch self {
        case .pageSize: PageSizeKey.defaultValue
        case .cacheCapacity: CacheCapacityKey.defaultValue
        case .logLevel: LogLevelKey.defaultValue
        }
    }
}

/// A step of a run, naming containers by their index in creation order (0 is the root).
private enum NestingOperation: Sendable {
    case createChild(of: Int)
    case write(Int, Setting, Int)
    case remove(Int, Setting)
}

/// The naive model: every container as a node holding its parent's index and its own values.
private struct ReferenceHierarchy {
    struct Node {
        var parent: Int?
        var values: [Setting: Int] = [:]
    }

    var nodes = [Node(parent: nil)]

    mutating func addChild(of parent: Int) {
        nodes.append(Node(parent: parent))
    }

    /// The node's own value, else the nearest ancestor's, else the setting's default.
    func value(of setting: Setting, at index: Int) -> Int {
        var current: Int? = index
        while let node = current {
            if let value = nodes[node].values[setting] { return value }
            current = nodes[node].parent
        }
        return setting.defaultValue
    }
}

extension Xoshiro256StarStar {
    /// The next operation, from platform-stable draws: a child a quarter of the time, otherwise
    /// a write or (less often) a removal, each at a node drawn from the `nodeCount` that exist.
    fileprivate mutating func nestingOperation(nodeCount: Int, values: ClosedRange<Int>) -> NestingOperation {
        let node = integer(in: 0 ..< nodeCount)
        if bernoulli(0.25) { return .createChild(of: node) }
        let setting = Setting.allCases[integer(in: 0 ..< Setting.allCases.count)]
        if bernoulli(0.7) { return .write(node, setting, integer(in: values)) }
        return .remove(node, setting)
    }
}

private struct PageSizeKey: GlobalStateKey {
    static let defaultValue = 20
}

private struct CacheCapacityKey: GlobalStateKey {
    static let defaultValue = 512
}

private struct LogLevelKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate var pageSize: Int {
        get { self[PageSizeKey.self] }
        set { self[PageSizeKey.self] = newValue }
    }

    fileprivate var cacheCapacity: Int {
        get { self[CacheCapacityKey.self] }
        set { self[CacheCapacityKey.self] = newValue }
    }

    fileprivate var logLevel: Int {
        get { self[LogLevelKey.self] }
        set { self[LogLevelKey.self] = newValue }
    }
}
