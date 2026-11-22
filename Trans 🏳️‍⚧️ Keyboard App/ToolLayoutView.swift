//
//  ToolLayoutView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  Edits the tools page and side panels as text: one line per key row, keys by name, with
//  ":2" (or any number) to make a key wider than the others in its row and ":R" to go back
//  to the letters after a tap. The side panels' widths are set here too.
//

import SwiftUI

struct ToolLayoutView: View {
	@State private var texts: [ToolLayout.Area: String] = Dictionary(uniqueKeysWithValues:
		ToolLayout.Area.allCases.map { ($0, SharedSettings.toolLayout[$0.rawValue] ?? $0.defaultText) })
	@State private var leftWidth = SharedSettings.sidePanelWidth(right: false)
	@State private var rightWidth = SharedSettings.sidePanelWidth(right: true)

	var body: some View {
		Form {
			ForEach(ToolLayout.Area.allCases, id: \.self) { area in
				let problems = ToolLayout.parse(texts[area] ?? "").problems
				Section {
					PlainTextEditor(text: binding(area), monospaced: true, plain: true)
						.frame(height: 130)
					if !problems.isEmpty {
						Text("Skipped: " + problems.joined(separator: ", "))
							.font(.footnote).foregroundStyle(.red)
					}
					if area != .toolsPage {
						let right = area == .rightPanel
						let width = right ? $rightWidth : $leftWidth
						VStack(alignment: .leading) {
							// Design px: the keyboard is 1320 wide and a letter key 112.
							Text("Width: \(Int(width.wrappedValue)) (a letter key is 112)")
							Slider(value: width, in: 130...450, step: 10) { editing in
								guard !editing else { return }
								SharedSettings.setSidePanelWidth(width.wrappedValue, right: right)
								SharedSettings.postChange()
							}
						}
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
	static let help = "One line per key row, up to 4. Keys by name, a space apart, in any case; the first 2+ letters of a name do, the name listed first winning when several start that way (lo for longDot, te for textStyle, ter for terminal). name:2 makes a key twice as wide as a plain one in its row; name:. is the plain width. name:R goes back to ABC after a tap and combines with a width in either order (longDot:1.2:R); without it a key stays on the page (space too). name:otherKey makes a key as wide as that letters-page key (tab:123, deleteForward:delete; abc, 123, emoji, format, space, longDot, longExclamation, return, backspace/delete); the other keys share the rest. S:8 first on a line sets that row's gap. A \\ at a line's end continues the row on the next line. gap is empty space (gap:0.5 for half a key). longDot is the letters page's period, held for punctuation. longExclamation types ! and holds the same punctuation. colorPicker opens the color picker. terminal switches terminal mode (arrows send escape codes for shells like Blink's, and an esc key sits by the tools button); esc types Escape; ctrl makes the next letter a control key (ctrl then c is Ctrl-C; from the tools page it goes to ABC). Hold esc to leave terminal mode. normal-terminal puts two keys in one place, the second while terminal mode is on (textStyle:1.3-ctrl:1.5). Any other single character types itself and holds the same options as on the letter and 123 pages (/ offers \\). On the tools page, abc, 123, emoji, space, longDot, return, backspace and a bottom-row format keep their ABC page widths whatever the weight. Empty means the default; the tools page's default puts format where the tools key sits beside space."
}
