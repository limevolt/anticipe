/// Puts text in a comparable form: lowercase, no accents, punctuation reduced to spaces.
///
/// Written without Foundation so it gives the same result on iOS and on Linux.
public enum TextNormalizer {
    private static let folding: [Character: String] = [
        "à": "a", "â": "a", "ä": "a", "á": "a", "ã": "a", "å": "a",
        "ç": "c",
        "é": "e", "è": "e", "ê": "e", "ë": "e",
        "î": "i", "ï": "i", "í": "i", "ì": "i",
        "ñ": "n",
        "ô": "o", "ö": "o", "ó": "o", "ò": "o", "õ": "o",
        "ù": "u", "û": "u", "ü": "u", "ú": "u",
        "ÿ": "y",
        "œ": "oe", "æ": "ae",
        "’": "'", "‘": "'", "–": "-", "—": "-",
    ]

    /// Lowercase and without accents, punctuation kept.
    public static func fold(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for ch in text.lowercased() {
            if let replacement = folding[ch] {
                out += replacement
            } else {
                out.append(ch)
            }
        }
        return out
    }

    /// Words of the text, without accents or punctuation: "Café-Brunch at Zoë" → [cafe, brunch, at, zoe].
    public static func words(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        for ch in fold(text) {
            if ch.isLetter || ch.isNumber {
                current.append(ch)
            } else if !current.isEmpty {
                words.append(current)
                current = ""
            }
        }
        if !current.isEmpty { words.append(current) }
        return words
    }

    /// True if the word sequence `phrase` appears as is in `text`.
    public static func contains(_ text: String, phrase: String) -> Bool {
        let haystack = words(text)
        let needle = words(phrase)
        guard !needle.isEmpty, needle.count <= haystack.count else { return false }
        for start in 0...(haystack.count - needle.count)
        where Array(haystack[start..<(start + needle.count)]) == needle {
            return true
        }
        return false
    }
}
