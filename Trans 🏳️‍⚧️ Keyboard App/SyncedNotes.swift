//
//  SyncedNotes.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  Free-form notes and todos in a text file. The app's own copy is Documents/notes.md; moved
//  to iCloud Drive (or picked there on another device), the same file syncs between devices.
//  iCloud key-value storage would need a paid developer team, so a file it is.
//

import SwiftUI
import UniformTypeIdentifiers

/// The notes file: the app's own, or one moved to or picked in Files, kept by a bookmark.
enum NotesFile {
	static let defaultURL = URL.documentsDirectory.appending(path: "notes.md")
	private static let bookmarkKey = "notesBookmark"

	/// The file in use.
	static var url: URL {
		if let bookmark = UserDefaults.standard.data(forKey: bookmarkKey) {
			var stale = false
			if let url = try? URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale) {
				if stale { use(url) }
				return url
			}
		}
		return defaultURL
	}

	static var isPicked: Bool { UserDefaults.standard.data(forKey: bookmarkKey) != nil }

	/// Where the file is, as Files shows it.
	static var location: String {
		isPicked
		? url.deletingLastPathComponent().lastPathComponent + " › " + url.lastPathComponent
		: "On My iPhone › Trans 🏳️‍⚧️ Keyboard › notes.md"
	}

	/// The app's own file always exists, so it can be moved to iCloud Drive.
	static func prepare() {
		if !FileManager.default.fileExists(atPath: defaultURL.path()) {
			try? "".write(to: defaultURL, atomically: true, encoding: .utf8)
		}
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
	}

	/// Uses this file from now on: one picked in Files, or where the app's own file was moved.
	static func use(_ picked: URL) {
		if let bookmark = accessing(picked, { try? $0.bookmarkData() }) {
			UserDefaults.standard.set(bookmark, forKey: bookmarkKey)
		}
	}

	/// Back to the app's own file.
	static func useDefault() {
		UserDefaults.standard.removeObject(forKey: bookmarkKey)
		prepare()
	}

	private static func accessing<T>(_ url: URL, _ body: (URL) -> T) -> T {
		let scoped = url.startAccessingSecurityScopedResource()
		defer { if scoped { url.stopAccessingSecurityScopedResource() } }
		return body(url)
	}
}

/// The notes field for the Advanced tab.
struct NotesSection: View {
	@State private var text = ""
	/// The file's text as last read or written, so a reload doesn't count as an edit.
	@State private var saved = ""
	@State private var location = NotesFile.location
	@State private var picking = false
	@State private var moving = false
	@State private var saveTask: Task<Void, Never>?
	@FocusState private var focused: Bool
	@Environment(\.scenePhase) private var scenePhase

	var body: some View {
		Section {
			TextEditor(text: $text)
				// A fixed height: a growing editor redrew its lines over each other while typing.
				.frame(height: 260)
				.focused($focused)
			LabeledContent("File", value: location)
			if !NotesFile.isPicked {
				Button("Move to iCloud Drive…") { save(); moving = true }
			}
			Button("Choose another file…") { save(); picking = true }
			if NotesFile.isPicked {
				Button("Use the app's own file") { save(); NotesFile.useDefault(); load() }
			}
		} header: {
			Text("Notes")
		} footer: {
			Text("Saved in a text file. Move it to iCloud Drive here, then on another device choose that same file, and both edit one synced file.")
		}
		.onAppear { NotesFile.prepare(); load() }
		// Edits from another device or an editor arrive while the app is away.
		.onChange(of: scenePhase) {
			if scenePhase == .active { load() } else { save() }
		}
		.onChange(of: text) {
			guard text != saved else { return }
			// Saved a moment after typing stops, not on every key.
			saveTask?.cancel()
			saveTask = Task {
				try? await Task.sleep(for: .seconds(1))
				if !Task.isCancelled { save() }
			}
		}
		.onChange(of: focused) { if !focused { save() } }
		.fileMover(isPresented: $moving, file: NotesFile.defaultURL) { result in
			if case .success(let url) = result { NotesFile.use(url); load() }
		}
		.fileImporter(isPresented: $picking, allowedContentTypes: [.plainText, .text]) { result in
			if case .success(let url) = result { NotesFile.use(url); load() }
		}
	}

	private func load() {
		saveTask?.cancel()
		location = NotesFile.location
		// Mid-edit, the field wins: its text is saved over the file soon anyway.
		guard !focused || text == saved, let read = NotesFile.read() else { return }
		saved = read
		text = read
	}

	private func save() {
		saveTask?.cancel()
		guard text != saved else { return }
		NotesFile.write(text)
		saved = text
	}
}
