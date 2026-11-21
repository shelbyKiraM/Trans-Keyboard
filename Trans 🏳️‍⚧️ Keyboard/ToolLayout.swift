//
//  ToolLayout.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The tools page and side panels as editable text: one line per key row, keys by name (any
//  case, or the first letters that name only one key), each optionally followed by ":weight"
//  (its width relative to the others, default 1) and ":R" (back to the letters after a tap), in
//  either order. Shared with the app, which edits it; the keyboard turns names into keys
//  (KeyboardLayout.toolKeys).
//

import Foundation

nonisolated enum ToolLayout {
	enum Area: String, CaseIterable {
		case toolsPage, leftPanel, rightPanel

		var title: String {
			switch self {
			case .toolsPage: "Tools page"
			case .leftPanel: "Left side panel"
			case .rightPanel: "Right side panel"
			}
		}

		/// The default: the layout tuned on the phone on 2026-11-14. The tools page's bottom row
		/// puts format where the letters page has its tools key (`SharedSettings.toolsKeySide`).
		var defaultText: String {
			switch self {
			case .toolsPage:
				"""
				format:2:R textStyle:2 copy:R paste:R openApp:1 devKeys:1 autoPair:2 sidePanels:2 colorPicker:1 dismiss:2.5

				tab:1.5 undo:R lineStart:1 wordStart up:3 wordEnd lineEnd redo:R deleteForward:1.4

				123:1.1 left:2 down:2 right:2 backspace:1

				\(SharedSettings.toolsKeySide == .right
					? "abc:1.7 emoji:.95 space:3 format:R longDot:1 return:2.8"
					: "abc:1.7 emoji:.95 format:R space:3 longDot:1 return:2.8")
				"""
			case .leftPanel:
				"""
				undo tab:1.2

				textStyle:1.2 ?

				format:1.2 !

				sidePanels:1.2 /
				"""
			case .rightPanel:
				"""
				wordStart wordEnd

				up down

				left right

				dismiss:1.5 redo
				"""
			}
		}
	}

	/// Every key name the layout understands. Any other single character types itself.
	static let names: [String] = [
		"left", "right", "up", "down", "lineStart", "lineEnd", "wordStart", "wordEnd", "deleteForward",
		"copy", "cut", "paste", "format", "undo", "redo", "openApp", "dismiss", "devKeys", "autoPair",
		"sidePanels", "textStyle", "abc", "123", "symbols", "tools", "emoji", "globe", "tab",
		"backspace", "space", "return", "gap", "longDot", "colorPicker", "terminal", "esc", "ctrl",
	]

	struct Key: Equatable {
		let name: String
		let weight: Double
		/// ":R": the keyboard goes back to the letters after the key is tapped.
		var returnsToLetters = false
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
	static func rows(_ area: Area) -> [[Key]] {
		let parsed = parse(SharedSettings.toolLayout[area.rawValue] ?? area.defaultText).rows
		return parsed.isEmpty ? parse(area.defaultText).rows : parsed
	}

	/// Rows from text (blank lines skipped, at most 4), plus the tokens it couldn't read.
	static func parse(_ text: String) -> (rows: [[Key]], problems: [String]) {
		var rows: [[Key]] = []
		var problems: [String] = []
		for line in text.split(whereSeparator: \.isNewline) {
			var row: [Key] = []
			tokens: for token in line.split(whereSeparator: \.isWhitespace).map(String.init) {
				// "name:2" sets a weight; "name:." (or "name:") keeps the default 1, handy while
				// trying widths; ":R" returns to the letters. A lone ":" is a character key ("::2").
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
				var weight = 1.0, returns = false
				for option in options where option != "." && !option.isEmpty {
					if option.lowercased() == "r" {
						returns = true
					} else if let value = Double(option), value > 0 {
						weight = value
					} else {
						problems.append(token)
						continue tokens
					}
				}
				guard let name = name(for: typed) else { problems.append(token); continue }
				row.append(Key(name: name, weight: weight, returnsToLetters: returns))
			}
			if !row.isEmpty { rows.append(row) }
		}
		if rows.count > 4 { problems.append("more than 4 rows (extra rows ignored)") }
		return (Array(rows.prefix(4)), problems)
	}
}
