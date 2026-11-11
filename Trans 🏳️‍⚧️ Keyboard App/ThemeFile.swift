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

	static let name = "Trans Keyboard Theme.json"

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
			let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
			try Data(text(file.theme).utf8).write(to: url)
			return SentTransferredFile(url)
		}
	}
}
