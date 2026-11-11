//
//  ScriptRunner.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Runs the user's format script with JavaScriptCore. The script body sees the
//  input as `$text` and returns the new text, like a Shortcuts "Run JavaScript" action, or
//  defines `format(text)` and the runner calls it.
//  `expandURL(url)` returns where a short link leads ("https://lnkd.in/p/…" → the real page).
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
		let expand: @convention(block) (String) -> String = { expandURL($0) }
		context.setObject(expand, forKeyedSubscript: "expandURL" as NSString)
		// A script that never returns, like one shared with BetterTouchTool (which can't take a
		// top-level return), gets its format(text) function called instead.
		let value = context.evaluateScript("""
			(function($text) {
			\(script)
			;return typeof format == 'function' ? format($text) : undefined
			})(__input)
			""")
		if let error { return .failure(.script(error)) }
		guard let value, value.isString, let result = value.toString() else { return .failure(.notText) }
		return .success(result)
	}
	
	/// Where a short link leads: the URL after its redirects, or, for a link that stops on an
	/// "you're leaving" page (lnkd.in), the link that page points to. The link itself on any
	/// failure. Blocks up to a few seconds; the keyboard needs Full Access to reach the network.
	static func expandURL(_ link: String) -> String {
		guard let url = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)),
					url.scheme?.hasPrefix("http") == true else { return link }
		var request = URLRequest(url: url, timeoutInterval: 5)
		request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148",
										 forHTTPHeaderField: "User-Agent")
		var final: URL?
		var page: String?
		let done = DispatchSemaphore(value: 0)
		URLSession.shared.dataTask(with: request) { data, response, _ in
			final = response?.url
			page = data.flatMap { String(data: $0.prefix(200_000), encoding: .utf8) }
			done.signal()
		}.resume()
		guard done.wait(timeout: .now() + 6) == .success, let final else { return link }
		if final.host() != url.host() { return final.absoluteString }
		// Interstitial pages: LinkedIn's external link, or a meta refresh.
		for pattern in [#"data-tracking-control-name="external_url_click"[^>]*?href="([^"]+)""#,
										#"href="([^"]+)"[^>]*?data-tracking-control-name="external_url_click""#,
										#"http-equiv="refresh"[^>]*?url=([^"'>]+)"#] {
			if let page, let match = page.firstMatch(of: try! Regex(pattern).ignoresCase()),
				 let found = match.output[1].substring {
				return String(found).replacingOccurrences(of: "&amp;", with: "&")
			}
		}
		return final.absoluteString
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
