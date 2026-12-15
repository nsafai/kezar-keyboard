import Foundation

/// The only changes the keyboard makes on its own: an apostrophe or a capital letter.
/// Letters are never changed. Contractions that are also real words (well, were, its, ill,
/// hell, shell, wed, shed, lets, cant, wont, id) are left out on purpose.
enum AutoFix {
    static let contractions: [String: String] = [
        "dont": "don't", "doesnt": "doesn't", "didnt": "didn't",
        "isnt": "isn't", "arent": "aren't", "wasnt": "wasn't", "werent": "weren't",
        "hasnt": "hasn't", "havent": "haven't", "hadnt": "hadn't",
        "couldnt": "couldn't", "wouldnt": "wouldn't", "shouldnt": "shouldn't",
        "mustnt": "mustn't", "mightnt": "mightn't", "neednt": "needn't", "aint": "ain't",
        "couldve": "could've", "wouldve": "would've", "shouldve": "should've",
        "mightve": "might've", "mustve": "must've",
        "im": "I'm", "ive": "I've",
        "youre": "you're", "youve": "you've", "youll": "you'll", "youd": "you'd",
        "theyre": "they're", "theyve": "they've", "theyll": "they'll", "theyd": "they'd",
        "weve": "we've", "hes": "he's", "shes": "she's", "itll": "it'll",
        "thats": "that's", "thatll": "that'll", "whats": "what's", "wheres": "where's",
        "whos": "who's", "wholl": "who'll", "hows": "how's", "theres": "there's",
        "heres": "here's", "yall": "y'all",
    ]

    static let firstPersonI: Set<String> = ["i", "i'm", "i've", "i'll", "i'd"]

    static func fix(_ word: String) -> String? {
        let normalized = word.replacingOccurrences(of: "\u{2019}", with: "'")
        let lower = normalized.lowercased()
        let fixed: String
        if firstPersonI.contains(lower) {
            fixed = "I" + normalized.dropFirst()
        } else if let target = contractions[lower] {
            fixed = TextContext.matchCase(of: word, to: target)
        } else {
            return nil
        }
        return fixed == word ? nil : fixed
    }
}
