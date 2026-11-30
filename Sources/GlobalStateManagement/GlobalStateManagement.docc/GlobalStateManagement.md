# ``GlobalStateManagement``

<One sentence on what the package is.>

## Overview

<A paragraph on the package's shape: its value types, its errors, how its modules divide.>

`import GlobalStateManagement` imports every module. Each module also has its own documentation and can be
imported on its own.

```swift
import GlobalStateManagement

struct RetryLimitKey: GlobalStateKey {
    static let defaultValue = 3
}

extension GlobalStateValues {
    var retryLimit: Int { self[RetryLimitKey.self] }
}

let values = GlobalStateValues()
print(values.retryLimit)  // 3: nobody has set it, so it reads as its default
```

## Topics

### Modules

- ``/GlobalState``
- ``/GlobalStateUI``
