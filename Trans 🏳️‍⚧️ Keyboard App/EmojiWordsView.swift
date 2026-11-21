//
//  EmojiWordsView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  The words that suggest emoji: your own, which come first, and the built-in ones.
//

import SwiftUI

struct EmojiWordsView: View {
	@State private var custom = SharedSettings.customEmoji
	@State private var newWord = ""
	@State private var newEmoji = ""
	@State private var query = ""
	@FocusState private var focus: Field?
	
	private enum Field { case word, emoji }

	var body: some View {
		List {
			Section {
				HStack {
					TextField("word", text: $newWord)
						.textInputAutocapitalization(.never)
						.autocorrectionDisabled()
						.focused($focus, equals: .word)
					TextField("emoji", text: $newEmoji)
						.focused($focus, equals: .emoji)
						.onSubmit(add)
					Button("Add", action: add)
						.buttonStyle(.borderless)
						.disabled(word.isEmpty || emoji.isEmpty)
				}
				ForEach(customWords, id: \.self) { word in
					row(word, custom[word] ?? [])
				}
				.onDelete { offsets in
					let words = customWords
					for offset in offsets { custom[words[offset]] = nil }
				}
			} header: {
				Text("Yours")
			} footer: {
				Text("Your emoji come before the built-in ones for the same word. The bar shows up to 3. Adding to a word you already have adds more emoji to it.")
			}
			Section {
				ForEach(builtInWords, id: \.self) { word in
					Button { newWord = word; focus = .emoji } label: {
						row(word, EmojiWords.builtIn[word] ?? [])
					}
					.buttonStyle(.plain)
				}
			} header: {
				Text("Built in (\(EmojiWords.builtIn.count))")
			} footer: {
				Text("Tap one to add your own emoji to it. Any \"aw\" with 2 or more w's counts as aww.")
			}
		}
		.searchable(text: $query)
		.navigationTitle("Emoji for words")
		.onChange(of: custom) { SharedSettings.customEmoji = custom; SharedSettings.postChange() }
		// Our keyboard follows the field: letters for the word, its emoji page for the emoji.
		.onChange(of: focus) {
			if let focus { SharedSettings.requestPage(focus == .emoji ? "emoji" : "letters") }
		}
	}

	private var word: String { newWord.trimmingCharacters(in: .whitespaces).lowercased() }

	/// Each emoji in the field, in order: grapheme clusters that are emoji, spaces ignored.
	private var emoji: [String] {
		newEmoji.filter { !$0.isWhitespace }.map(String.init)
			.filter { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.properties.isEmoji && $0.value > 0xFF } }
	}

	private func matches(_ word: String, _ emoji: [String]) -> Bool {
		query.isEmpty || word.localizedCaseInsensitiveContains(query) || emoji.contains(query)
	}

	private var customWords: [String] {
		custom.keys.filter { matches($0, custom[$0] ?? []) }.sorted()
	}

	private var builtInWords: [String] {
		EmojiWords.builtIn.keys.filter { matches($0, EmojiWords.builtIn[$0] ?? []) }.sorted()
	}

	private func row(_ word: String, _ emoji: [String]) -> some View {
		HStack {
			Text(word)
			Spacer()
			Text(emoji.joined(separator: " ")).font(.title3)
		}
		.contentShape(Rectangle())
	}

	private func add() {
		guard !word.isEmpty, !emoji.isEmpty else { return }
		var list = custom[word] ?? []
		for item in emoji where !list.contains(item) { list.append(item) }
		custom[word] = list
		newWord = ""
		newEmoji = ""
	}
}
