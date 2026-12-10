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
	/// The color picker (ColorPageView), opened from the tools; only ABC and ⌫ are keys.
	case color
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
	case left, right, up, down, lineStart, lineEnd, wordStart, wordEnd, deleteForward
	case copy, cut, paste, format, undo, redo, openApp, dismiss, devKeys, autoPair, sidePanels
	/// Tap: Regular ↔ Writer. Hold: pick any `TextStyle`.
	case textStyle
	/// Opens the color picker page.
	case colorPicker
	/// Terminal mode on/off: arrows type ANSI escape sequences (for shells in apps like Blink).
	case terminal
	/// Types ESC (0x1B).
	case escape
	/// Ctrl: the next letter (or @ [ \ ] ^ _) types its control character (c → 0x03).
	case control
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
	/// A tools-layout key marked ":R": a tap goes back to the letters afterwards.
	var returnsToLetters = false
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
	/// Widths of the side panels; their keys sit left of 0 and right of `designSize.width`.
	/// Set from the app's Tools layout settings (`SharedSettings.sidePanelWidth`).
	static var leftPanelWidth: CGFloat = 140
	static var rightPanelWidth: CGFloat = 160
	/// Top of the first key row. The area above holds the suggestion bar.
	static let keysTop: CGFloat = 153
	/// Height of the four key rows, from the first row's top to the keyboard's bottom.
	static let keysAreaHeight: CGFloat = 660
	/// Developer keys shown in the suggestion bar when the developer row is on.
	static let devKeys = ["\t", "(", "=>", "{", "}", "[", "]", "<", ">", ":", ",", "`", "|", "~"]
	
	/// Four rows filling the key area down to its bottom edge, 18 px apart like the columns.
	private static let rowTops: [CGFloat] = [153, 322.5, 492, 661.5]
	/// Height a row takes with its gap: the top tool row (`topRow`) adds this above the rows.
	static let rowPitch: CGFloat = 169.5
	private static let keyHeight: CGFloat = 151.5
	
	/// The emoji page's grid (and the color picker) over the top three rows, and its category buttons between ABC
	/// and ⌫, before the `top` offset.
	static let emojiGridFrame = CGRect(x: 0, y: rowTops[0], width: designSize.width,
																		 height: rowTops[2] + keyHeight - rowTops[0])
	static let emojiCategoryFrame = CGRect(x: 228, y: rowTops[3], width: 904, height: keyHeight)
	private static let keyWidth: CGFloat = 112
	private static let sideKeyWidth: CGFloat = 150
	
	/// `top` moves every key row so the first starts there (the key-size setting).
	/// `sidePanels` adds the landscape tool columns left and right of the keys.
	/// `topRow` puts the top tool row at `top` and the other rows one `rowPitch` lower, plus `topRowGap`.
	/// `topRowFlipped` (with `topRow`) moves the tool row to the very top and the suggestion bar's band
	/// down to just above the letters; the gap then sits under the tool row.
	static func keys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind = .text,
									 sidePanels: Bool = false, toolsKeySide: ToolsKeySide = .off,
									 terminalMode: Bool = false, top: CGFloat = keysTop, topRow: Bool = false,
									 topRowFlipped: Bool = false, topRowGap: CGFloat = 0) -> [KeySpec] {
		var keys = baseKeys(for: layer, showsGlobe: showsGlobe, field: field, toolsKey: toolsKeySide, terminal: terminalMode)
		if sidePanels { keys += sidePanelKeys(terminal: terminalMode) }
		let flipped = topRow && topRowFlipped
		// Where the suggestion bar's band starts: the top (0) unless flipped.
		let barTop = flipped ? rowPitch + topRowGap : 0
		let rowsTop = top + (topRow ? rowPitch + topRowGap : 0)
		keys = keys.map {
			var spec = $0
			spec.frame = spec.frame.offsetBy(dx: 0, dy: rowsTop - keysTop)
			return spec
		}
		if topRow {
			// One line, across the letters (and the side panels when they show).
			let row = Array(ToolLayout.rows(.topRow, terminal: terminalMode).prefix(1))
			keys += toolKeys(row, from: sidePanels ? -leftPanelWidth + 10 : 19,
											 to: designSize.width + (sidePanels ? rightPanelWidth - 10 : -19), gap: 18, showsGlobe: false)
				.map { var spec = $0; spec.frame = spec.frame.offsetBy(dx: 0, dy: (flipped ? 0 : top) - keysTop); return spec }
		}
		if layer != .numpad && layer != .emoji {
			let tools = toolsButtonFrame(top: top, sidePanels: sidePanels).offsetBy(dx: 0, dy: barTop)
			keys.append(KeySpec(action: .layer(.tools), frame: tools))
			// Terminal mode puts Esc right of it; the suggestion bar starts after both.
			if terminalMode { keys.append(KeySpec(action: .tool(.escape), frame: tools.offsetBy(dx: tools.width + 12, dy: 0))) }
		}
		return keys
	}
	
	/// The tools button at the suggestion bar's left, like Gboard's G button. It sits in the
	/// bar, so it keeps its place whatever the bar's height. Narrower than a letter key, so the
	/// suggestions (which start after it) get more room.
	static func toolsButtonFrame(top: CGFloat, sidePanels: Bool) -> CGRect {
		let height = top * 0.64
		return CGRect(x: (sidePanels ? -leftPanelWidth : 0) + 19, y: (top - height) / 2 - 4,
									width: max(84, height * 1.05), height: height)
	}
	
	/// Tool panels beside the letters (landscape, or portrait when switched on), like the old
	/// Plus phones, laid out from `ToolLayout` (editable in the app). They reach into the
	/// letter area's side margin, leaving a 6 px gap to the outer letter keys.
	private static func sidePanelKeys(terminal: Bool) -> [KeySpec] {
		let edge: CGFloat = 10, inner: CGFloat = 13  // letters start at 19
		return toolKeys(ToolLayout.rows(.leftPanel, terminal: terminal), from: -leftPanelWidth + edge, to: inner, gap: 12, showsGlobe: false)
		+ toolKeys(ToolLayout.rows(.rightPanel, terminal: terminal), from: designSize.width - inner,
							 to: designSize.width + rightPanelWidth - edge, gap: 12, showsGlobe: false)
	}
	
	/// Keys for `ToolLayout` rows, each row spread between `minX` and `maxX` by weight.
	/// `letterWidths` (the tools page) gives the keys the letters page also has its own widths there,
	/// whatever their weight; the other keys share what is left.
	private static func toolKeys(_ rows: [ToolLayout.Row], from minX: CGFloat, to maxX: CGFloat,
															 gap rowGap: CGFloat, showsGlobe: Bool, letterWidths: Bool = false) -> [KeySpec] {
		var keys: [KeySpec] = []
		let rows = Array(rows.prefix(4))
		for (row, line) in rows.enumerated() {
			let gap = line.gap.map { CGFloat($0) } ?? rowGap
			// "gap" takes up its width like a key but draws nothing (action nil).
			let entries: [(name: String, action: KeyAction?, weight: CGFloat, returnsToLetters: Bool, widthOf: String?)] = line.keys
				.filter { $0.name != "globe" || showsGlobe }
				.compactMap { entry in
					if entry.name == "gap" { return (entry.name, nil, CGFloat(entry.weight), false, entry.widthOf) }
					return action(named: entry.name).map { (entry.name, $0, CGFloat(entry.weight), entry.returnsToLetters, entry.widthOf) }
				}
			guard entries.contains(where: { $0.action != nil }) else { continue }
			// The width `name` has in this row on the letters page, if it is one of its keys.
			func letterPageWidth(_ name: String) -> CGFloat? {
				// format stands where the letters page's tools key is only in the bottom row.
				if name == "format" && row != rows.count - 1 { return nil }
				if name == "space" && entries.contains(where: { $0.name == "globe" }) { return 257 }
				// Above the bottom row, 123 and ABC match shift (the key in their spot there).
				if (name == "123" || name == "abc") && row != rows.count - 1 { return sideKeyWidth }
				return letterPageWidths[name]
			}
			// ":name" (tab:123) sizes a key like that one anywhere; on the tools page the letters
			// page's own keys keep their widths too.
			var fixed = entries.map { entry -> CGFloat? in
				if let other = entry.widthOf { return letterPageWidth(other) }
				return letterWidths ? letterPageWidth(entry.name) : nil
			}
			let free = maxX - minX - gap * CGFloat(entries.count - 1) - fixed.reduce(0) { $0 + ($1 ?? 0) }
			let freeWeight = zip(entries, fixed).reduce(0) { $0 + ($1.1 == nil ? $1.0.weight : 0) }
			// Too many fixed keys to fit: fall back to weights for the whole row.
			if free < 0 { fixed = fixed.map { _ in nil } }
			let anyFixed = fixed.contains { $0 != nil }
			let unit = anyFixed
				? (freeWeight > 0 ? free / freeWeight : 0)
				: (maxX - minX - gap * CGFloat(entries.count - 1)) / entries.reduce(0) { $0 + $1.weight }
			var x = minX
			for (entry, fixedWidth) in zip(entries, fixed) {
				let width = fixedWidth ?? unit * entry.weight
				if let action = entry.action {
					var spec = key(action, x: x, width: width, row: row)
					spec.specialTint = action == .character("\t")  // tab is a tool here, not a character key
					spec.returnsToLetters = entry.returnsToLetters
					if entry.name.count == 1, let character = entry.name.first {
						// A character key holds the same options as on the letter and 123 pages ("/" offers \\).
						(spec.alternates, spec.defaultAlternate) = alternates(for: character)
					}
					if entry.name == "longDot" || entry.name == "longExclamation" {
						// The letters page's "." key (or one typing "!"): special tint, hold for punctuation.
						spec.specialTint = true
						spec.alternates = dotAlternates
						spec.defaultAlternate = dotAlternates.firstIndex(of: "?")
					}
					keys.append(spec)
				}
				x += width + gap
			}
		}
		return keys
	}

	/// Widths of the keys the letters page shares with the tools page (`baseKeys`): format
	/// stands for the tools key beside space, and space is its width without a globe key.
	private static let letterPageWidths: [String: CGFloat] = [
		"abc": 190, "123": 190, "emoji": 130, "format": 112, "space": 387, "longDot": 112,
		"longExclamation": 112, "return": 260, "backspace": sideKeyWidth,
	]
	
	private static let toolsByName: [String: Tool] = [
		"left": .left, "right": .right, "up": .up, "down": .down, "lineStart": .lineStart, "lineEnd": .lineEnd,
		"wordStart": .wordStart, "wordEnd": .wordEnd, "deleteForward": .deleteForward, "copy": .copy, "cut": .cut,
		"paste": .paste, "format": .format, "undo": .undo, "redo": .redo, "openApp": .openApp, "dismiss": .dismiss,
		"devKeys": .devKeys, "autoPair": .autoPair, "sidePanels": .sidePanels, "textStyle": .textStyle,
		"colorPicker": .colorPicker, "terminal": .terminal, "esc": .escape, "ctrl": .control,
	]
	
	/// The key a `ToolLayout` name stands for; any other single character types itself.
	private static func action(named name: String) -> KeyAction? {
		if let tool = toolsByName[name] { return .tool(tool) }
		switch name {
		case "abc": return .layer(.letters)
		case "123": return .layer(.numbers)
		case "symbols": return .layer(.symbols)
		case "tools": return .layer(.tools)
		case "emoji": return .nextKeyboard
		case "globe": return .globe
		case "tab": return .character("\t")
		case "backspace": return .backspace
		case "space": return .space
		case "return": return .returnKey
		case "longDot": return .character(".")
		case "longExclamation": return .character("!")
		default: return name.count == 1 ? .character(name) : nil
		}
	}
	
	/// `toolsKey` puts a second tools key beside space (next to emoji or ".", by side), with or
	/// without the side panels.
	private static func baseKeys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind,
															 toolsKey: ToolsKeySide, terminal: Bool) -> [KeySpec] {
		if layer == .numpad { return numpadKeys }
		if layer == .emoji || layer == .color {
			var keys = [key(.layer(.letters), x: 20, width: 190, row: 3), key(.backspace, x: 1150, width: sideKeyWidth, row: 3)]
			if layer == .color {
				// Between ABC and ⌫: tools, space and the arrows, for moving around while placing colors.
				keys += toolKeys([ToolLayout.Row(keys: ["tools", "space", "left", "right", "up", "down"].map { ToolLayout.Key(name: $0, weight: $0 == "space" ? 3 : 1) })],
												 from: 228, to: 1132, gap: 18, showsGlobe: false)
					.map { var spec = $0; spec.frame.origin.y = rowTops[3]; return spec }
			}
			return keys
		}
		var keys: [KeySpec] = []
		switch layer {
		case .numpad, .emoji, .color:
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
			return toolsPageKeys(showsGlobe: showsGlobe, terminal: terminal)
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
	
	/// The tools page, laid out from `ToolLayout` (editable in the app) across the full width.
	private static func toolsPageKeys(showsGlobe: Bool, terminal: Bool) -> [KeySpec] {
		toolKeys(ToolLayout.rows(.toolsPage, terminal: terminal), from: 20, to: 1301, gap: 18, showsGlobe: showsGlobe, letterWidths: true)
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
			(spec.alternates, spec.defaultAlternate) = alternates(for: character)
			spec.hint = digitHints[character]
			return spec
		}
	}
	
	/// What holding `character` offers, and the option picked if the finger doesn't move.
	/// Characters auto-close pairs ("(" types "()"). Holding one types it with auto-close flipped,
	/// so they all hold a popup, if only of themselves.
	static let pairOpeners: Set<Character> = ["(", "[", "{", "\"", "`", "'"]
	
	private static func alternates(for character: Character) -> ([String], Int?) {
		var alternates = heldAlternates[character] ?? []
		if alternates.isEmpty && pairOpeners.contains(character) { return ([String(character)], 0) }
		if !character.isLetter && !alternates.isEmpty {
			// Symbols offer themselves first and start on it, like the stock keyboard.
			alternates.insert(String(character), at: 0)
		}
		// The digit on top-row letters, the plain letter on the rest, the symbol itself on symbols.
		return (alternates, alternates.isEmpty ? nil : 0)
	}
	
	private static func key(_ action: KeyAction, x: CGFloat, width: CGFloat, row: Int) -> KeySpec {
		KeySpec(action: action, frame: CGRect(x: x, y: rowTops[row], width: width, height: keyHeight))
	}
}
