# ``GlobalState``

Values declared by key, held in nested containers, and observed when they change.

## Overview

The core module has no UI framework in it and builds on every Swift platform, Linux and WebAssembly
included. Its containers keep their values behind a `Mutex`, so any thread may read, write or
observe them.

## Topics

### Essentials

- <doc:KeysAndContainers>

### Declaring values

- ``GlobalStateKey``
- ``GlobalStateValues``

### Holding and observing values

- ``GlobalStateContainer``
- ``GlobalStateObservation``

### Resolving the container and testing

- ``DependencyInjection/Container/globalStateContainer``
- ``DependencyInjection/TestDefaults/globalState``
