//
//  ScriptRunner.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Runs the user's format script with JavaScriptCore. The script body sees the
//  input as `$text` and returns the new text, like a Shortcuts "Run JavaScript" action.
//

import JavaScriptCore

nonisolated enum ScriptRunner {
	enum Failure: Error {
		case script(String)
		case notText
	}
	
	static func run(_ script: String, on text: String) -> Result<String, Failure> {
		guard let context = JSContext() else { return .failure(.script("JavaScriptCore unavailable")) }
		var error: String?
		context.exceptionHandler = { _, exception in error = exception?.toString() }
		context.setObject(text, forKeyedSubscript: "__input" as NSString)
		let value = context.evaluateScript("(function($text) {\n\(script)\n})(__input)")
		if let error { return .failure(.script(error)) }
		guard let value, value.isString, let result = value.toString() else { return .failure(.notText) }
		return .success(result)
	}
}

/// The format script lives in a file the user edits in Files (Runestone or any editor):
/// the app's own Documents/format.js, or one picked in the app. The keyboard reads it through
/// a bookmark when it can, else the copy the app saved when it last opened.
nonisolated enum FormatScript {
	/// The file's text, read through the app's bookmark. Nil when the file can't be reached.
	static func readFile() -> String? {
		guard let bookmark = SharedSettings.formatScriptBookmark else { return nil }
		var stale = false
		guard let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) else { return nil }
		let scoped = url.startAccessingSecurityScopedResource()
		defer { if scoped { url.stopAccessingSecurityScopedResource() } }
		var text: String?
		NSFileCoordinator().coordinate(readingItemAt: url, error: nil) { text = try? String(contentsOf: $0, encoding: .utf8) }
		return text
	}
}
