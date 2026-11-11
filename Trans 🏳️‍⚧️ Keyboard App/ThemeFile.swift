//
//  ThemeFile.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A theme as a JSON file to share, edit and import. Colors are hex codes ("#1e1e2e", or
//  "#1e1e2e88" with alpha); fields left out keep their defaults.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

struct ThemeFile: Transferable {
	let theme: KeyboardTheme

	/// The theme's name as a file name, or "Trans Keyboard Theme.json".
	static func fileName(_ theme: KeyboardTheme) -> String {
		let name = (theme.name ?? "").replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
		return (name.isEmpty ? "Trans Keyboard Theme" : name) + ".json"
	}

	static func text(_ theme: KeyboardTheme) -> String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return (try? encoder.encode(theme)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
	}

	/// The theme in a file's text, or why it isn't one. Fields it leaves out take the defaults.
	static func theme(from text: String) -> Result<KeyboardTheme, Error> {
		Result {
			let given = try JSONSerialization.jsonObject(with: Data(text.utf8))
			guard let given = given as? [String: Any] else {
				throw CocoaError(.fileReadCorruptFile, userInfo: [NSLocalizedDescriptionKey: "A theme file is one JSON object."])
			}
			let defaults = try JSONSerialization.jsonObject(with: JSONEncoder().encode(KeyboardTheme())) as? [String: Any] ?? [:]
			let merged = defaults.merging(given) { _, new in new }
			return try JSONDecoder().decode(KeyboardTheme.self, from: JSONSerialization.data(withJSONObject: merged))
		}
	}

	static var transferRepresentation: some TransferRepresentation {
		FileRepresentation(exportedContentType: .json) { file in
			let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName(file.theme))
			try Data(text(file.theme).utf8).write(to: url)
			return SentTransferredFile(url)
		}
	}
}

/// Ready-made themes, by appearance. Flat keys in each palette's own colors.
enum ThemePresets {
	static let dark: [KeyboardTheme] = [
		preset("shelbyKiraM", letter: "#11111b", special: "#1e1e2f", tool: "#141526", label: "#cdd6f4",
					 trail: "#9370db", accent: "#9370db", border: "#6b48b3", specialBorder: "#cba6f794",
					 specialBorderWidth: 1.5, trailWidth: 9),
		preset("Catppuccin Mocha", letter: "#313244", special: "#45475a", tool: "#181825", label: "#cdd6f4",
					 trail: "#cba6f7", accent: "#cba6f7", border: "#45475a", specialBorder: "#585b70"),
		preset("Dracula", letter: "#282a36", special: "#44475a", tool: "#21222c", label: "#f8f8f2",
					 trail: "#ff79c6", accent: "#bd93f9", border: "#6272a4", specialBorder: "#6272a4"),
		preset("Dracula Pro", letter: "#22212c", special: "#454158", tool: "#17161d", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#7970a9", specialBorder: "#7970a9"),
		preset("Dracula Buffy", letter: "#2a212c", special: "#544158", tool: "#1d161e", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#9f70a9", specialBorder: "#9f70a9"),
		preset("Tomorrow Night Eighties", letter: "#393939", special: "#515151", tool: "#2d2d2d", label: "#cccccc",
					 trail: "#cc99cc", accent: "#6699cc", border: "#515151", specialBorder: "#999999"),
	]

	static let light: [KeyboardTheme] = [
		preset("Catppuccin Latte", letter: "#eff1f5", special: "#ccd0da", tool: "#dce0e8", label: "#4c4f69",
					 trail: "#8839ef", accent: "#8839ef", border: "#bcc0cc", specialBorder: "#acb0be"),
		preset("Dracula Alucard", letter: "#f5f5f5", special: "#cfcfde", tool: "#e6e6ee", label: "#1f1f1f",
					 trail: "#a3144d", accent: "#644ac9", border: "#635d9766", specialBorder: "#635d97"),
		preset("Tomorrow", letter: "#ffffff", special: "#d6d6d6", tool: "#efefef", label: "#4d4d4c",
					 trail: "#8959a8", accent: "#4271ae", border: "#d6d6d6", specialBorder: "#8e908c"),
	]

	private static func preset(_ name: String, letter: String, special: String, tool: String, label: String,
														 trail: String, accent: String, border: String, specialBorder: String,
														 specialBorderWidth: Double? = nil, trailWidth: Double? = nil) -> KeyboardTheme {
		var theme = KeyboardTheme()
		theme.name = name
		theme.glass = .flat
		theme.letterKey = .init(hex: letter)
		theme.specialKey = .init(hex: special)
		theme.toolKey = .init(hex: tool)
		theme.label = .init(hex: label)
		theme.trail = .init(hex: trail)
		theme.accent = .init(hex: accent)
		theme.border = .init(hex: border)
		theme.specialBorder = .init(hex: specialBorder)
		theme.specialBorderWidth = specialBorderWidth
		theme.trailWidth = trailWidth
		return theme
	}

	/// `preset` applied over `theme`: its colors and look, keeping the key size and tools icon.
	static func applying(_ preset: KeyboardTheme, to theme: KeyboardTheme) -> KeyboardTheme {
		var result = preset
		result.keySize = theme.keySize
		result.toolsIcon = theme.toolsIcon
		result.trailWidth = preset.trailWidth ?? theme.trailWidth
		return result
	}
}
