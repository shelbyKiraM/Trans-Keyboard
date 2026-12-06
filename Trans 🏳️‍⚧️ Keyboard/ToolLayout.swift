//
//  ToolLayout.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The tools page and side panels as editable text: one line per key row, keys by name (any
//  case, or the first letters that name only one key), each optionally followed by ":weight"
//  (its width relative to the others, default 1) and ":R" (back to the letters after a tap), in
//  either order. Shared with the app, which edits it; the keyboard turns names into keys
//  (KeyboardLayout.toolKeys). "normal-terminal" (textStyle:1.3-ctrl:1.5) is one key that is
//  the first while terminal mode is off and the second while it is on. ":name" instead of a
//  weight (tab:123, deleteForward:delete) makes a key as wide as that key on the letters page.
//  "S:gap" first on a line sets that row's gap; a "\" at a line's end joins the next line to it.
//

import Foundation

nonisolated enum ToolLayout {
	enum Area: String, CaseIterable {
		case toolsPage, leftPanel, rightPanel, topRow

		var title: String {
			switch self {
			case .toolsPage: "Tools page"
			case .leftPanel: "Left side panel"
			case .rightPanel: "Right side panel"
			case .topRow: "Top tool row"
			}
		}

		/// The default: the layout tuned on the phone, saved 2026-11-29. The tools page's bottom row
		/// puts format where the letters page has its tools key (`SharedSettings.toolsKeySide`).
		var defaultText: String {
			switch self {
			case .toolsPage:
				"""
				format:R devKeys autoPair:R textStyle:R copy:R paste:R openApp sidePanels:R colorPicker dismiss

				symbols:123 tab undo lineStart up lineEnd redo terminal:R deleteForward:delete

				123 wordStart left down right wordEnd backspace

				\(SharedSettings.toolsKeySide == .right
					? "abc emoji space format:R longDot:R return"
					: "abc emoji format:R space longDot:R return")
				"""
			case .leftPanel:
				"""
				tab

				undo redo

				?:2 longExclamation:3

				sidePanels
				"""
			case .rightPanel:
				"""
				wordStart wordEnd

				up down

				left right

				dismiss
				"""
			case .topRow:
				"tab undo redo cut copy paste left right"
			}
		}
	}

	/// Every key name the layout understands. Any other single character types itself.
	static let names: [String] = [
		"left", "right", "up", "down", "lineStart", "lineEnd", "wordStart", "wordEnd", "deleteForward",
		"copy", "cut", "paste", "format", "undo", "redo", "openApp", "dismiss", "devKeys", "autoPair",
		"sidePanels", "textStyle", "abc", "123", "symbols", "tools", "emoji", "globe", "tab",
		"backspace", "space", "return", "gap", "longDot", "colorPicker", "terminal", "esc", "ctrl",
		"longExclamation",
	]

	struct Key: Equatable {
		let name: String
		let weight: Double
		/// ":R": the keyboard goes back to the letters after the key is tapped.
		var returnsToLetters = false
		/// The key that takes this one's place in terminal mode ("textStyle-ctrl").
		var terminal: [Key] = []
		/// ":123", ":delete": as wide as that key is on the letters page, whatever the weight.
		var widthOf: String?
	}

	struct Row: Equatable {
		var keys: [Key] = []
		/// "S:8" first on the line: the space between this row's keys, in design px.
		var gap: Double?
	}

	/// The key name `typed` stands for: a name in any case, or the start (2+ letters) of a name
	/// ("lo" → longDot, "l" types l). When several names start that way, the one listed first in
	/// `names` wins, so newer names never take over a short form already in use ("te" stays
	/// textStyle after terminal joined). A single character stands for itself.
	static func name(for typed: String) -> String? {
		if typed.count == 1 { return typed }
		let lower = typed.lowercased()
		if let exact = names.first(where: { $0.lowercased() == lower }) { return exact }
		return names.first { $0.lowercased().hasPrefix(lower) }
	}

	/// The area's rows: the saved text, or the default when none is saved or it has no keys.
	/// `terminal` picks the terminal-mode side of "normal-terminal" keys.
	static func rows(_ area: Area, terminal: Bool = false) -> [Row] {
		var parsed = parse(SharedSettings.toolLayout[area.rawValue] ?? area.defaultText).rows
		if parsed.isEmpty { parsed = parse(area.defaultText).rows }
		return parsed.map { row in
			var row = row
			row.keys = row.keys.map { terminal ? ($0.terminal.first ?? $0) : $0 }
			return row
		}
	}

	/// Rows from text (blank lines skipped, at most 4), plus the tokens it couldn't read.
	static func parse(_ text: String) -> (rows: [Row], problems: [String]) {
		var problems: [String] = []
		// Invisible control characters (an Esc typed in terminal mode) would break the names they sit in.
		let text = String(String.UnicodeScalarView(text.unicodeScalars.filter {
			$0.properties.generalCategory != .control || $0 == "\n" || $0 == "\t" || $0 == "\r"
		}))
		// A \ ending a line carries the row on to the next line.
		var lines: [[String]] = []
		var continues = false
		for line in text.split(whereSeparator: \.isNewline) {
			var tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
			let joinsNext = tokens.last == "\\"
			if joinsNext { tokens.removeLast() }
			if continues, !lines.isEmpty { lines[lines.count - 1] += tokens } else { lines.append(tokens) }
			continues = joinsNext
		}
		var rows: [Row] = []
		for tokens in lines {
			var row = Row()
			for (index, token) in tokens.enumerated() {
				// "S:8" first on the line sets the row's gap.
				if index == 0, token.hasPrefix("S:"), let gap = Double(token.dropFirst(2)), gap >= 0 {
					row.gap = gap
					continue
				}
				// "normal-terminal": two keys in one place. A "-" first ("-", "-:2") is the hyphen key.
				if let hyphen = token.dropFirst().firstIndex(of: "-"), !token.hasPrefix(":"),
					 token.index(after: hyphen) < token.endIndex {
					let normal = String(token[..<hyphen]), terminal = String(token[token.index(after: hyphen)...])
					if var key = parseKey(normal), let other = parseKey(terminal) {
						key.terminal = [other]
						row.keys.append(key)
					} else {
						problems.append(token)
					}
				} else if let key = parseKey(token) {
					row.keys.append(key)
				} else {
					problems.append(token)
				}
			}
			if !row.keys.isEmpty { rows.append(row) }
		}
		if rows.count > 4 { problems.append("more than 4 rows (extra rows ignored)") }
		return (Array(rows.prefix(4)), problems)
	}

	/// One key from its token: "name:2" sets a weight; "name:." (or "name:") keeps the default 1,
	/// handy while trying widths; ":R" returns to the letters. A lone ":" is a character key ("::2").
	private static func parseKey(_ token: String) -> Key? {
		let typed: String
		let options: [Substring]
		if token.hasPrefix(":") {
			typed = ":"
			options = Array(token.dropFirst().split(separator: ":", omittingEmptySubsequences: false).dropFirst())
		} else {
			let parts = token.split(separator: ":", omittingEmptySubsequences: false)
			typed = String(parts[0])
			options = Array(parts.dropFirst())
		}
		var weight = 1.0, returns = false, widthOf: String?
		for option in options where option != "." && !option.isEmpty {
			if option.lowercased() == "r" {
				returns = true
			} else if option.lowercased() == "n" {
				// ":N" spells out the default: stay on this page.
				returns = false
			} else if let other = widthName(String(option)) {
				widthOf = other
			} else if let value = Double(option), value > 0 {
				weight = value
			} else {
				return nil
			}
		}
		guard let name = name(for: typed) else { return nil }
		return Key(name: name, weight: weight, returnsToLetters: returns, widthOf: widthOf)
	}

	/// Keys with a width of their own on the letters page, which ":name" can borrow.
	static let fixedWidthNames = ["abc", "123", "emoji", "format", "space", "longDot", "longExclamation", "return", "backspace"]

	/// The key a ":name" width option names: one of `fixedWidthNames` (or its start), "delete"
	/// meaning backspace. "123" is the 123 key, not a weight.
	private static func widthName(_ typed: String) -> String? {
		guard typed.count > 1 else { return nil }
		if typed.lowercased() == "delete" { return "backspace" }
		let lower = typed.lowercased()
		return fixedWidthNames.first { $0.lowercased() == lower } ?? fixedWidthNames.first { $0.lowercased().hasPrefix(lower) }
	}
}
