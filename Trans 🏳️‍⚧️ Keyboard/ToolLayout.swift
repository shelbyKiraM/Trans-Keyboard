//
//  ToolLayout.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The tools page and side panels as editable text: one line per key row, keys by name, each
//  optionally followed by ":weight" (its width relative to the others, default 1). Shared with
//  the app, which edits it; the keyboard turns names into keys (KeyboardLayout.toolKeys).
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

		/// The default. On the tools page, row 3's middle keys are about as wide as z…m and ↑
		/// sits over ↓ in the bottom row.
		var defaultText: String {
			switch self {
			case .toolsPage:
				"""
				cut copy paste format undo redo
				openApp textStyle devKeys autoPair sidePanels deleteForward
				123:1.34 lineStart wordStart wordEnd lineEnd up tab dismiss backspace:1.34
				abc:1.5 emoji space:2 left down right return:2.5
				"""
			case .leftPanel:
				"""
				openApp devKeys autoPair
				textStyle cut copy
				sidePanels dismiss tab
				paste format
				"""
			case .rightPanel:
				"""
				undo redo
				lineStart lineEnd
				up down
				left right
				"""
			}
		}
	}

	/// Every key name the layout understands. Any other single character types itself.
	static let names: [String] = [
		"left", "right", "up", "down", "lineStart", "lineEnd", "wordStart", "wordEnd", "deleteForward",
		"copy", "cut", "paste", "format", "undo", "redo", "openApp", "dismiss", "devKeys", "autoPair",
		"sidePanels", "textStyle", "abc", "123", "symbols", "tools", "emoji", "globe", "tab",
		"backspace", "space", "return", "gap",
	]

	struct Key: Equatable {
		let name: String
		let weight: Double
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
			for token in line.split(whereSeparator: \.isWhitespace).map(String.init) {
				// "name:2" sets a weight; a lone ":" is a character key.
				var name = token, weight = 1.0
				if token.count > 1, let colon = token.lastIndex(of: ":"), colon != token.startIndex {
					guard let value = Double(token[token.index(after: colon)...]), value > 0 else {
						problems.append(token); continue
					}
					name = String(token[..<colon])
					weight = value
				}
				guard names.contains(name) || name.count == 1 else { problems.append(token); continue }
				row.append(Key(name: name, weight: weight))
			}
			if !row.isEmpty { rows.append(row) }
		}
		if rows.count > 4 { problems.append("more than 4 rows (extra rows ignored)") }
		return (Array(rows.prefix(4)), problems)
	}
}
