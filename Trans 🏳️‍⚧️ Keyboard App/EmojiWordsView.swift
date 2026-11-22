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
	/// The word of yours being edited in the fields above, if any: saving replaces it.
	@State private var editing: String?
	@State private var emojiSelection: TextSelection?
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
					TextField("emoji", text: $newEmoji, selection: $emojiSelection)
						.focused($focus, equals: .emoji)
						.onSubmit(add)
					Button(editing == nil ? "Add" : "Save", action: add)
						.buttonStyle(.borderless)
						.disabled(word.isEmpty || emoji.isEmpty)
					if editing != nil {
						Button("Cancel", systemImage: "xmark.circle.fill", action: clearFields)
							.labelStyle(.iconOnly)
							.buttonStyle(.borderless)
							.foregroundStyle(.secondary)
					}
				}
				ForEach(customWords, id: \.self) { word in
					editableRow(word, custom[word] ?? [])
				}
				.onDelete { offsets in
					let words = customWords
					for offset in offsets { custom[words[offset]] = nil }
				}
			} header: {
				Text("Yours")
			} footer: {
				Text("Your emoji come before the built-in ones for the same word. The bar shows up to 3. Adding to a word you already have adds more emoji to it. Tap a word or an emoji to edit it.")
			}
			Section {
			} header: {
				Text("Built in (\(EmojiWords.builtIn.count))")
			} footer: {
				Text("Tap one to copy it into yours to edit (Save adds it). Any \"aw\" with 2 or more w's counts as aww.")
			}
			// One section per first letter, with the A–Z index down the side like Contacts.
			ForEach(builtInByLetter, id: \.letter) { group in
				Section(group.letter) {
					ForEach(group.words, id: \.self) { word in
						editableRow(word, EmojiWords.builtIn[word] ?? [])
					}
				}
				.sectionIndexLabel(group.letter)
			}
		}
		.listSectionIndexVisibility(.visible)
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

	/// The built-in words that match the search, by first letter ("#" for any other start).
	private var builtInByLetter: [(letter: String, words: [String])] {
		let groups = Dictionary(grouping: builtInWords) { word in
			word.first.map { $0.isLetter ? String($0).uppercased() : "#" } ?? "#"
		}
		return groups.keys.sorted().map { ($0, groups[$0] ?? []) }
	}

	/// A word and its emoji: tapping the word or one of its emoji puts the entry in the fields
	/// above to edit, with the tapped part selected. A built-in entry not yet among yours starts
	/// from its built-in emoji; Save makes it yours.
	private func editableRow(_ word: String, _ emoji: [String]) -> some View {
		HStack {
			Button(word) { edit(word, emojiAt: nil) }
				.frame(maxWidth: .infinity, alignment: .leading)
				.foregroundStyle(.primary)
			ForEach(Array(emoji.enumerated()), id: \.offset) { index, item in
				Button(item) { edit(word, emojiAt: index) }
					.font(.title3)
			}
		}
		.buttonStyle(.borderless)
		.background(editing == word ? Color.accentColor.opacity(0.12) : .clear)
	}

	private func edit(_ word: String, emojiAt index: Int?) {
		let list = custom[word] ?? EmojiWords.builtIn[word] ?? []
		editing = word
		newWord = word
		newEmoji = list.joined(separator: " ")
		focus = index == nil ? .word : .emoji
		guard let index, list.indices.contains(index) else { return }
		// Select the tapped emoji, so typing replaces it. Set after focus lands, which resets it.
		let start = newEmoji.index(newEmoji.startIndex, offsetBy: list[..<index].reduce(0) { $0 + $1.count + 1 })
		let range = start..<newEmoji.index(after: start)
		DispatchQueue.main.async { emojiSelection = TextSelection(range: range) }
	}

	/// Adds the fields' emoji to the word, or, while editing, replaces the edited entry with them.
	private func add() {
		guard !word.isEmpty, !emoji.isEmpty else { return }
		var list: [String] = []
		if let editing {
			custom[editing] = nil
			if editing != word { list = custom[word] ?? [] }
		} else {
			list = custom[word] ?? []
		}
		for item in emoji where !list.contains(item) { list.append(item) }
		custom[word] = list
		clearFields()
	}

	private func clearFields() {
		editing = nil
		newWord = ""
		newEmoji = ""
		emojiSelection = nil
	}
}
