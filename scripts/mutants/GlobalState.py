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
# Known survivors: none planted. `receiveComplete: { _ = observation }` (keep the observation but
# never cancel it) would survive: it differs only when a task is cancelled while suspended in
# `next()` and keeps its iterator afterwards, and no test can order a cancellation into that
# suspension deterministically; once the iterator is released the observation is cancelled anyway.

TESTS = ["GlobalStateTests", "GlobalStateLoggingTests"]

V = "GlobalStateValues.swift"
C = "GlobalStateContainer.swift"
O = "GlobalStateObservation.swift"
D = "Container+GlobalStateContainer.swift"
T = "TestDefaults+GlobalState.swift"
R = "GlobalStateContainer+SharedRoot.swift"
S = "GlobalStateContainer+Values.swift"

MUTANTS = [
    Mutant("defaulttraps", V, "return Key.defaultValue", "fatalError()", mode="stmt"),
    Mutant("storeddropped", V, "storage[id] = newValue", "", mode="stmt"),
    Mutant("storedignored", V, "return value", "return Key.defaultValue", mode="stmt"),
    Mutant("onesharedslot", V, "storage[id] = newValue", "storage[ObjectIdentifier(Int.self)] = newValue", mode="stmt"),
    Mutant("containerwritedropped", C, "state.values[keyPath: keyPath] = value", "", mode="stmt"),
    Mutant("ancestorsignored", V, "[storage] + inherited", "[storage]"),
    Mutant("ancestorsfirst", V, "[storage] + inherited", "inherited + [storage]"),
    Mutant("grandparentsdropped", V, "ancestors.map(\\.storage)", "ancestors.prefix(1).map(\\.storage)"),
    Mutant("parentskipped", V, "ancestors.map(\\.storage)", "ancestors.dropFirst().map(\\.storage)"),
    Mutant("missingasnil", V, "level[id].flatMap({ $0 as? Key.Value })", "level[id] as? Key.Value"),
    Mutant("removenothing", V, "storage.removeValue(forKey: id)", "", mode="stmt"),
    Mutant("removeall", V, "storage.removeValue(forKey: id)", "storage.removeAll()", mode="stmt"),
    Mutant("containerremovedropped", C, "state.values.removeValues(for: removed)", "", mode="stmt"),
    Mutant("writetellsnoone", C, "return state.observers(of: keys)", "return []", mode="stmt"),
    Mutant("removaltellsnoone", C, "return (removed, state.observers(of: removed))", "return (removed, [])", mode="stmt"),
    Mutant("unsetremovaltells", C, "keys.filter(state.values.hasOwnValue(for:))", "keys"),
    Mutant("overridehidesnothing", C, "if container.hasOwnValue(for: key) { return false }", "", mode="stmt"),
    Mutant("sourcenotfound", C, "if container === source { return true }", "", mode="stmt"),
    Mutant("notdelivered", C, "observer.deliver(origin)", "", mode="stmt"),
    Mutant("registeredhereonly", C, "ancestry", "[self]", nth=0),
    Mutant("cancelkeepsobserver", C, "container.state.withLock { $0.remove(id, for: keys) }", "", mode="stmt"),
    Mutant("releasekeepsobserver", O, "        cancel()\n", "", mode="stmt"),
    Mutant("cancelstopsnothing", O, "stop?()", "", mode="stmt"),
    Mutant("deliveredtwice", C, "seen.insert(ObjectIdentifier($0.id)).inserted", "true"),
    Mutant("readkeysunrecorded", V, "readKeys?.record(id, named: String(describing: key))", "", mode="stmt"),
    Mutant("writtenkeysunrecorded", V, "writtenKeys?.record(id, named: String(describing: key))", "", mode="stmt"),
    Mutant("writenotlogged", C, r'Self.logger.debug("Set \(Self.describe(keys, writtenBy: keyPath)) in container \(logIdentity)")', "", mode="stmt"),
    Mutant("removalnotlogged", C, r'Self.logger.debug("Removed \(Self.describe(removed, writtenBy: keyPath)) in container \(logIdentity)")', "", mode="stmt"),
    Mutant("emptyremovallogs", C, "!removed.isEmpty", "true"),
    Mutant("containersunnamed", C, '"0x" + String(UInt(bitPattern: ObjectIdentifier(self).hashValue), radix: 16)', '"0x0"'),
    Mutant("childdropped", C, "return own.inheriting(from: ancestors)", "return GlobalStateValues().inheriting(from: ancestors)", mode="stmt"),
    Mutant("productionrootunique", D, ".cached", "Scope.unique", nth=0),
    Mutant("productionrootshared", D, ".cached", "Scope.shared", nth=0),
    Mutant("notestdefault", T, "TestDefault {\n            Container.globalStateContainer.testValue { GlobalStateContainer() }\n        }", "TestDefaults {}", mode="stmt"),
    Mutant("staticreadfresh", R, "Container.globalStateContainer()[keyPath]", "GlobalStateContainer()[keyPath]"),
    Mutant("staticwritedropped", R, "Container.globalStateContainer().set(keyPath, to: value)", "", mode="stmt"),
    Mutant("streamstartsatdefault", S, "relay.start { self[keyPath] }", "relay.start { GlobalStateContainer()[keyPath] }"),
    Mutant("streamchangesunsent", S, "subject.send(read())", "", mode="stmt"),
    Mutant("streamchangesunread", S, "relay.send { self[keyPath] }", "", mode="stmt"),
    Mutant("streamobservationdropped", S, "subject.handleEvents(receiveComplete: { observation.cancel() })", "subject.handleEvents(receiveComplete: nil)"),
]
