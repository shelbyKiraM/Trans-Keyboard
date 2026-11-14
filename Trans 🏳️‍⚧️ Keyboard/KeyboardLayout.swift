//
//  KeyboardLayout.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Key geometry measured from the stock keyboard (IMG_7491.PNG, 1320 × 2868 px).
//  All frames are in "design space": the 1320 × 813 px keyboard area at 3×,
//  which is 440 × 271 pt. The controller scales them to the real view size.
//

import CoreGraphics

enum KeyboardLayer {
	case letters, numbers, symbols, tools
	/// Phone-style digit pad, opened for number fields (iOS keeps its own keyboard for number pads).
	case numpad
	/// Our own emoji grid (keyboards can't open the Emoji keyboard); only ABC and ⌫ are keys.
	case emoji
}

/// What the focused field is for. URL and email fields get a few keys of their own.
enum FieldKind {
	case text, url, email, social
	
	/// Keys between space and the tools key on the letters page.
	var extraKeys: [String] {
		switch self {
		case .text: []
		case .url: ["/"]
		case .email, .social: ["@"]
		}
	}
}

enum Tool: Equatable {
	case left, right, up, down, lineStart, lineEnd, deleteForward
	case copy, cut, paste, format, undo, redo, openApp, dismiss, devKeys, autoPair, sidePanels
	/// Tap: Regular ↔ Writer. Hold: pick any `TextStyle`.
	case textStyle
}

enum KeyAction: Equatable {
	case character(String)
	case shift
	case backspace
	case space
	case returnKey
	case globe
	/// Opens the emoji page.
	case nextKeyboard
	case layer(KeyboardLayer)
	case tool(Tool)
}

struct KeySpec {
	let action: KeyAction
	var frame: CGRect
	/// Characters offered in a popup when the key is held.
	var alternates: [String] = []
	/// Small character in the key's corner: what holding it types first (Gboard's number hints).
	var hint: String?
	/// Drawn in the special-key color although it types a character (the bottom row's ".").
	var specialTint = false
	/// The alternate picked when the finger doesn't move: the digit on top-row letters, "?" on ".".
	var defaultAlternate: Int?
	
	/// Special keys get the special tint. Space matches the letter keys, like the stock keyboard.
	var kind: KeyboardTheme.KeyKind {
		if specialTint { return .special }
		switch action {
		case .character, .space: return .letter
		case .tool, .layer(.tools): return .tool
		default: return .special
		}
	}
}

enum KeyboardLayout {
	static let designSize = CGSize(width: 1320, height: 813)
	/// Horizontal distance between neighbouring letter keys.
	static let pitch: CGFloat = 130
	/// Widths of the side panels; their keys sit left of 0 and right of `designSize.width`. The
	/// left one (3 narrow columns) is narrower than the right one (2 columns of arrows and edits).
	static let leftPanelWidth: CGFloat = 250
	static let rightPanelWidth: CGFloat = 330
	/// Top of the first key row. The area above holds the suggestion bar.
	static let keysTop: CGFloat = 153
	/// Height of the four key rows, from the first row's top to the keyboard's bottom.
	static let keysAreaHeight: CGFloat = 660
	/// Developer keys shown in the suggestion bar when the developer row is on.
	static let devKeys = ["\t", "(", "=>", "{", "}", "[", "]", "<", ">", ":", ",", "`", "|", "~"]
	
	/// Four rows filling the key area down to its bottom edge, 18 px apart like the columns.
	private static let rowTops: [CGFloat] = [153, 322.5, 492, 661.5]
	private static let keyHeight: CGFloat = 151.5
	
	/// The emoji page's grid over the top three rows, and its category buttons between ABC
	/// and ⌫, before the `top` offset.
	static let emojiGridFrame = CGRect(x: 0, y: rowTops[0], width: designSize.width,
																		 height: rowTops[2] + keyHeight - rowTops[0])
	static let emojiCategoryFrame = CGRect(x: 228, y: rowTops[3], width: 904, height: keyHeight)
	private static let keyWidth: CGFloat = 112
	private static let sideKeyWidth: CGFloat = 150
	
	/// `top` moves every key row so the first starts there (the key-size setting).
	/// `sidePanels` adds the landscape tool columns left and right of the keys.
	static func keys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind = .text,
									 sidePanels: Bool = false, toolsKeySide: ToolsKeySide = .off,
									 top: CGFloat = keysTop) -> [KeySpec] {
		var keys = baseKeys(for: layer, showsGlobe: showsGlobe, field: field, toolsKey: sidePanels ? .off : toolsKeySide)
		if sidePanels { keys += sidePanelKeys }
		keys = keys.map {
			var spec = $0
			spec.frame = spec.frame.offsetBy(dx: 0, dy: top - keysTop)
			return spec
		}
		if layer != .numpad && layer != .emoji {
			keys.append(KeySpec(action: .layer(.tools), frame: toolsButtonFrame(top: top, sidePanels: sidePanels)))
		}
		return keys
	}
	
	/// The tools button at the suggestion bar's left, like Gboard's G button. It sits in the
	/// bar, so it keeps its place whatever the bar's height.
	static func toolsButtonFrame(top: CGFloat, sidePanels: Bool) -> CGRect {
		let height = top * 0.64
		return CGRect(x: (sidePanels ? -leftPanelWidth : 0) + 19, y: (top - height) / 2 - 4,
									width: max(112, height * 1.4), height: height)
	}
	
	/// Tool panels beside the letters (landscape, or portrait when switched on), like the old
	/// Plus phones: settings and edits on the left, history and caret moves on the right. They
	/// reach into the letter area's side margin, leaving a 6 px gap to the outer letter keys.
	private static var sidePanelKeys: [KeySpec] {
		var keys: [KeySpec] = []
		let gap: CGFloat = 12, edge: CGFloat = 10, inner: CGFloat = 13  // letters start at 19
		let left: [[KeyAction]] = [
			[.tool(.openApp), .tool(.devKeys), .tool(.autoPair)],
			[.layer(.tools), .tool(.cut), .tool(.copy)],
			[.tool(.sidePanels), .tool(.dismiss), .character("\t")],
			[.tool(.paste), .tool(.format)],
		]
		keys += panel(left, from: -leftPanelWidth + edge, to: inner, gap: gap)
		let right: [[KeyAction]] = [
			[.tool(.undo), .tool(.redo)],
			[.tool(.lineStart), .tool(.lineEnd)],
			[.tool(.up), .tool(.down)],
			[.tool(.left), .tool(.right)],
		]
		keys += panel(right, from: designSize.width - inner, to: designSize.width + rightPanelWidth - edge, gap: gap)
		return keys
	}
	
	/// Rows of keys spread evenly between `minX` and `maxX`.
	private static func panel(_ rows: [[KeyAction]], from minX: CGFloat, to maxX: CGFloat, gap: CGFloat) -> [KeySpec] {
		var keys: [KeySpec] = []
		for (row, actions) in rows.enumerated() {
			let width = (maxX - minX - gap * CGFloat(actions.count - 1)) / CGFloat(actions.count)
			for (column, action) in actions.enumerated() {
				var spec = key(action, x: minX + CGFloat(column) * (width + gap), width: width, row: row)
				spec.specialTint = action == .character("\t")  // tab is a tool here, not a character key
				keys.append(spec)
			}
		}
		return keys
	}
	
	/// `toolsKey` puts a second tools key beside space; off while the side panels hold every tool.
	private static func baseKeys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind,
															 toolsKey: ToolsKeySide) -> [KeySpec] {
		if layer == .numpad { return numpadKeys }
		if layer == .emoji {
			return [key(.layer(.letters), x: 20, width: 190, row: 3), key(.backspace, x: 1150, width: sideKeyWidth, row: 3)]
		}
		var keys: [KeySpec] = []
		switch layer {
		case .numpad, .emoji:
			break
		case .letters:
			keys += row("qwertyuiop", x: 19, row: 0)
			keys += row("asdfghjkl", x: 84, row: 1)
			keys.append(key(.shift, x: 20, width: sideKeyWidth, row: 2))
			keys += row("zxcvbnm", x: 214, row: 2)
		case .numbers:
			keys += row("1234567890", x: 19, row: 0)
			keys += row("-/:;()$&@\"", x: 19, row: 1)
			keys.append(key(.layer(.symbols), x: 20, width: sideKeyWidth, row: 2))
			keys += row(".,?!'", x: 188, row: 2, width: 174, pitch: 192)  // fills #+= … ⌫
		case .symbols:
			keys += row("[]{}#%^*+=", x: 19, row: 0)
			keys += row("_\\|~<>€£¥•", x: 19, row: 1)
			keys.append(key(.layer(.numbers), x: 20, width: sideKeyWidth, row: 2))
			keys += row(".,?!'", x: 188, row: 2, width: 174, pitch: 192)  // fills 123 … ⌫
		case .tools:
			return toolsPageKeys(showsGlobe: showsGlobe)
		}
		keys.append(key(.backspace, x: 1150, width: sideKeyWidth, row: 2))
		
		// Bottom row: 123 | emoji | (globe) | (tools) | space | (/ or @) | (tools) | . | return. The bar has a tools key too.
		keys.append(key(.layer(layer == .letters ? .numbers : .letters), x: 20, width: 190, row: 3))
		keys.append(key(.nextKeyboard, x: 228, width: 130, row: 3))
		var spaceX: CGFloat = 376
		if showsGlobe {
			keys.append(key(.globe, x: spaceX, width: 130, row: 3))
			spaceX += 148
		}
		if toolsKey == .left {
			keys.append(key(.layer(.tools), x: spaceX, width: 112, row: 3))
			spaceX += 130
		}
		let extras = layer == .letters ? field.extraKeys : []
		let spaceEnd = (toolsKey == .right ? 763 : 893) - CGFloat(extras.count) * 130
		keys.append(key(.space, x: spaceX, width: spaceEnd - spaceX, row: 3))
		for (index, character) in extras.enumerated() {
			var extra = key(.character(character), x: spaceEnd + 18 + CGFloat(index) * 130, width: 112, row: 3)
			if field == .social && character == "@" {
				// Social fields mention and tag: holding @ types #.
				extra.alternates = ["@", "#"]
				extra.defaultAlternate = 1
			}
			keys.append(extra)
		}
		if toolsKey == .right { keys.append(key(.layer(.tools), x: 781, width: 112, row: 3)) }
		var dot = key(.character("."), x: 911, width: 112, row: 3)
		dot.specialTint = true
		if field == .url || field == .email {
			dot.alternates = domainEndings
			dot.defaultAlternate = 0
		} else {
			dot.alternates = dotAlternates
			dot.defaultAlternate = dotAlternates.firstIndex(of: "?")
		}
		keys.append(dot)
		keys.append(key(.returnKey, x: 1041, width: 260, row: 3))
		return keys
	}
	
	/// The tools page: ABC and edits on top, toggles, line moves and deletes, then a bottom row
	/// with the arrows in an inverted T at the right (↑ above ↓).
	private static func toolsPageKeys(showsGlobe: Bool) -> [KeySpec] {
		var keys: [KeySpec] = []
		func spread(_ tools: [Tool], row: Int) {
			let pitch = (1301 - 228 + 18) / CGFloat(tools.count)
			for (index, tool) in tools.enumerated() {
				keys.append(key(.tool(tool), x: 228 + CGFloat(index) * pitch, width: pitch - 18, row: row))
			}
		}
		keys.append(key(.layer(.letters), x: 20, width: 190, row: 0))
		spread([.cut, .copy, .paste, .format, .undo, .redo], row: 0)
		keys.append(key(.tool(.openApp), x: 20, width: 190, row: 1))
		spread([.textStyle, .devKeys, .autoPair, .sidePanels, .dismiss], row: 1)
		keys.append(key(.tool(.lineStart), x: 20, width: 361, row: 2))
		keys.append(key(.tool(.lineEnd), x: 399, width: 364, row: 2))
		keys.append(key(.tool(.up), x: 781, width: 112, row: 2))
		keys.append(key(.tool(.deleteForward), x: 911, width: 221, row: 2))
		keys.append(key(.backspace, x: 1150, width: sideKeyWidth, row: 2))
		keys.append(key(.layer(.numbers), x: 20, width: 190, row: 3))
		keys.append(key(.nextKeyboard, x: 228, width: 130, row: 3))
		var spaceX: CGFloat = 376
		if showsGlobe {
			keys.append(key(.globe, x: spaceX, width: 130, row: 3))
			spaceX += 148
		}
		keys.append(key(.space, x: spaceX, width: 633 - spaceX, row: 3))
		for (index, tool) in [Tool.left, .down, .right].enumerated() {
			keys.append(key(.tool(tool), x: 651 + CGFloat(index) * 130, width: 112, row: 3))
		}
		keys.append(key(.returnKey, x: 1041, width: 260, row: 3))
		return keys
	}
	
	/// Accents and related characters offered when a key is held, like the stock keyboard.
	private static let heldAlternates: [Character: [String]] = [
		// Letters: the plain letter first (picked when the finger doesn't move), then accents,
		// commonest first. Top-row letters start with their digit, which is picked instead.
		"q": ["1", "q"], "w": ["2", "w", "ŵ"],
		"e": ["3", "e", "é", "è", "ê", "ë", "ē", "ė", "ę", "ě", "ẽ"],
		"r": ["4", "r", "ř", "ṟ"], "t": ["5", "t", "þ", "ț", "ť", "ṯ"],
		"y": ["6", "y", "ý", "ÿ", "ŷ"],
		"u": ["7", "u", "ü", "ú", "ù", "û", "ū", "ů", "ű", "ũ", "ų", "ǔ"],
		"i": ["8", "i", "į", "ı", "ī", "ĩ", "ï", "í", "ì", "î", "ǐ"],
		"o": ["9", "o", "ő", "ō", "õ", "ø", "œ", "ǒ", "ö", "ó", "ò", "ô"],
		"p": ["0", "p"],
		"a": ["a", "à", "á", "â", "ä", "æ", "ã", "å", "ā", "ă", "ą", "ǎ"],
		"s": ["s", "ß", "ś", "š", "ş", "ș"], "d": ["d", "ð", "ď", "ḏ"],
		"g": ["g", "ğ", "ġ"], "h": ["h", "ħ"], "k": ["k", "ķ"], "l": ["l", "ł", "ļ", "ľ", "ḻ"],
		"z": ["z", "ž", "ź", "ż"], "c": ["c", "ç", "ć", "č", "ċ"],
		"n": ["n", "ñ", "ń", "ņ", "ň", "ṉ", "ŋ"],
		"0": ["°"],
		"-": ["–", "—", "·"],  // middle dot; the #+= page has the bigger bullet •
		"$": ["€", "£", "¥", "₩", "¢", "₽", "₹"],
		"&": ["§"],
		"\"": ["“", "”", "„", "«", "»"],
		"'": ["‘", "’", "`"],
		"?": ["¿"],
		"!": ["¡"],
		"/": ["\\"],
		".": ["…"],
		"%": ["‰"],
		"=": ["≠", "≈"],
	]
	
	/// Top-row letters: the digit they type when held, shown as a hint.
	private static let digitHints: [Character: String] = [
		"q": "1", "w": "2", "e": "3", "r": "4", "t": "5", "y": "6", "u": "7", "i": "8", "o": "9", "p": "0",
	]
	
	/// Shown in two rows of 8 when "." is held.
	static let dotAlternates = ["&", "%", "+", "\"", "-", ":", "'", "@",
															";", "/", "(", ")", "#", "!", ",", "?"]
	
	/// 1–9 in three rows, then . 0 ⌫, like Apple's decimal pad. Signs and ABC on the left;
	/// tools, space and a tall return on the right.
	private static var numpadKeys: [KeySpec] {
		var keys: [KeySpec] = []
		for (row, sign) in ["+", "-", ","].enumerated() {
			keys.append(key(.character(sign), x: 20, width: 190, row: row))
		}
		keys.append(key(.layer(.letters), x: 20, width: 190, row: 3))
		let digitWidth: CGFloat = 276, digitPitch: CGFloat = 294
		for (index, digit) in "123456789".enumerated() {
			keys.append(key(.character(String(digit)), x: 228 + CGFloat(index % 3) * digitPitch,
											width: digitWidth, row: index / 3))
		}
		var dot = key(.character("."), x: 228, width: digitWidth, row: 3)
		dot.alternates = dotAlternates
		dot.defaultAlternate = dotAlternates.firstIndex(of: "?")
		dot.specialTint = true
		keys.append(dot)
		keys.append(key(.character("0"), x: 228 + digitPitch, width: digitWidth, row: 3))
		keys.append(key(.backspace, x: 228 + 2 * digitPitch, width: digitWidth, row: 3))
		keys.append(key(.layer(.tools), x: 1110, width: 191, row: 0))
		keys.append(key(.space, x: 1110, width: 191, row: 1))
		var enter = key(.returnKey, x: 1110, width: 191, row: 2)
		enter.frame.size.height = rowTops[3] + keyHeight - rowTops[2]
		keys.append(enter)
		return keys
	}
	
	/// Shown when "." is held in URL and email fields.
	static let domainEndings = [".com", ".org", ".net", ".cat", ".edu", ".io", ".dev", ".gay"]
	
	private static func row(_ characters: String, x: CGFloat, row: Int,
													width: CGFloat = keyWidth, pitch: CGFloat = pitch) -> [KeySpec] {
		characters.enumerated().map { index, character in
			var spec = key(.character(String(character)), x: x + CGFloat(index) * pitch, width: width, row: row)
			spec.alternates = heldAlternates[character] ?? []
			spec.hint = digitHints[character]
			if !character.isLetter && !spec.alternates.isEmpty {
				// Symbols offer themselves first and start on it, like the stock keyboard.
				spec.alternates.insert(String(character), at: 0)
			}
			// The digit on top-row letters, the plain letter on the rest, the symbol itself on symbols.
			if !spec.alternates.isEmpty { spec.defaultAlternate = 0 }
			return spec
		}
	}
	
	private static func key(_ action: KeyAction, x: CGFloat, width: CGFloat, row: Int) -> KeySpec {
		KeySpec(action: action, frame: CGRect(x: x, y: rowTops[row], width: width, height: keyHeight))
	}
}
