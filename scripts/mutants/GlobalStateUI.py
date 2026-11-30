# Planted bugs for GlobalStateUI; run with `just mutate GlobalStateUI`. See scripts/mutate.py.
#
# Each mutant is Mutant(name, file, old, new), where `old` occurs once in Sources/GlobalStateUI/<file>
# (or `nth=` picks one), and mode="stmt" replaces whole statements rather than an expression.
# Every mutant must be caught; one that survives needs a test, or a note here saying why it is
# equivalent to the original.
#
# globalStateContainer(_:) returns `some View`, so no mutant of its body type-checks beside the
# original in one schemata build; a container never reaching the view is planted in the wrapper
# instead (`containerignored`).
#
# Known equivalent mutants (they survive by design): none.

TESTS = ["GlobalStateUITests"]

W = "GlobalStateValue.swift"
S = "ValueSubscription.swift"

MUTANTS = [
    Mutant("revisionunread", W, "_ = subscription.revision", "", mode="stmt"),
    Mutant("nevertracked", W, "subscription.track(keyPath, in: container)", "", mode="stmt"),
    Mutant("mainthreadwritenotbumped", S, "MainActor.assumeIsolated { self?.revision += 1 }", "", mode="stmt"),
    Mutant("neverresubscribed", S, "guard container !== self.container || keyPath != self.keyPath else { return }", "guard self.observation == nil else { return }", mode="stmt"),
    Mutant("containerignored", W, "return container[keyPath]", "return GlobalStateValues()[keyPath: keyPath]", mode="stmt"),
    # The mutant before this one writes a second copy of this line; the original comes after it.
    Mutant("nodefaultwithoutcontainer", W, "return GlobalStateValues()[keyPath: keyPath]", "fatalError()", mode="stmt", nth=1),
]
