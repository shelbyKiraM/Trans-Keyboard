//
//  ToolLayoutView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  Edits the tools page and side panels as text: one line per key row, keys by name, with
//  ":2" (or any number) to make a key wider than the others in its row.
//

import SwiftUI

struct ToolLayoutView: View {
	@State private var texts: [ToolLayout.Area: String] = Dictionary(uniqueKeysWithValues:
		ToolLayout.Area.allCases.map { ($0, SharedSettings.toolLayout[$0.rawValue] ?? $0.defaultText) })

	var body: some View {
		Form {
			ForEach(ToolLayout.Area.allCases, id: \.self) { area in
				let problems = ToolLayout.parse(texts[area] ?? "").problems
				Section {
					TextEditor(text: binding(area))
						.font(.system(.footnote, design: .monospaced))
						.autocorrectionDisabled()
						.textInputAutocapitalization(.never)
						.frame(minHeight: 110)
					if !problems.isEmpty {
						Text("Skipped: " + problems.joined(separator: ", "))
							.font(.footnote).foregroundStyle(.red)
					}
					Button("Reset to default") { texts[area] = area.defaultText }
						.disabled(texts[area] == area.defaultText)
				} header: {
					Text(area.title)
				}
			}
			Section("Key names") {
				Text(ToolLayout.names.joined(separator: " "))
					.font(.system(.footnote, design: .monospaced))
					.textSelection(.enabled)
			}
		}
		.navigationTitle("Tools layout")
	}

	private func binding(_ area: ToolLayout.Area) -> Binding<String> {
		Binding {
			texts[area] ?? ""
		} set: { text in
			texts[area] = text
			var saved = SharedSettings.toolLayout
			saved[area.rawValue] = text == area.defaultText ? nil : text
			SharedSettings.toolLayout = saved
			SharedSettings.postChange()
		}
	}
}

extension ToolLayout {
	/// How the layout text works, shown under the editor's link.
	static let help = "One line per key row, up to 4. Keys by name, a space apart; name:2 makes a key twice as wide as a plain one in its row; name:. is the plain width. gap is empty space (gap:0.5 for half a key). longDot is the letters page's period, held for punctuation. Any other single character types itself. Empty means the default."
}
