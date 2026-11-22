// Builds "Trans 🏳️‍⚧️ Keyboard/emoji.txt" for the keyboard's emoji page from Unicode's
// emoji-test.txt (https://unicode.org/Public/emoji/latest/emoji-test.txt).
//
//   swift make-emoji-list.swift path/to/emoji-test.txt [CLDR annotation files…]
//
// The CLDR files (common/annotations/en.xml and common/annotationsDerived/en.xml from
// github.com/unicode-org/cldr) add each emoji's keywords as a third column, for search and
// suggestions.
//
// Keeps fully-qualified emoji up to the newest Emoji version that Apple Color Emoji on this
// Mac draws (the Mac and iPhone get new emoji in the same releases; judging each emoji alone
// wrongly dropped old couple sequences), leaves out skin-tone variants, and
// marks with "~" each emoji whose tones the keyboard can make with EmojiWords.toned.
// A "# Category" line starts each category; then one emoji per line, a tab, its name (for
// search), and, when it has any, a tab and its keywords ("laugh | lol").

import CoreText
import Foundation

let input = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 40, nil)
let tones: [Unicode.Scalar] = (0x1F3FB...0x1F3FF).compactMap(Unicode.Scalar.init)

func drawsAsOneGlyph(_ emoji: String) -> Bool {
	let text = NSAttributedString(string: emoji, attributes: [kCTFontAttributeName as NSAttributedString.Key: font])
	let line = CTLineCreateWithAttributedString(text)
	let runs = CTLineGetGlyphRuns(line) as! [CTRun]
	guard runs.count == 1, CTRunGetGlyphCount(runs[0]) == 1 else { return false }
	let runFont = (CTRunGetAttributes(runs[0]) as NSDictionary)[kCTFontAttributeName] as! CTFont
	var glyph = CGGlyph()
	CTRunGetGlyphs(runs[0], CFRange(location: 0, length: 1), &glyph)
	return CTFontCopyPostScriptName(runFont) as String == "AppleColorEmoji" && glyph != 0
}

/// Same rule as EmojiWords.toned: the tone goes after every modifier base, replacing FE0F.
func toned(_ emoji: String, _ tone: Unicode.Scalar) -> String {
	var scalars = String.UnicodeScalarView()
	var skipVariation = false
	for scalar in emoji.unicodeScalars {
		if skipVariation && scalar == "\u{FE0F}" { skipVariation = false; continue }
		skipVariation = false
		scalars.append(scalar)
		if scalar.properties.isEmojiModifierBase { scalars.append(tone); skipVariation = true }
	}
	return String(scalars)
}

/// "E17.0" in a line's comment, as 17.0.
func version(_ line: Substring) -> Double {
	line.split(separator: " ").first { $0.hasPrefix("E") && Double($0.dropFirst()) != nil }
		.flatMap { Double($0.dropFirst()) } ?? 0
}

var groups: [(name: String, emoji: [(text: String, version: Double, name: String)])] = []
var qualified = Set<String>()
for line in input.split(separator: "\n") {
	if line.hasPrefix("# group: ") {
		groups.append((String(line.dropFirst(9)), []))
		continue
	}
	guard !line.hasPrefix("#"), line.contains("; fully-qualified"),
				let hash = line.firstIndex(of: "#") else { continue }
	let emoji = line[line.index(after: hash)...].split(separator: " ")[0]
	qualified.insert(String(emoji))
	guard groups.last?.name != "Component",
				!emoji.unicodeScalars.contains(where: tones.contains) else { continue }
	// The comment is "# 😀 E1.0 grinning face": the name follows the version.
	let words = line[hash...].split(separator: " ")
	let name = words.drop { !($0.hasPrefix("E") && Double($0.dropFirst()) != nil) }.dropFirst().joined(separator: " ")
	groups[groups.count - 1].emoji.append((String(emoji), version(line[hash...]), name))
}

/// Keywords by emoji (without FE0F), from CLDR's `<annotation cp="😂">a | b</annotation>`
/// lines; the first file to name an emoji wins.
var keywords: [String: [String]] = [:]
for path in CommandLine.arguments.dropFirst(2) {
	let xml = try String(contentsOfFile: path, encoding: .utf8)
	func unescape(_ text: Substring) -> String {
		text.replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
			.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
			.replacingOccurrences(of: "&amp;", with: "&")
	}
	for line in xml.split(separator: "\n") {
		guard let start = line.range(of: "<annotation cp=\""), !line.contains("type=\"tts\""),
					let quote = line[start.upperBound...].firstIndex(of: "\""),
					let open = line[quote...].firstIndex(of: ">"),
					let close = line.range(of: "</annotation>") else { continue }
		let emoji = unescape(line[start.upperBound..<quote]).replacingOccurrences(of: "\u{FE0F}", with: "")
		guard keywords[emoji] == nil else { continue }
		keywords[emoji] = unescape(line[line.index(after: open)..<close.lowerBound]).split(separator: "|")
			.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty }
	}
}

let all = groups.filter { $0.name != "Component" }.flatMap(\.emoji)
let newestDrawn = all.filter { drawsAsOneGlyph($0.text) }.map(\.version).max() ?? 0
var output = ""
var dropped = 0
for group in groups where group.name != "Component" {
	let shown = group.emoji.filter { $0.version <= newestDrawn }
	dropped += group.emoji.count - shown.count
	output += "# " + group.name + "\n"
	for (emoji, _, name) in shown {
		let tonable = toned(emoji, tones[0]) != emoji && tones.allSatisfy { qualified.contains(toned(emoji, $0)) }
		let words = (keywords[emoji.replacingOccurrences(of: "\u{FE0F}", with: "")] ?? []).filter { $0 != name }
		output += (tonable ? emoji + "~" : emoji) + "\t" + name + (words.isEmpty ? "" : "\t" + words.joined(separator: " | ")) + "\n"
	}
}
let destination = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
	.appendingPathComponent("Trans 🏳️‍⚧️ Keyboard/emoji.txt")
try output.write(to: destination, atomically: true, encoding: .utf8)
print("wrote \(output.split(separator: "\n").count - (groups.count - 1)) emoji in \(groups.count - 1) groups, dropped \(dropped) newer than E\(newestDrawn)")
