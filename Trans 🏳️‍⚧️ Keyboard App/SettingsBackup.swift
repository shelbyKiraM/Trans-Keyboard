//
//  SettingsBackup.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  The format script's file in Files.
//

import Foundation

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
