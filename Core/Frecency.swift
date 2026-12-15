import Foundation

/// Ranks emoji by how often and how recently you used them: each use adds 1 to a score
/// that halves every week.
struct Frecency: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var score: Double
        var last: TimeInterval
        var display: String?
    }

    static let halfLife: TimeInterval = 7 * 24 * 3600
    static let capacity = 64

    private(set) var entries: [String: Entry] = [:]

    mutating func record(_ emoji: String, at now: TimeInterval) {
        let key = Emoji.identity(emoji)
        let previous = entries[key].map { Self.decayed($0, at: now) } ?? 0
        entries[key] = Entry(score: previous + 1, last: now, display: emoji)
        if entries.count > Self.capacity, let weakest = ranked(at: now).last {
            entries[weakest] = nil
        }
    }

    func top(_ count: Int, at now: TimeInterval, fillingWith starters: [String] = []) -> [String] {
        let keys = ranked(at: now).prefix(count)
        var result = keys.map { entries[$0]?.display ?? $0 }
        var seen = Set(keys)
        for starter in starters {
            guard result.count < count else { break }
            if seen.insert(Emoji.identity(starter)).inserted { result.append(starter) }
        }
        return result
    }

    func score(_ key: String, at now: TimeInterval) -> Double {
        entries[Emoji.identity(key)].map { Self.decayed($0, at: now) } ?? 0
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
        // Earlier versions keyed scores by the displayed string. Combine aliases
        // at their latest timestamp so older uses retain the correct decay.
        var merged = Frecency()
        for (raw, entry) in value.entries {
            let key = Emoji.identity(raw)
            var latest = entry
            latest.display = entry.display ?? raw
            if var other = merged.entries[key] {
                if other.last > latest.last { swap(&latest, &other) }
                latest.score += decayed(other, at: latest.last)
            }
            merged.entries[key] = latest
        }
        return merged
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
