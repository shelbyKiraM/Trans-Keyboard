//
//  TouchModel.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Decides which letter key a tap meant, like Gboard: keys keep their size on screen,
//  but each key's target follows where the user actually taps it, and a tap between
//  keys favours the letter that more likely continues a word.
//

import CoreGraphics
import Foundation

/// How likely each next letter is after a word prefix, from the word list plus the
/// user's own words.
final class PrefixModel: Sendable {
    /// Lowercase letters-only words with counts, sorted for prefix search.
    private let words: [(word: String, count: Double)]
    /// First-letter totals, cached: the empty prefix would otherwise scan every word per tap.
    private let firstLetters: [Character: Double]

    init(url: URL) {
        var counts: [String: Double] = [:]
        let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            guard parts.count == 2, let count = Double(parts[1]) else { continue }
            let letters = String(parts[0].lowercased().filter { $0.isASCII && $0.isLetter })
            if !letters.isEmpty { counts[letters, default: 0] += count }
        }
        words = counts.map { ($0.key, $0.value) }.sorted { $0.word < $1.word }
        var first: [Character: Double] = [:]
        for (word, count) in counts { first[word.first!, default: 0] += count }
        firstLetters = first
    }

    /// Probability of each letter coming right after `prefix`. `learned` (word → uses)
    /// adds the user's words, each use counting like a common word.
    func nextLetterProbabilities(after prefix: String, learned: [String: Int]) -> [Character: Double] {
        var totals: [Character: Double] = prefix.isEmpty ? firstLetters : [:]
        let index = prefix.count
        var low = prefix.isEmpty ? words.count : 0, high = words.count
        while low < high {
            let mid = (low + high) / 2
            if words[mid].word < prefix { low = mid + 1 } else { high = mid }
        }
        var i = low
        while i < words.count, words[i].word.hasPrefix(prefix) {
            let word = words[i].word
            if word.count > index {
                totals[word[word.index(word.startIndex, offsetBy: index)], default: 0] += words[i].count
            }
            i += 1
        }
        for (word, uses) in learned where word.count > index && word.hasPrefix(prefix) {
            totals[word[word.index(word.startIndex, offsetBy: index)], default: 0] += Double(uses) * 1_000_000
        }
        let sum = totals.values.reduce(0, +)
        guard sum > 0 else { return [:] }
        return totals.mapValues { $0 / sum }
    }
}
