//
//  SettingsBackup.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  The format script's file in Files, and one backup document with every setting, the
//  learned data and the script.
//

import Foundation
import JavaScriptCore
import SwiftUI
import UniformTypeIdentifiers

/// The format script's file: the app's Documents/format.js (On My iPhone › Trans 🏳️‍⚧️ Keyboard
/// in Files), or a file the user picked, in iCloud Drive for example.
enum ScriptFile {
	static let defaultURL = URL.documentsDirectory.appending(path: "format.js")

	static var bundled: String {
		Bundle.main.url(forResource: "format", withExtension: "js")
			.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "return $text"
	}

	/// The file in use.
	static var url: URL {
		if SharedSettings.formatScriptPicked, let bookmark = SharedSettings.formatScriptBookmark {
			var stale = false
			if let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) {
				if stale { saveBookmark(for: url) }
				return url
			}
		}
		return defaultURL
	}

	/// The folder to open in Files.
	static var folderLink: URL? {
		URL(string: "shareddocuments://" + url.deletingLastPathComponent().path(percentEncoded: true))
	}

	/// Where the file is, as Files shows it.
	static var location: String {
		SharedSettings.formatScriptPicked
		? url.deletingLastPathComponent().lastPathComponent + " › " + url.lastPathComponent
		: "On My iPhone › Trans 🏳️‍⚧️ Keyboard › format.js"
	}

	/// On launch: the app's own file exists (with the bundled script the first time), and the
	/// keyboard has a bookmark to the file in use.
	static func prepare() {
		if !FileManager.default.fileExists(atPath: defaultURL.path()) {
			try? bundled.write(to: defaultURL, atomically: true, encoding: .utf8)
		}
		if !SharedSettings.formatScriptPicked { saveBookmark(for: defaultURL) }
	}

	static func read() -> String? {
		accessing(url) { url in
			var text: String?
			NSFileCoordinator().coordinate(readingItemAt: url, error: nil) { text = try? String(contentsOf: $0, encoding: .utf8) }
			return text
		}
	}

	static func write(_ text: String) {
		accessing(url) { url in
			NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: nil) {
				try? text.write(to: $0, atomically: true, encoding: .utf8)
			}
		}
		_ = sync()
	}

	/// Uses a file picked in Files from now on.
	static func pick(_ picked: URL) {
		SharedSettings.formatScriptPicked = true
		saveBookmark(for: picked)
		_ = sync()
	}

	/// Back to the app's own file.
	static func useDefault() {
		SharedSettings.formatScriptPicked = false
		prepare()
		_ = sync()
	}

	/// Saves the file's text as the keyboard's fallback copy and tells the keyboard. Returns the text.
	static func sync() -> String {
		let text = read() ?? SharedSettings.formatScript ?? bundled
		if text != SharedSettings.formatScript {
			SharedSettings.formatScript = text
			SharedSettings.postChange()
		}
		return text
	}

	private static func saveBookmark(for url: URL) {
		if let bookmark = accessing(url, { try? $0.bookmarkData() }) {
			SharedSettings.formatScriptBookmark = bookmark
		}
	}

	private static func accessing<T>(_ url: URL, _ body: (URL) -> T) -> T {
		let scoped = url.startAccessingSecurityScopedResource()
		defer { if scoped { url.stopAccessingSecurityScopedResource() } }
		return body(url)
	}
}

/// Settings from the app's switches and pickers, for the backup.
nonisolated struct AppSettings: Codable {
	var theme = KeyboardTheme()
	var lightTheme: KeyboardTheme?
	var importedThemes: [KeyboardTheme] = []
	var autoTheme = true
	var doubleSpacePeriod = true
	var autoPair = true
	var devRow = false
	var sidePanelsInPortrait = false
	var skinTone = 0
	var customEmoji: [String: [String]] = [:]
	var toolLayout: [String: String] = [:]
	var dictionaryLanguage = "en_AU"
	var shareDestinations: [ShareDestination] = []

	init() {}

	static func load() -> AppSettings {
		var settings = AppSettings()
		settings.theme = KeyboardTheme.load()
		settings.lightTheme = KeyboardTheme.loadLight()
		settings.importedThemes = SharedSettings.importedThemes
		settings.autoTheme = SharedSettings.autoTheme
		settings.doubleSpacePeriod = SharedSettings.doubleSpacePeriod
		settings.autoPair = SharedSettings.autoPair
		settings.devRow = SharedSettings.devRow
		settings.sidePanelsInPortrait = SharedSettings.sidePanelsInPortrait
		settings.skinTone = SharedSettings.skinTone
		settings.customEmoji = SharedSettings.customEmoji
		settings.toolLayout = SharedSettings.toolLayout
		settings.dictionaryLanguage = SharedSettings.dictionaryLanguage
		settings.shareDestinations = SharedSettings.shareDestinations
		return settings
	}

	func save() {
		theme.save()
		lightTheme?.saveLight()
		SharedSettings.importedThemes = importedThemes
		SharedSettings.autoTheme = autoTheme
		SharedSettings.doubleSpacePeriod = doubleSpacePeriod
		SharedSettings.autoPair = autoPair
		SharedSettings.devRow = devRow
		SharedSettings.sidePanelsInPortrait = sidePanelsInPortrait
		SharedSettings.skinTone = skinTone
		SharedSettings.customEmoji = customEmoji
		SharedSettings.toolLayout = toolLayout
		SharedSettings.dictionaryLanguage = dictionaryLanguage
		SharedSettings.shareDestinations = shareDestinations
	}

	/// A backup missing a setting keeps the one in use.
	init(from decoder: Decoder) throws {
		self = Self.load()
		let container = try decoder.container(keyedBy: CodingKeys.self)
		theme = try container.decodeIfPresent(KeyboardTheme.self, forKey: .theme) ?? theme
		lightTheme = try container.decodeIfPresent(KeyboardTheme.self, forKey: .lightTheme) ?? lightTheme
		importedThemes = try container.decodeIfPresent([KeyboardTheme].self, forKey: .importedThemes) ?? importedThemes
		autoTheme = try container.decodeIfPresent(Bool.self, forKey: .autoTheme) ?? autoTheme
		doubleSpacePeriod = try container.decodeIfPresent(Bool.self, forKey: .doubleSpacePeriod) ?? doubleSpacePeriod
		autoPair = try container.decodeIfPresent(Bool.self, forKey: .autoPair) ?? autoPair
		devRow = try container.decodeIfPresent(Bool.self, forKey: .devRow) ?? devRow
		sidePanelsInPortrait = try container.decodeIfPresent(Bool.self, forKey: .sidePanelsInPortrait) ?? sidePanelsInPortrait
		skinTone = try container.decodeIfPresent(Int.self, forKey: .skinTone) ?? skinTone
		customEmoji = try container.decodeIfPresent([String: [String]].self, forKey: .customEmoji) ?? customEmoji
		toolLayout = try container.decodeIfPresent([String: String].self, forKey: .toolLayout) ?? toolLayout
		dictionaryLanguage = try container.decodeIfPresent(String.self, forKey: .dictionaryLanguage) ?? dictionaryLanguage
		shareDestinations = try container.decodeIfPresent([ShareDestination].self, forKey: .shareDestinations) ?? shareDestinations
	}
}

/// Everything in one document: `settings`, the learned data parts, and the format script as
/// `transformScript: ()=>{ … }`, so the script reads as code rather than an escaped string.
/// That makes it JavaScript rather than strict JSON; imports are read with JavaScriptCore.
enum SettingsBackup {
	struct Failure: LocalizedError {
		let errorDescription: String?
	}

	static func text(learned: LearnedData, settings: AppSettings = .load(), script: String) -> String {
		let encoder = JSONEncoder()
		guard let learnedData = try? encoder.encode(learned), let settingsData = try? encoder.encode(settings),
					var object = try? JSONSerialization.jsonObject(with: learnedData) as? [String: Any] else { return "{}" }
		object["settings"] = try? JSONSerialization.jsonObject(with: settingsData)
		let json = (try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]))
			.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
		// Into the closing brace: the script as an arrow function's body, unindented.
		return String(json.dropLast(2)) + ",\n  \"transformScript\": ()=>{\n" + script + "\n}\n}\n"
	}

	/// Whether pasted text is a whole backup rather than one learned-data part.
	static func isBackup(_ text: String) -> Bool {
		text.contains("transformScript") || text.contains("\"settings\"")
	}

	/// Saves whatever the backup has: settings, learned data, script. Throws when it doesn't read.
	static func apply(_ text: String) throws {
		guard let context = JSContext() else { throw Failure(errorDescription: "JavaScriptCore unavailable") }
		var error: String?
		context.exceptionHandler = { _, exception in error = exception?.toString() }
		context.setObject(text, forKeyedSubscript: "__text" as NSString)
		let result = context.evaluateScript("""
			(function() {
				const backup = eval('(' + __text + '\\n)');
				const script = backup.transformScript;
				delete backup.transformScript;
				return JSON.stringify({ data: backup, script: typeof script === 'function' ? script.toString() : script ?? null });
			})()
			""")
		if let error { throw Failure(errorDescription: error) }
		guard let json = result?.toString(),
					let parsed = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
					let data = parsed["data"] as? [String: Any] else { throw Failure(errorDescription: "Not a settings backup") }
		if let settings = data["settings"] {
			let settingsData = try JSONSerialization.data(withJSONObject: settings)
			try JSONDecoder().decode(AppSettings.self, from: settingsData).save()
		}
		if data["learnedWords"] != nil {
			let learnedData = try JSONSerialization.data(withJSONObject: data)
			try LearnedData(json: String(decoding: learnedData, as: UTF8.self)).save()
		}
		if let script = parsed["script"] as? String { ScriptFile.write(body(of: script)) }
		SharedSettings.postChange()
	}

	/// "()=>{\n…\n}" → "…". Plain strings stay as they are.
	private static func body(of script: String) -> String {
		guard script.range(of: #"^\s*(\([^)]*\)\s*=>|function\s*\w*\s*\([^)]*\))\s*\{"#, options: .regularExpression) != nil,
					let open = script.firstIndex(of: "{"), let close = script.lastIndex(of: "}") else { return script }
		var body = script[script.index(after: open)..<close]
		if body.hasPrefix("\n") { body = body.dropFirst() }
		if body.hasSuffix("\n") { body = body.dropLast() }
		return String(body)
	}
}

/// The backup as a file to share or save.
struct BackupFile: Transferable {
	let parts: [LearnedData.Part: String]

	static var transferRepresentation: some TransferRepresentation {
		FileRepresentation(exportedContentType: .json) { file in
			let url = FileManager.default.temporaryDirectory.appendingPathComponent("Trans Keyboard.json")
			let learned = try LearnedData(parts: file.parts)
			// The export runs off the main actor; the script and settings are read on it.
			let text = await SettingsBackup.text(learned: learned, script: ScriptFile.sync())
			try Data(text.utf8).write(to: url)
			return SentTransferredFile(url)
		}
	}
}
