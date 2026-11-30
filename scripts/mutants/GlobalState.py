# Planted bugs for GlobalState; run with `just mutate GlobalState`. See scripts/mutate.py.
#
# Each mutant is Mutant(name, file, old, new), where `old` occurs once in Sources/GlobalState/<file>
# (or `nth=` picks one), and mode="stmt" replaces whole statements rather than an expression.
# Every mutant must be caught; one that survives needs a test, or a note here saying why it is
# equivalent to the original.
#
# The subscript is generic over the key's Value, so no other value of that type can stand in for
# `Key.defaultValue`; the mutant below traps instead of reading the default.
#
# Known equivalent mutants (they survive by design): none.

TESTS = ["GlobalStateTests"]

V = "GlobalStateValues.swift"

MUTANTS = [
    Mutant("defaulttraps", V, "Key.defaultValue", "fatalError()", mode="stmt"),
]
