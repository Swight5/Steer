import Foundation
import AppKit

public struct AirKeyDef: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let output: String
    public let row: Int
    public let centerX: Double // Normalized 0...1 across keyboard width
    public let centerY: Double // Normalized 0...1 across keyboard height (0 = top row, 1 = bottom row)
    public let width: Double   // Normalized width
    public let isSpecial: Bool

    public init(id: String, label: String, output: String, row: Int, centerX: Double, centerY: Double, width: Double, isSpecial: Bool = false) {
        self.id = id
        self.label = label
        self.output = output
        self.row = row
        self.centerX = centerX
        self.centerY = centerY
        self.width = width
        self.isSpecial = isSpecial
    }
}

/// iPhone-style Bayesian Key Target Predictor + Apple NSSpellChecker Word Completion Engine.
/// Predicts likely next letters from the current prefix so nearby fingertip taps snap accurately
/// to the intended letter, and surfaces live top-3 word suggestions + auto-correct.
public final class AirTypePredictor {
    public static let keyboardKeys: [AirKeyDef] = {
        var keys: [AirKeyDef] = []
        let row0 = ["q","w","e","r","t","y","u","i","o","p"]
        let row1 = ["a","s","d","f","g","h","j","k","l"]
        let row2 = ["z","x","c","v","b","n","m"]

        // Row 0 (y = 0.14)
        for (i, ch) in row0.enumerated() {
            let cx = (Double(i) + 0.5) / 10.0
            keys.append(AirKeyDef(id: ch, label: ch.uppercased(), output: ch, row: 0, centerX: cx, centerY: 0.14, width: 0.094))
        }
        // Row 1 (y = 0.38, slight authentic QWERTY stagger)
        for (i, ch) in row1.enumerated() {
            let cx = 0.05 + (Double(i) + 0.5) * 0.10
            keys.append(AirKeyDef(id: ch, label: ch.uppercased(), output: ch, row: 1, centerX: cx, centerY: 0.38, width: 0.094))
        }
        // Row 2 (y = 0.62) + Backspace on right
        for (i, ch) in row2.enumerated() {
            let cx = 0.11 + (Double(i) + 0.5) * 0.10
            keys.append(AirKeyDef(id: ch, label: ch.uppercased(), output: ch, row: 2, centerX: cx, centerY: 0.62, width: 0.094))
        }
        keys.append(AirKeyDef(id: "backspace", label: "⌫", output: "\u{8}", row: 2, centerX: 0.905, centerY: 0.62, width: 0.16, isSpecial: true))

        // Row 3 (y = 0.86): Clear / Space / Period / Enter
        keys.append(AirKeyDef(id: "clear", label: "CLR", output: "", row: 3, centerX: 0.09, centerY: 0.86, width: 0.14, isSpecial: true))
        keys.append(AirKeyDef(id: "space", label: "SPACE", output: " ", row: 3, centerX: 0.45, centerY: 0.86, width: 0.52, isSpecial: true))
        keys.append(AirKeyDef(id: "period", label: ".", output: ".", row: 3, centerX: 0.77, centerY: 0.86, width: 0.09, isSpecial: true))
        keys.append(AirKeyDef(id: "enter", label: "↵", output: "\n", row: 3, centerX: 0.91, centerY: 0.86, width: 0.15, isSpecial: true))
        return keys
    }()

    // High-frequency English vocabulary used for instant zero-latency next-letter probability weighting
    private static let commonWords: [String] = [
        "the","be","to","of","and","a","in","that","have","i","it","for","not","on","with","he","as","you","do","at",
        "this","but","his","by","from","they","we","say","her","she","or","an","will","my","one","all","would","there",
        "their","what","so","up","out","if","about","who","get","which","go","me","when","make","can","like","time","no",
        "just","him","know","take","people","into","year","your","good","some","could","them","see","other","than","then",
        "now","look","only","come","its","over","think","also","back","after","use","two","how","our","work","first","well",
        "way","even","new","want","because","any","these","give","day","most","us","hello","hey","hi","thanks","thank","please",
        "yes","yeah","okay","ok","great","nice","awesome","cool","sure","right","left","scroll","click","steer","airpods","max",
        "mouse","camera","type","typing","typing","text","send","message","search","open","close","window","game","play","pause",
        "music","video","email","code","swift","apple","mac","screen","cursor","head","hand","air","fast","slow","steady","smooth",
        "accurate","precise","word","next","today","tomorrow","tonight","morning","night","meeting","call","help","need","check",
        "working","works","done","ready","start","stop","test","testing","update","updated","build","built","love","really","very",
        "much","more","here","where","why","should","still","going","doing","trying","using","making","looking","moving","feeling"
    ]

    public private(set) var currentWord: String = ""
    public private(set) var predictions: [String] = ["the", "I", "hello"]
    public private(set) var nextLetterWeights: [String: Double] = [:]

    public init() {
        recomputeLanguageModel()
    }

    public func resetWord() {
        currentWord = ""
        recomputeLanguageModel()
    }

    public func appendCharacter(_ ch: String) {
        if ch == " " || ch == "\n" || ch == "." {
            currentWord = ""
        } else if ch == "\u{8}" {
            if !currentWord.isEmpty { currentWord.removeLast() }
        } else {
            currentWord.append(ch.lowercased())
        }
        recomputeLanguageModel()
    }

    /// Computes live Apple-style word suggestions + next-letter probability boosts!
    public func recomputeLanguageModel() {
        let prefix = currentWord.lowercased()
        var candidates: [String] = []

        if prefix.isEmpty {
            candidates = ["the", "I", "hello"]
            // Common English starting letters get slight magnetic boost
            nextLetterWeights = [
                "t": 0.95, "a": 0.85, "s": 0.80, "i": 0.80, "h": 0.78, "w": 0.75,
                "o": 0.70, "c": 0.65, "m": 0.65, "b": 0.60, "p": 0.60, "n": 0.55
            ]
            predictions = candidates
            return
        }

        // 1. Fast high-frequency prefix matches first
        let freqMatches = Self.commonWords.filter { $0.hasPrefix(prefix) }
        candidates.append(contentsOf: freqMatches.prefix(8))

        // 2. macOS built-in Apple NSSpellChecker completions & fuzzy similarity guesses
        let nsPrefix = prefix as NSString
        let range = NSRange(location: 0, length: nsPrefix.length)
        if let completions = NSSpellChecker.shared.completions(
            forPartialWordRange: range,
            in: prefix,
            language: "en",
            inSpellDocumentWithTag: 0
        ) {
            for w in completions.prefix(12) {
                let lw = w.lowercased()
                if !candidates.contains(lw) && lw.allSatisfy({ $0.isLetter }) {
                    candidates.append(lw)
                }
            }
        }

        // Fuzzy typo-similarity correction if few exact prefix matches exist
        if candidates.count < 3 {
            if let guesses = NSSpellChecker.shared.guesses(
                forWordRange: range,
                in: prefix,
                language: "en",
                inSpellDocumentWithTag: 0
            ) {
                for g in guesses.prefix(5) {
                    let lg = g.lowercased()
                    if !candidates.contains(lg) {
                        candidates.append(lg)
                    }
                }
            }
            // Fallback Levenshtein similarity across commonWords
            let fuzzy = Self.commonWords
                .filter { abs($0.count - prefix.count) <= 1 }
                .map { ($0, Self.editDistance(prefix, $0)) }
                .filter { $0.1 <= 1 }
                .sorted { $0.1 < $1.1 }
                .map(\.0)
            for f in fuzzy where !candidates.contains(f) {
                candidates.append(f)
            }
        }

        predictions = Array(candidates.prefix(3))
        if predictions.isEmpty {
            predictions = [prefix]
        }

        // 3. Build Next-Letter Probability Map from matching words (Apple iPhone dynamic hit-target core!)
        var weights: [String: Double] = [:]
        let total = max(Double(candidates.count), 1.0)
        for (rank, word) in candidates.prefix(14).enumerated() {
            guard word.count > prefix.count else { continue }
            let nextIdx = word.index(word.startIndex, offsetBy: prefix.count)
            let nextChar = String(word[nextIdx]).lowercased()
            let rankWeight = (1.0 - Double(rank) / (total + 4.0))
            weights[nextChar, default: 0.0] += rankWeight
        }

        // Normalize weights to 0...1
        if let maxW = weights.values.max(), maxW > 0 {
            for (k, v) in weights {
                weights[k] = min(v / maxW, 1.0)
            }
        }
        nextLetterWeights = weights
    }

    /// Apple iPhone-style Bayesian Key Target Resolver:
    /// Combines physical fingertip proximity on the compact keyboard with word-similarity next-letter probability!
    /// If your finger lands near the edge between two letters (e.g., 'r' vs 'e' after "th"),
    /// it smoothly snaps to the linguistically expected letter ('e' for "the")!
    public func resolveKey(atX nx: Double, y ny: Double) -> AirKeyDef? {
        let clampedX = min(max(nx, 0.0), 1.0)
        let clampedY = min(max(ny, 0.0), 1.0)

        var bestKey: AirKeyDef?
        var bestScore = -Double.infinity

        for key in Self.keyboardKeys {
            let halfW = key.width * 0.5
            let dx = max(0.0, abs(clampedX - key.centerX) - halfW * 0.45)
            let dy = (clampedY - key.centerY) * 1.15 // Slightly tighter row separation
            let distSq = dx * dx + dy * dy

            // Must be reasonably near the key
            guard distSq < 0.045 else { continue }

            // Base spatial proximity score
            let spatialScore = 1.0 / (distSq + 0.0018)

            // iPhone-style dynamic hit-target magnet boost for likely next letters
            let langBoost: Double
            if !key.isSpecial, let prob = nextLetterWeights[key.id] {
                langBoost = 1.0 + 0.72 * prob
            } else if key.id == "space" && !currentWord.isEmpty && predictions.first == currentWord {
                langBoost = 1.20
            } else {
                langBoost = 1.0
            }

            let score = spatialScore * langBoost
            if score > bestScore {
                bestScore = score
                bestKey = key
            }
        }
        return bestKey
    }

    /// Returns (backspacesToDelete, textToType) to apply a word prediction or auto-correct cleanly.
    public func completionDelta(for chosenWord: String) -> (backspaces: Int, insertText: String) {
        let cur = currentWord
        if chosenWord.lowercased().hasPrefix(cur.lowercased()) {
            let suffix = String(chosenWord.dropFirst(cur.count))
            return (0, suffix + " ")
        } else {
            return (cur.count, chosenWord + " ")
        }
    }

    private static func editDistance(_ a: String, _ b: String) -> Int {
        let aChars = Array(a), bChars = Array(b)
        if aChars.isEmpty { return bChars.count }
        if bChars.isEmpty { return aChars.count }
        var prev = Array(0...bChars.count)
        for i in 1...aChars.count {
            var cur = [i] + Array(repeating: 0, count: bChars.count)
            for j in 1...bChars.count {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost)
            }
            prev = cur
        }
        return prev[bChars.count]
    }
}
