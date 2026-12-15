import Foundation

struct Emoji: Decodable, Hashable {
    let e: String
    let g: Int
    let v: Double
    let n: String
    let s: [String]
    let k: [String]
    let t: [String]?

    /// Ignore presentation selectors for comparison only. Keep tones and joiners intact.
    static func identity(_ value: String) -> String {
        String(value.unicodeScalars.filter { $0 != "\u{FE0E}" && $0 != "\u{FE0F}" })
    }

    var character: String { e }
    var group: Int { g }
    var name: String { n }
    var shortcodes: [String] { s }
    var keywords: [String] { k }
    var skinTones: [String]? { t }
}

struct EmojiCatalog {
    let groups: [String]
    let all: [Emoji]
    let byGroup: [[Emoji]]
    private let byCharacter: [String: Emoji]
    private let byCode: [String: Emoji]

    private struct File: Decodable {
        let groups: [String]
        let emoji: [Emoji]
    }

    /// `maxVersion` hides emoji newer than the running iOS can draw.
    init(data: Data, maxVersion: Double) throws {
        let file = try JSONDecoder().decode(File.self, from: data)
        groups = file.groups
        all = file.emoji.filter { $0.v <= maxVersion }
        var grouped = Array(repeating: [Emoji](), count: file.groups.count)
        var characters: [String: Emoji] = [:]
        var codes: [String: Emoji] = [:]
        for emoji in all {
            if grouped.indices.contains(emoji.g) { grouped[emoji.g].append(emoji) }
            characters[Emoji.identity(emoji.e)] = emoji
            for tone in emoji.t ?? [] { characters[Emoji.identity(tone)] = emoji }
            for code in emoji.s where codes[code] == nil { codes[code] = emoji }
            let nameCode = Self.code(from: emoji.n)
            if codes[nameCode] == nil { codes[nameCode] = emoji }
        }
        byGroup = grouped
        byCharacter = characters
        byCode = codes
    }

    static func code(from name: String) -> String {
        name.lowercased()
            .replacingOccurrences(of: ": ", with: "_")
            .replacingOccurrences(of: " ", with: "_")
    }

    /// The emoji a full `:code:` names, from Slack and GitHub shortcodes or the Unicode name.
    func exact(_ code: String) -> Emoji? {
        byCode[code.lowercased()]
    }

    func emoji(for character: String) -> Emoji? {
        byCharacter[Emoji.identity(character)]
    }

    /// Matches for a `:query`, best first: shortcode prefix, then name word, then keyword.
    func search(_ query: String, limit: Int, score: (String) -> Double = { _ in 0 }) -> [Emoji] {
        let q = query.lowercased()
        guard !q.isEmpty else { return [] }
        var ranked: [(emoji: Emoji, tier: Int, order: Int)] = []
        for (order, emoji) in all.enumerated() {
            guard let tier = Self.tier(of: emoji, for: q) else { continue }
            ranked.append((emoji, tier, order))
        }
        ranked.sort {
            if $0.tier != $1.tier { return $0.tier < $1.tier }
            let a = score($0.emoji.e), b = score($1.emoji.e)
            if a != b { return a > b }
            return $0.order < $1.order
        }
        return ranked.prefix(limit).map { $0.emoji }
    }

    private static func tier(of emoji: Emoji, for q: String) -> Int? {
        if emoji.s.contains(q) || code(from: emoji.n) == q { return 0 }
        if emoji.s.contains(where: { $0.hasPrefix(q) }) { return 1 }
        let words = emoji.n.lowercased().split(whereSeparator: { $0 == " " || $0 == ":" || $0 == "-" })
        if words.contains(where: { $0.hasPrefix(q) }) || code(from: emoji.n).hasPrefix(q) { return 2 }
        if emoji.k.contains(where: { $0.hasPrefix(q) }) { return 3 }
        return nil
    }
}
