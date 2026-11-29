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

	/// The file's text. The tools icon stays out: it's the keyboard's, not the theme's.
	static func text(_ theme: KeyboardTheme) -> String {
		var theme = theme
		theme.toolsIcon = nil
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
		// The user's own, copied from the phone on 2026-11-29.
		file(##"{"name":"shelbyKiraM","glass":"flat","letterKey":"#090911","specialKey":"#141526","popup":"#141526","label":"#cdd6f4","trail":"#9370db","accent":"#6b48b3","border":"#6b48b3","specialBorder":"#6b48b3","borderWidth":1,"specialBorderWidth":1.5,"toolBorderWidth":1,"trailWidth":9}"##),
		preset("Catppuccin Mocha", letter: "#313244", special: "#45475a", tool: "#181825", label: "#cdd6f4",
					 trail: "#cba6f7", accent: "#cba6f7", border: "#45475a", specialBorder: "#585b70"),
		preset("Dracula", letter: "#282a36", special: "#44475a", tool: "#21222c", label: "#f8f8f2",
					 trail: "#ff79c6", accent: "#bd93f9", border: "#6272a4", specialBorder: "#6272a4"),
		// Dracula PRO: background, selection, dim black, comment, from its palette.md.
		preset("Dracula Pro", letter: "#22212c", special: "#454158", tool: "#1b1a23", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#7970a9", specialBorder: "#7970a9"),
		preset("Dracula Pro Blade", letter: "#212c2a", special: "#415854", tool: "#1a2322", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#70a99f", specialBorder: "#70a99f"),
		preset("Dracula Pro Buffy", letter: "#2a212c", special: "#544158", tool: "#221a23", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#9f70a9", specialBorder: "#9f70a9"),
		preset("Dracula Pro Lincoln", letter: "#2c2a21", special: "#585441", tool: "#23221a", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#a99f70", specialBorder: "#a99f70"),
		preset("Dracula Pro Morbius", letter: "#2c2122", special: "#584145", tool: "#231a1b", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#a97079", specialBorder: "#a97079"),
		preset("Dracula Pro Van Helsing", letter: "#0b0d0f", special: "#414d58", tool: "#090a0c", label: "#f8f8f2",
					 trail: "#ff80bf", accent: "#9580ff", border: "#708ca9", specialBorder: "#708ca9"),
		preset("Dracula Pro Nosferatu", letter: "#17191b", special: "#2e3236", tool: "#191c1e", label: "#d2d0cb",
					 trail: "#ee9440", accent: "#b3a6bc", border: "#9ea4ac", specialBorder: "#9ea4ac"),
		preset("Tomorrow Night Eighties", letter: "#393939", special: "#515151", tool: "#2d2d2d", label: "#cccccc",
					 trail: "#cc99cc", accent: "#6699cc", border: "#515151", specialBorder: "#999999"),
	]

	static let light: [KeyboardTheme] = [
		file(##"{"name":"shelbyKiraM Light","glass":"flat","letterKey":"#eff1f5","specialKey":"#ccd0da","toolKey":"#dce0e8","label":"#4c4f69","trail":"#8839ef","accent":"#8839ef","border":"#cba6f7","specialBorder":"#cba6f7","borderWidth":1.5,"specialBorderWidth":2,"trailWidth":9}"##),
		preset("Catppuccin Latte", letter: "#eff1f5", special: "#ccd0da", tool: "#dce0e8", label: "#4c4f69",
					 trail: "#8839ef", accent: "#8839ef", border: "#bcc0cc", specialBorder: "#acb0be"),
		preset("Dracula Pro Alucard", letter: "#f5f5f5", special: "#cfcfde", tool: "#ffffff", label: "#1f1f1f",
					 trail: "#a3144d", accent: "#644ac9", border: "#635d9766", specialBorder: "#635d97"),
		preset("Tomorrow", letter: "#ffffff", special: "#d6d6d6", tool: "#efefef", label: "#4d4d4c",
					 trail: "#8959a8", accent: "#4271ae", border: "#d6d6d6", specialBorder: "#8e908c"),
	]

	/// A preset written as a theme file's JSON, for themes using fields `preset` doesn't take.
	private static func file(_ json: String) -> KeyboardTheme {
		(try? ThemeFile.theme(from: json).get()) ?? KeyboardTheme()
	}

	private static func preset(_ name: String, letter: String, special: String, tool: String, label: String,
														 trail: String, accent: String, border: String, specialBorder: String,
														 borderWidth: Double? = nil, specialBorderWidth: Double? = nil,
															 trailWidth: Double? = nil) -> KeyboardTheme {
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
		theme.borderWidth = borderWidth
		theme.specialBorderWidth = specialBorderWidth
		theme.trailWidth = trailWidth
		return theme
	}

	/// Imported theme files, saved in the App Group and listed after the presets of their kind.
	/// Importing one with the same name replaces it.
	static func addImported(_ theme: KeyboardTheme) {
		var themes = SharedSettings.importedThemes
		themes.removeAll { $0.name == theme.name }
		var saved = theme
		saved.toolsIcon = nil
		saved.keySize = nil
		themes.append(saved)
		SharedSettings.importedThemes = themes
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

extension KeyboardTheme {
	/// A light theme has dark labels: their luminance (Rec. 709) is under half.
	var isLight: Bool {
		guard let label else { return false }
		return 0.2126 * label.red + 0.7152 * label.green + 0.0722 * label.blue < 0.5
	}
}
