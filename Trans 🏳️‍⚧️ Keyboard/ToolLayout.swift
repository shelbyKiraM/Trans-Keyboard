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

		/// The default: the layout tuned on the phone on 2026-11-14.
		var defaultText: String {
			switch self {
			case .toolsPage:
				"""
				format:2 textStyle:2 copy:1 paste:1 openApp:1 devKeys:1 autoPair:2 sidePanels:2 dismiss:2.5

				tab:1.5 undo:1 lineStart:1 wordStart up:3 wordEnd lineEnd redo deleteForward:1.4

				123:1.1 left:2 down:2 right:2 backspace:1

				abc:1.7 emoji:.95 format space:3 .:1 return:2.8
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
		"backspace", "space", "return", "gap", "longDot",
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
				// "name:2" sets a weight; "name:." (or "name:") keeps the default 1, handy while
				// trying widths. A lone ":" is a character key.
				var name = token, weight = 1.0
				if token.count > 1, let colon = token.lastIndex(of: ":"), colon != token.startIndex {
					let given = token[token.index(after: colon)...]
					if given != "." && !given.isEmpty {
						guard let value = Double(given), value > 0 else { problems.append(token); continue }
						weight = value
					}
					name = String(token[..<colon])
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
