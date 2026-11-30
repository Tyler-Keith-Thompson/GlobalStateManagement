// Property tests against a naive reference: a dictionary from key to the last value written,
// falling back to the key's default. Each test is self-contained; the keys and operations below
// are this file's fixture data.

import Generators
import GlobalState
import GlobalStateManagementTestSupport
import PropertyBased
import Sampling
import Testing

@Suite("GlobalStateContainer: properties")
struct GlobalStateContainerPropertyTests {
    @Test("After every write or read, each key reads as the reference's last write or its default", .tags(.randomized))
    func matchesReference() async {
        let counter = Gen.int(in: 0 ... 2).map { Counter.allCases[$0] }
        let value = Gen.int(in: -2 ... 40)
        let operation = zip(zip(counter, value), Gen.bool()).map { written, isWrite in
            isWrite ? CounterOperation.write(written.0, written.1) : CounterOperation.read(written.0)
        }
        await propertyCheck(count: 300, input: operation.array(of: 0 ... 60)) { operations in
            let sut = GlobalStateContainer()
            var reference: [Counter: Int] = [:]

            for operation in operations {
                switch operation {
                case let .write(counter, value):
                    sut.set(counter.keyPath, to: value)
                    reference[counter] = value
                case let .read(counter):
                    _ = sut[counter.keyPath]
                }

                for counter in Counter.allCases {
                    let expected = reference[counter] ?? counter.defaultValue
                    let actual = sut[counter.keyPath]
                    #expect(actual == expected, "\(counter) after \(operation)")
                }
            }
        }
    }

    @Test("A seeded sequence of writes and reads matches the reference after every step", .tags(.randomized))
    func seededMatchesReference() {
        let seeds: Range<UInt64> = 0 ..< 50
        let operationCount = 100
        let values: ClosedRange<Int> = -1_000_000 ... 1_000_000
        let writeProbability = 0.6

        for seed in seeds {
            var generator = Xoshiro256StarStar(seed: seed)
            let sut = GlobalStateContainer()
            var reference: [Counter: Int] = [:]

            for step in 0 ..< operationCount {
                let counter = Counter.allCases[generator.integer(in: 0 ..< Counter.allCases.count)]
                if generator.bernoulli(writeProbability) {
                    let value = generator.integer(in: values)
                    sut.set(counter.keyPath, to: value)
                    reference[counter] = value
                } else {
                    _ = sut[counter.keyPath]
                }

                for counter in Counter.allCases {
                    let expected = reference[counter] ?? counter.defaultValue
                    let actual = sut[counter.keyPath]
                    #expect(actual == expected, "seed \(seed), step \(step), \(counter)")
                }
            }
        }
    }
}

/// One of the three Int keys the properties run over, with its key path and default.
private enum Counter: CaseIterable, Hashable, Sendable {
    case first
    case second
    case third

    var keyPath: WritableKeyPath<GlobalStateValues, Int> {
        switch self {
        case .first: \.firstCounter
        case .second: \.secondCounter
        case .third: \.thirdCounter
        }
    }

    var defaultValue: Int {
        switch self {
        case .first: FirstCounterKey.defaultValue
        case .second: SecondCounterKey.defaultValue
        case .third: ThirdCounterKey.defaultValue
        }
    }
}

/// A step of a run: write a value to a key, or read a key.
private enum CounterOperation: Sendable {
    case write(Counter, Int)
    case read(Counter)
}

private struct FirstCounterKey: GlobalStateKey {
    static let defaultValue = 0
}

private struct SecondCounterKey: GlobalStateKey {
    static let defaultValue = 7
}

private struct ThirdCounterKey: GlobalStateKey {
    static let defaultValue = 30
}

extension GlobalStateValues {
    fileprivate var firstCounter: Int {
        get { self[FirstCounterKey.self] }
        set { self[FirstCounterKey.self] = newValue }
    }

    fileprivate var secondCounter: Int {
        get { self[SecondCounterKey.self] }
        set { self[SecondCounterKey.self] = newValue }
    }

    fileprivate var thirdCounter: Int {
        get { self[ThirdCounterKey.self] }
        set { self[ThirdCounterKey.self] = newValue }
    }
}
