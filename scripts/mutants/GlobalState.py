# Planted bugs for GlobalState; run with `just mutate GlobalState`. See scripts/mutate.py.
#
# Each mutant is Mutant(name, file, old, new), where `old` occurs once in Sources/GlobalState/<file>
# (or `nth=` picks one), and mode="stmt" replaces whole statements rather than an expression.
# Every mutant must be caught; one that survives needs a test, or a note here saying why it is
# equivalent to the original.
#
# The subscript is generic over the key's Value, so no other value of that type can stand in for
# `Key.defaultValue`; `defaulttraps` traps instead of reading the default.
#
# Known equivalent mutants (they survive by design): none.

TESTS = ["GlobalStateTests"]

V = "GlobalStateValues.swift"
C = "GlobalStateContainer.swift"

MUTANTS = [
    Mutant("defaulttraps", V, "return Key.defaultValue", "fatalError()", mode="stmt"),
    Mutant("storeddropped", V, "storage[ObjectIdentifier(key)] = newValue", "", mode="stmt"),
    Mutant("storedignored", V, "return value", "return Key.defaultValue", mode="stmt"),
    Mutant("onesharedslot", V, "storage[ObjectIdentifier(key)] = newValue", "storage[ObjectIdentifier(Int.self)] = newValue", mode="stmt"),
    Mutant("containerwritedropped", C, "$0[keyPath: keyPath] = value", "_ = $0", mode="stmt"),
    Mutant("ancestorsignored", V, "[storage] + inherited", "[storage]"),
    Mutant("ancestorsfirst", V, "[storage] + inherited", "inherited + [storage]"),
    Mutant("grandparentsdropped", V, "[ancestor.storage] + ancestor.inherited", "[ancestor.storage]"),
    Mutant("parentskipped", V, "[ancestor.storage] + ancestor.inherited", "ancestor.inherited"),
    Mutant("missingasnil", V, "level[id].flatMap({ $0 as? Key.Value })", "level[id] as? Key.Value"),
    Mutant("removenothing", V, "storage.removeValue(forKey: id)", "", mode="stmt"),
    Mutant("removeall", V, "storage.removeValue(forKey: id)", "storage.removeAll()", mode="stmt"),
    Mutant("containerremovedropped", C, "$0.removeValue(at: keyPath)", "_ = $0", mode="stmt"),
    Mutant("childdropped", C, "return own.inheriting(from: parent.resolvedValues)", "return parent.resolvedValues", mode="stmt"),
]
