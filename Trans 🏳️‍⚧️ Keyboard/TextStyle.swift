//
//  TextStyle.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Unicode "fonts": letters and digits swapped for look-alike characters (𝚆𝚛𝚒𝚝𝚎𝚛, 𝔊𝔬𝔱𝔥𝔦𝔠,
//  Sᴍᴀʟʟ Cᴀᴘs) or followed by combining marks (S̤̮m̤̮i̤̮l̤̮e̤̮). Only ASCII letters and digits change, one
//  character for one, so styled text can be read back as plain text for the typing logic.
//

nonisolated enum TextStyle: String, CaseIterable {
	case regular, writer, gothic, boldGothic, script, boldScript
	case serifBold, serifItalic, serifBoldItalic
	case sans, sansBold, sansItalic, sansBoldItalic
	case smallCaps, lines, smile, frown, tiny, circled, squared, wide, underline, strike

	/// The style's name, written in the style.
	var name: String {
		switch self {
		case .regular: "Regular"
		case .boldGothic: apply("Bold Gothic")
		case .script, .boldScript: apply("Script")
		case .serifBold, .serifItalic, .serifBoldItalic: apply("Serif")
		case .sans, .sansBold, .sansItalic, .sansBoldItalic: apply("Sans")
		case .smallCaps: apply("Small Caps")
		case .wide: apply("Wide")
		default: apply(rawValue.prefix(1).uppercased() + rawValue.dropFirst())
		}
	}

	/// `text` in this style. Characters other than ASCII letters and digits stay as they are,
	/// so styling styled text again changes nothing.
	func apply(_ text: String) -> String {
		guard self != .regular else { return text }
		var result = ""
		for character in text { result += styled(character) }
		return result
	}

	/// Whether the style has its own digits (else digits stay plain).
	var hasDigits: Bool { styled("1") != "1" }

	private func styled(_ character: Character) -> String {
		guard character.isASCII, let ascii = character.asciiValue,
					character.isLetter || character.isNumber else { return String(character) }
		let upper = ascii >= 65 && ascii <= 90, lower = ascii >= 97 && ascii <= 122
		let index = Int(upper ? ascii - 65 : lower ? ascii - 97 : ascii - 48)
		switch self {
		case .regular:
			return String(character)
		case .smile, .frown, .underline, .strike:
			let marks: [UInt32] = switch self {
			case .smile: [0x324, 0x32E]
			case .frown: [0x311, 0x308]
			case .underline: [0x332]
			default: [0x336]
			}
			return String(character) + String(String.UnicodeScalarView(marks.compactMap(Unicode.Scalar.init)))
		case .smallCaps:
			return lower ? String(Array(Self.smallCapitals)[index]) : String(character)
		case .tiny:
			if upper { return String(Array(Self.tinyCapitals)[index]) }
			if lower { return String(Array(Self.tinyLetters)[index]) }
			return String(Array(Self.tinyDigits)[index])
		case .circled:
			if upper { return scalar(0x24B6 + index) }
			if lower { return scalar(0x24D0 + index) }
			return index == 0 ? "⓪" : scalar(0x2460 + index - 1)
		case .squared:
			return upper || lower ? scalar(0x1F130 + index) : String(character)
		case .wide:
			return scalar((upper ? 0xFF21 : lower ? 0xFF41 : 0xFF10) + index)
		default:
			guard let block = Self.math[self] else { return String(character) }
			if !upper && !lower { return block.digits.map { scalar($0 + index) } ?? String(character) }
			if let hole = block.holes[character] { return scalar(hole) }
			return scalar((upper ? block.upper : block.upper + 26) + index)
		}
	}

	private func scalar(_ value: Int) -> String {
		Unicode.Scalar(UInt32(value)).map { String(Character($0)) } ?? ""
	}

	/// Mathematical Alphanumeric Symbols: where capitals start, where digits start, and the
	/// letters that live in Letterlike Symbols instead (ℎ, ℬ, ℭ…).
	private static let math: [TextStyle: (upper: Int, digits: Int?, holes: [Character: Int])] = [
		.serifBold: (0x1D400, 0x1D7CE, [:]),
		.serifItalic: (0x1D434, nil, ["h": 0x210E]),
		.serifBoldItalic: (0x1D468, nil, [:]),
		.script: (0x1D49C, nil, ["B": 0x212C, "E": 0x2130, "F": 0x2131, "H": 0x210B, "I": 0x2110, "L": 0x2112,
														 "M": 0x2133, "R": 0x211B, "e": 0x212F, "g": 0x210A, "o": 0x2134]),
		.boldScript: (0x1D4D0, nil, [:]),
		.gothic: (0x1D504, nil, ["C": 0x212D, "H": 0x210C, "I": 0x2111, "R": 0x211C, "Z": 0x2128]),
		.lines: (0x1D538, 0x1D7D8, ["C": 0x2102, "H": 0x210D, "N": 0x2115, "P": 0x2119, "Q": 0x211A, "R": 0x211D,
																"Z": 0x2124]),
		.boldGothic: (0x1D56C, nil, [:]),
		.sans: (0x1D5A0, 0x1D7E2, [:]),
		.sansBold: (0x1D5D4, 0x1D7EC, [:]),
		.sansItalic: (0x1D608, nil, [:]),
		.sansBoldItalic: (0x1D63C, nil, [:]),
		.writer: (0x1D670, 0x1D7F6, [:]),
	]

	private static let smallCapitals = "ᴀʙᴄᴅᴇꜰɢʜɪᴊᴋʟᴍɴᴏᴘǫʀꜱᴛᴜᴠᴡxʏᴢ"
	private static let tinyCapitals = "ᴬᴮᶜᴰᴱᶠᴳᴴᴵᴶᴷᴸᴹᴺᴼᴾᑫᴿˢᵀᵁⱽᵂˣʸᶻ"
	private static let tinyLetters = "ᵃᵇᶜᵈᵉᶠᵍʰⁱʲᵏˡᵐⁿᵒᵖᑫʳˢᵗᵘᵛʷˣʸᶻ"
	private static let tinyDigits = "⁰¹²³⁴⁵⁶⁷⁸⁹"

	/// Combining marks the styles add.
	private static let marks: Set<UInt32> = [0x324, 0x32E, 0x311, 0x308, 0x332, 0x336]

	/// Every styled character and the plain one it came from (lowercase wins where styles share one).
	private static let plainCharacters: [Character: Character] = {
		var map: [Character: Character] = [:]
		let plain = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
		for style in allCases where style != .regular {
			for character in plain {
				let styled = style.styled(character)
				guard styled.count == 1, let key = styled.first, key != character, map[key] == nil else { continue }
				map[key] = character
			}
		}
		return map
	}()

	/// `text` with every styled letter or digit turned back into its plain one, character for
	/// character, so counts and positions still match the styled text.
	static func plain(_ text: String) -> String {
		guard text.unicodeScalars.contains(where: { $0.value > 0x2FF }) else { return text }
		var result = ""
		for character in text {
			if let plain = plainCharacters[character] {
				result.append(plain)
			} else if character.unicodeScalars.count > 1, let first = character.unicodeScalars.first, first.isASCII,
								character.unicodeScalars.dropFirst().allSatisfy({ marks.contains($0.value) }) {
				result.append(Character(first))
			} else {
				result.append(character)
			}
		}
		return result
	}
}
