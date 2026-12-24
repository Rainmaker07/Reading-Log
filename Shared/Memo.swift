import Foundation

/// Works out a value the first time it is asked for, then remembers it.
/// Drawing can happen off the main thread, so access is locked.
final class Memo<Key: Hashable, Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Key: Value] = [:]
    private let make: (Key) -> Value

    init(_ make: @escaping (Key) -> Value) { self.make = make }

    subscript(key: Key) -> Value {
        if let known = lock.withLock({ values[key] }) { return known }
        let value = make(key)
        lock.withLock { values[key] = value }
        return value
    }
}
