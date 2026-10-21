//
//  NextWordPredictor.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Suggests the next word from word pairs: pairs the user typed (learned, ranked first)
//  and a bundled list of common English pairs.
//
//  bigrams.txt: "first<TAB>next<TAB>count", top 5 per first word, from
//  Peter Norvig's count_2w.txt (norvig.com/ngrams).
//

import Foundation

final class NextWordPredictor: Sendable {
    /// Shown at the start of a sentence, where the pair list has nothing useful.
    private static let sentenceStarters = ["I", "The", "Thanks"]
    /// Used after words the pair lists know nothing about, so the bar never goes blank.
    private static let commonNext = ["and", "the", "I"]

    /// Following words for each lowercase word, most common first.
    private let base: [String: [String]]

    init(url: URL) {
        var base: [String: [String]] = [:]
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            guard parts.count == 3 else { continue }
            base[String(parts[0]), default: []].append(String(parts[1]))
        }
        self.base = base
    }

    /// Up to 3 words to follow `word`. `nil` means the start of a sentence.
    func predict(after word: String?, learned: [String: Int]) -> [String] {
        guard let word = word?.lowercased() else { return Self.sentenceStarters }
        let prefix = word + " "
        let mine = learned
            .filter { $0.key.hasPrefix(prefix) }
            .sorted { $0.value > $1.value }
            .map { String($0.key.dropFirst(prefix.count)) }
        var result: [String] = []
        for candidate in mine + (base[word] ?? []) + Self.commonNext where !result.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame }) {
            result.append(candidate == "i" ? "I" : candidate)
            if result.count == 3 { break }
        }
        return result
    }

    /// Adds one use of `first next` to the learned pairs, keeping the store small.
    static func learn(_ first: String, _ next: String, into learned: inout [String: Int]) {
        learned["\(first.lowercased()) \(next.lowercased())", default: 0] += 1
        if learned.count > 3000 {
            let keep = learned.sorted { $0.value > $1.value }.prefix(2000)
            learned = Dictionary(uniqueKeysWithValues: keep.map { ($0.key, $0.value) })
        }
    }
}
