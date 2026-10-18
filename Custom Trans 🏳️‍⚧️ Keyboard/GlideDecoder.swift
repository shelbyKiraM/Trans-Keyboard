//
//  GlideDecoder.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Turns a glide (swipe) path over the letter keys into ranked words.
//  Each candidate word is drawn as a polyline through its key centers and
//  compared point by point with the user's path (shape matching, as in
//  SHARK²). Word frequency breaks ties between similar shapes.
//
//  words.txt: "word<TAB>count" per line, from hermitdave/FrequencyWords
//  (OpenSubtitles 2018, CC-BY-SA 4.0).
//

import CoreGraphics
import Foundation

final class GlideDecoder: Sendable {
    private struct Entry: Sendable {
        let word: String
        /// Key centers of the word's letters. Resampled only when the word is a candidate,
        /// so loading stays fast.
        let keys: [CGPoint]
        let logFrequency: Double
    }

    private static let samples = 48
    /// Path error, in key pitches, at which a shape costs as much as 1 unit of log frequency.
    private static let sigma: CGFloat = 0.3
    private static let frequencyWeight = 0.6
    /// How much the user's own uses (and corrected misses) count against list frequency.
    private static let personalWeight = 2.0
    private static let missWeight = 1.5

    private let centers: [Character: CGPoint]
    private let pitch: CGFloat
    /// Words grouped by first and last letter.
    private let index: [String: [Entry]]

    /// `extraWords` (custom words, text replacement phrases) rank like common words.
    init(centers: [Character: CGPoint], pitch: CGFloat, wordsURL: URL, extraWords: [String]) {
        self.centers = centers
        self.pitch = pitch
        var index: [String: [Entry]] = [:]
        let text = (try? String(contentsOf: wordsURL, encoding: .utf8)) ?? ""
        let extraLines = extraWords.map { "\($0)\t1000000" }
        for line in text.split(separator: "\n").map(String.init) + extraLines where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            guard parts.count == 2, let count = Double(parts[1]) else { continue }
            let word = String(parts[0])
            var letters: [Character] = []
            for character in word.lowercased() where centers[character] != nil && character != letters.last {
                letters.append(character)
            }
            guard letters.count >= 2, let first = letters.first, let last = letters.last else { continue }
            index[String([first, last]), default: []].append(
                Entry(word: word, keys: letters.compactMap { centers[$0] }, logFrequency: log(count))
            )
        }
        self.index = index
    }

    /// Returns up to `limit` words, best first.
    /// `personal` (lowercase word → uses) ranks the user's own words up; `missed` (glide
    /// results the user corrected) ranks those down.
    func decode(_ path: [CGPoint], personal: [String: Int] = [:], missed: [String: Int] = [:], limit: Int = 4) -> [String] {
        guard path.count >= 2, let start = path.first, let end = path.last else { return [] }
        let user = Self.resample(path, count: Self.samples)
        let firstKeys = nearbyKeys(to: start)
        let lastKeys = nearbyKeys(to: end)

        var scored: [(word: String, cost: Double)] = []
        for first in firstKeys {
            for last in lastKeys {
                for entry in index[String([first, last])] ?? [] {
                    let template = Self.resample(entry.keys, count: Self.samples)
                    var total: CGFloat = 0
                    for i in 0..<Self.samples {
                        total += hypot(user[i].x - template[i].x, user[i].y - template[i].y)
                    }
                    let error = total / CGFloat(Self.samples) / pitch
                    guard error < 1.2 else { continue }
                    let shapeCost = Double(error * error / (2 * Self.sigma * Self.sigma))
                    let key = entry.word.lowercased()
                    let uses = Double(personal[key] ?? 0), misses = Double(missed[key] ?? 0)
                    let personalCost = Self.personalWeight * log1p(uses) - Self.missWeight * log1p(misses)
                    scored.append((entry.word, shapeCost - Self.frequencyWeight * entry.logFrequency - personalCost))
                }
            }
        }
        scored.sort { $0.cost < $1.cost }
        var words: [String] = []
        // Case variants ("cat", "Cat" from contacts) count as one word, ranked by the best
        // of them but written lowercase when the dictionary has it: names keep their capital
        // only when there is no ordinary word. Capitals at a sentence start come from shift.
        var lowercaseWords: Set<String> = []
        for candidate in scored where candidate.word == candidate.word.lowercased() {
            lowercaseWords.insert(candidate.word)
        }
        for candidate in scored where !words.contains(where: { $0.caseInsensitiveCompare(candidate.word) == .orderedSame }) {
            let lower = candidate.word.lowercased()
            words.append(lowercaseWords.contains(lower) ? lower : candidate.word)
            if words.count == limit { break }
        }
        return words
    }

    /// The 3 keys closest to `point`, if within about 1 key pitch.
    private func nearbyKeys(to point: CGPoint) -> [Character] {
        centers
            .map { ($0.key, hypot($0.value.x - point.x, $0.value.y - point.y)) }
            .filter { $0.1 < pitch * 1.1 }
            .sorted { $0.1 < $1.1 }
            .prefix(3)
            .map(\.0)
    }

    private static func resample(_ points: [CGPoint], count: Int) -> [CGPoint] {
        guard points.count > 1 else { return Array(repeating: points.first ?? .zero, count: count) }
        var lengths: [CGFloat] = [0]
        for i in 1..<points.count {
            lengths.append(lengths[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y))
        }
        let total = lengths[lengths.count - 1]
        guard total > 0 else { return Array(repeating: points[0], count: count) }
        var result: [CGPoint] = []
        var segment = 1
        for i in 0..<count {
            let target = total * CGFloat(i) / CGFloat(count - 1)
            while segment < points.count - 1 && lengths[segment] < target { segment += 1 }
            let span = lengths[segment] - lengths[segment - 1]
            let t = span > 0 ? (target - lengths[segment - 1]) / span : 0
            let a = points[segment - 1], b = points[segment]
            result.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
        return result
    }
}
