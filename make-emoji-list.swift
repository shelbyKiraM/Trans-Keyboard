// Builds "Trans 🏳️‍⚧️ Keyboard/emoji.txt" for the keyboard's emoji page from Unicode's
// emoji-test.txt (https://unicode.org/Public/emoji/latest/emoji-test.txt).
//
//   swift make-emoji-list.swift path/to/emoji-test.txt
//
// Keeps fully-qualified emoji up to the newest Emoji version that Apple Color Emoji on this
// Mac draws (the Mac and iPhone get new emoji in the same releases; judging each emoji alone
// wrongly dropped old couple sequences), leaves out skin-tone variants, and
// marks with "~" each emoji whose tones the keyboard can make with EmojiWords.toned.
// One line per category: name, a tab, then the emoji separated by spaces.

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

var groups: [(name: String, emoji: [(text: String, version: Double)])] = []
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
	groups[groups.count - 1].emoji.append((String(emoji), version(line[hash...])))
}

let all = groups.filter { $0.name != "Component" }.flatMap(\.emoji)
let newestDrawn = all.filter { drawsAsOneGlyph($0.text) }.map(\.version).max() ?? 0
var output = ""
var dropped = 0
for group in groups where group.name != "Component" {
	let shown = group.emoji.filter { $0.version <= newestDrawn }.map(\.text)
	dropped += group.emoji.count - shown.count
	let marked = shown.map { emoji in
		let tonable = toned(emoji, tones[0]) != emoji && tones.allSatisfy { qualified.contains(toned(emoji, $0)) }
		return tonable ? emoji + "~" : emoji
	}
	output += group.name + "\t" + marked.joined(separator: " ") + "\n"
}
let destination = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
	.appendingPathComponent("Trans 🏳️‍⚧️ Keyboard/emoji.txt")
try output.write(to: destination, atomically: true, encoding: .utf8)
print("wrote \(output.split(separator: " ").count) emoji in \(groups.count - 1) groups, dropped \(dropped) newer than E\(newestDrawn)")
