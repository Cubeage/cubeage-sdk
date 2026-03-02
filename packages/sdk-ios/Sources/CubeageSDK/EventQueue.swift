import Foundation

// MARK: - EventQueue

/// Persisted offline event queue backed by UserDefaults.
/// Thread-safe reads/writes via serialized access from @MainActor context.
final class EventQueue {
    private static let userDefaultsKey = "cubeage_event_queue"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Load / Save

    func load() -> [QueuedEvent] {
        guard let data = defaults.data(forKey: Self.userDefaultsKey) else {
            return []
        }
        let decoder = JSONDecoder()
        return (try? decoder.decode([QueuedEvent].self, from: data)) ?? []
    }

    func save(_ events: [QueuedEvent]) {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(events) {
            defaults.set(data, forKey: Self.userDefaultsKey)
        }
    }

    func clear() {
        defaults.removeObject(forKey: Self.userDefaultsKey)
    }

    // MARK: - Convenience

    func append(_ event: QueuedEvent) {
        var current = load()
        current.append(event)
        save(current)
    }

    func appendAll(_ events: [QueuedEvent]) {
        var current = load()
        current.append(contentsOf: events)
        save(current)
    }

    func prependAll(_ events: [QueuedEvent]) {
        var current = load()
        current.insert(contentsOf: events, at: 0)
        save(current)
    }

    func drainAll() -> [QueuedEvent] {
        let all = load()
        clear()
        return all
    }
}
