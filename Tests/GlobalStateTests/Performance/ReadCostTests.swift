import GlobalState
import Testing

// Speed-reliant: it times reads with ContinuousClock and bounds how their cost grows with depth,
// so it runs in release (`just test-release`).
@Suite("GlobalStateContainer: read cost in deep hierarchies", .timeLimit(.minutes(1)))
struct ReadCostTests {
    // Each container between the root and the leaf stores 100 keys, and the key read is stored in
    // the root alone, so a read from the leaf passes every ancestor. A read linear in depth costs
    // about 10 times as much at depth 200 as at depth 20 (measured: 8). Rebuilding each ancestor's
    // chain at every level, as reads once did, measured 30; the bound sits between the two.
    @Test("A read from the deepest child costs time linear in the depth, at 100 stored keys per container")
    func readCostIsLinearInDepth() {
        let storedKeys = 100
        let reads = 2_000
        let depths = [1, 5, 20, 200]
        let maximumGrowth = 20.0

        func leaf(atDepth depth: Int) -> GlobalStateContainer {
            let root = GlobalStateContainer()
            root.set(\.measuredLimit, to: 7)
            var container = root
            for _ in 0..<depth {
                container = GlobalStateContainer(parent: container)
                store(StoredKeyTag<Base>(), count: storedKeys, in: container)
            }
            return container
        }

        func store<Tag>(_ tag: StoredKeyTag<Tag>, count: Int, in container: GlobalStateContainer) {
            guard count > 0 else { return }
            container.set(\.[stored: tag], to: count)
            store(StoredKeyTag<Wrapped<Tag>>(), count: count - 1, in: container)
        }

        func secondsPerRead(atDepth depth: Int) -> Double {
            let sut = leaf(atDepth: depth)
            let clock = ContinuousClock()
            var fastest = Duration.seconds(1_000)
            for _ in 0..<5 {
                var total = 0
                let elapsed = clock.measure {
                    for _ in 0..<reads {
                        total &+= sut[\.measuredLimit]
                    }
                }
                #expect(total == 7 &* reads)
                fastest = min(fastest, elapsed)
            }
            let (seconds, attoseconds) = fastest.components
            return (Double(seconds) + Double(attoseconds) / 1e18) / Double(reads)
        }

        let actual = depths.map { secondsPerRead(atDepth: $0) }

        let growth = actual[3] / actual[2]
        #expect(growth < maximumGrowth, "Seconds per read at depths \(depths): \(actual)")
    }
}

/// Names one of the generated keys: `StoredKey<Tag>` for each distinct `Tag`.
private struct StoredKeyTag<Tag>: Hashable, Sendable {}

/// The first tag; each further key wraps the one before.
private enum Base {}

/// A tag one deeper than `Inner`, so every count of wrappings is a distinct key type.
private enum Wrapped<Inner> {}

private struct StoredKey<Tag>: GlobalStateKey {
    static var defaultValue: Int { 0 }
}

private struct MeasuredLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    fileprivate subscript<Tag>(stored _: StoredKeyTag<Tag>) -> Int {
        get { self[StoredKey<Tag>.self] }
        set { self[StoredKey<Tag>.self] = newValue }
    }

    fileprivate var measuredLimit: Int {
        get { self[MeasuredLimitKey.self] }
        set { self[MeasuredLimitKey.self] = newValue }
    }
}
