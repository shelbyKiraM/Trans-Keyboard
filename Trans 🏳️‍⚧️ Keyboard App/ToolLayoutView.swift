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
	@State private var showsHelp = false
	/// The area whose Reset button was tapped, waiting for confirmation.
	@State private var resetting: ToolLayout.Area?
	/// The key name just copied, shown in a notice for a moment.
	@State private var copied: String?

	var body: some View {
		Form {
			if showsHelp {
				Section("How it works") {
					ForEach(ToolLayout.help, id: \.self) { line in
						Text(line).font(.footnote)
					}
				}
			}
			ForEach(ToolLayout.Area.allCases, id: \.self) { area in
				let problems = ToolLayout.parse(texts[area] ?? "").problems
				Section {
					PlainTextEditor(text: binding(area), monospaced: true, plain: true)
						.frame(height: 130)
					if !problems.isEmpty {
						Text("Skipped: " + problems.joined(separator: ", "))
							.font(.footnote).foregroundStyle(.red)
					}
					if area == .topRow {
						Text("Only the first line is used. Shown above the top letter row on every page while Typing › Top tool row is on.")
							.font(.footnote).foregroundStyle(.secondary)
					}
					if area == .leftPanel || area == .rightPanel {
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
					Button("Reset to default") { resetting = area }
						.disabled(texts[area] == area.defaultText)
				} header: {
					Text(area.title)
				}
			}
			Section {
				FlowLayout(spacing: 6) {
					ForEach(ToolLayout.names, id: \.self) { name in
						Button(name) { copy(name) }
							.font(.system(.footnote, design: .monospaced))
							.buttonStyle(.bordered)
							.buttonBorderShape(.capsule)
							.controlSize(.small)
					}
				}
			} header: {
				Text("Key names")
			} footer: {
				Text("Tap a name to copy it.")
			}
		}
		.navigationTitle("Tools layout")
		.confirmationDialog("Reset \(resetting?.title ?? "") to the default?", isPresented: Binding {
			resetting != nil
		} set: { if !$0 { resetting = nil } }, titleVisibility: .visible) {
			Button("Reset", role: .destructive) {
				if let resetting { texts[resetting] = resetting.defaultText }
			}
		} message: {
			Text("Your layout for it is replaced.")
		}
		.toolbar {
			ToolbarItem(placement: .topBarTrailing) {
				Button {
					withAnimation { showsHelp.toggle() }
				} label: {
					Image(systemName: showsHelp ? "questionmark.circle.fill" : "questionmark.circle")
				}
				.accessibilityLabel(showsHelp ? "Hide help" : "Show help")
			}
		}
		.overlay(alignment: .top) {
			if let copied {
				Label("Copied \(copied)", systemImage: "doc.on.doc")
					.font(.footnote.weight(.semibold))
					.padding(.horizontal, 14).padding(.vertical, 8)
					.glassEffect()
					.padding(.top, 8)
					.transition(.move(edge: .top).combined(with: .opacity))
			}
		}
	}

	private func copy(_ name: String) {
		UIPasteboard.general.string = name
		UINotificationFeedbackGenerator().notificationOccurred(.success)
		withAnimation { copied = name }
		Task {
			try? await Task.sleep(for: .seconds(1.5))
			if copied == name { withAnimation { copied = nil } }
		}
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
	/// How the layout text works: the (?) button shows it at the top of the page.
	static let help = [
		"One line is one key row. 4 rows max.",
		"Keys: names with spaces between. Any case. The first 2+ letters work (lo = longDot, te = textStyle, ter = terminal).",
		"name:2 = twice the plain width. name:. = plain width.",
		"name:R = back to ABC after a tap. Without :R the key stays on the page (space too). Options go in any order: longDot:1.2:R.",
		"name:otherKey = the width of that ABC-page key (tab:123, deleteForward:delete). Other keys share the rest. Width keys: abc, 123, emoji, format, space, longDot, longExclamation, return, backspace (or delete).",
		"normal-terminal = two keys in one place. The second shows in terminal mode (textStyle:1.3-ctrl:1.5).",
		"S:8 first on a line = a gap of 8 between that row's keys.",
		"\\ at a line's end = the row continues on the next line.",
		"gap = empty space (gap:0.5 = half a key).",
		"longDot = the ABC page's period. Hold for punctuation.",
		"longExclamation = types !. Hold for the same punctuation.",
		"A single character types itself. Hold for its ABC and 123 options (/ offers \\).",
		"colorPicker opens the color picker.",
		"terminal = terminal mode on or off. Arrows send escape codes (for shells like Blink). An esc key shows by the tools button. Hold esc to turn terminal mode off.",
		"esc types Escape. ctrl makes the next letter a control key (ctrl, c = Ctrl-C). From the tools page, ctrl goes to ABC.",
		"Tools page: abc, 123, emoji, space, longDot, return, backspace and a bottom-row format keep their ABC widths. Their weights do nothing.",
		"Empty = the default. The default puts format where the tools key is, beside space.",
	]
}

/// Lays its views out left to right, wrapping to a new line when one is full.
struct FlowLayout: Layout {
	var spacing: CGFloat = 8

	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
		let frames = place(subviews, width: proposal.width ?? .infinity)
		return CGSize(width: proposal.width ?? frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
	}

	func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
		for (subview, frame) in zip(subviews, place(subviews, width: bounds.width)) {
			subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
		}
	}

	private func place(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
		var frames: [CGRect] = []
		var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0
		for subview in subviews {
			let size = subview.sizeThatFits(.unspecified)
			if x > 0 && x + size.width > width {
				x = 0
				y += lineHeight + spacing
				lineHeight = 0
			}
			frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
			x += size.width + spacing
			lineHeight = max(lineHeight, size.height)
		}
		return frames
	}
}
