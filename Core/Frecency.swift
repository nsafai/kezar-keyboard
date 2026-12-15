import Foundation

/// Ranks emoji by how often and how recently you used them: each use adds 1 to a score
/// that halves every week.
struct Frecency: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var score: Double
        var last: TimeInterval
    }

    static let halfLife: TimeInterval = 7 * 24 * 3600
    static let capacity = 64

    private(set) var entries: [String: Entry] = [:]

    mutating func record(_ key: String, at now: TimeInterval) {
        let previous = entries[key].map { Self.decayed($0, at: now) } ?? 0
        entries[key] = Entry(score: previous + 1, last: now)
        if entries.count > Self.capacity, let weakest = ranked(at: now).last {
            entries[weakest] = nil
        }
    }

    func top(_ count: Int, at now: TimeInterval) -> [String] {
        Array(ranked(at: now).prefix(count))
    }

    func score(_ key: String, at now: TimeInterval) -> Double {
        entries[key].map { Self.decayed($0, at: now) } ?? 0
    }

    private func ranked(at now: TimeInterval) -> [String] {
        entries
            .map { (key: $0.key, score: Self.decayed($0.value, at: now), last: $0.value.last) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.last > $1.last }
            .map { $0.key }
    }

    private static func decayed(_ entry: Entry, at now: TimeInterval) -> Double {
        entry.score * pow(0.5, max(0, now - entry.last) / halfLife)
    }
}

extension Frecency {
    private static let storageKey = "emojiFrecency"

    static func load(from defaults: UserDefaults) -> Frecency {
        guard let data = defaults.data(forKey: storageKey),
              let value = try? JSONDecoder().decode(Frecency.self, from: data) else { return Frecency() }
        return value
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
