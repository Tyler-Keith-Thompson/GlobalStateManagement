#if os(WASI)
    import Testing

    // On WASI a pending sleep holds the one thread until it fires, so a time limit's timer can
    // stall a test body until the limit has passed, and the body then runs on in a cancelled task.
    // A test that reads a subject (values(at:)) gets nil from a cancelled read, so it fails there
    // alone. Here `.timeLimit(.minutes(n))` enables the test instead; `just wasi-test` bounds each
    // run itself. Its `minutes(_:)` takes an `Int` rather than `some BinaryInteger`, which makes
    // the compiler prefer it to Swift Testing's. The same overload as Afluent's own test target.
    struct TimeLimitOnWASI {
        static func minutes(_ minutes: Int) -> Self { Self() }
    }

    extension Trait where Self == ConditionTrait {
        static func timeLimit(_ timeLimit: TimeLimitOnWASI) -> Self {
            .enabled(if: true)
        }
    }
#endif
