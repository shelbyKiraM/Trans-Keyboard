//
//  WordListView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A long learned-data list (one entry per line) as a sorted list with an A–Z index down the
//  side, like Contacts, plus search. Entries can be renamed in place; counted entries show
//  their count with − and + buttons. Select picks entries to delete (drag along the checks
//  to pick many); swipe to delete one.
//

import SwiftUI

struct WordListView: View {
	let title: String
	/// The part's text, one entry per line, as the learned-data field holds it.
	@Binding var text: String
	/// Called after an edit, to apply the edited text.
	let onEdit: () -> Void
	@State private var query = ""
	@State private var editMode = EditMode.inactive
	@State private var selection: Set<Int> = []

	private struct Entry: Identifiable {
		let id: Int  // line number in `text`
		let word: String
		/// The use count after the last space, for counted parts (learnedWords, pairs, misses).
		let count: Int?

		init(id: Int, line: String) {
			self.id = id
			if let space = line.lastIndex(of: " "), let count = Int(line[line.index(after: space)...]) {
				word = line[..<space].trimmingCharacters(in: .whitespaces)
				self.count = count
			} else {
				word = line
				count = nil
			}
		}

		var line: String { count.map { "\(word) \($0)" } ?? word }
	}

	private var lines: [String] {
		text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
	}

	private var entries: [Entry] {
		// Blank lines are skipped; an entry being retyped (empty word, count kept) stays.
		lines.enumerated()
			.map { (id: $0.offset, line: $0.element.trimmingCharacters(in: .whitespaces)) }
			.filter { !$0.line.isEmpty }
			.map { Entry(id: $0.id, line: $0.line) }
	}

	/// Entries under their first letter (anything else under #), each group sorted.
	private var groups: [(letter: String, entries: [Entry])] {
		let shown = query.isEmpty ? entries : entries.filter { $0.word.localizedCaseInsensitiveContains(query) }
		let grouped = Dictionary(grouping: shown) { entry in
			entry.word.first.map { $0.isLetter ? String($0).uppercased() : "#" } ?? "#"
		}
		return grouped.keys.sorted { $0 == "#" ? false : $1 == "#" ? true : $0 < $1 }.map { letter in
			(letter, grouped[letter]!.sorted { $0.word.localizedCaseInsensitiveCompare($1.word) == .orderedAscending })
		}
	}

	var body: some View {
		List(selection: $selection) {
			ForEach(groups, id: \.letter) { group in
				Section(group.letter) {
					ForEach(group.entries) { entry in
						row(entry)
					}
					.onDelete { offsets in delete(offsets.map { group.entries[$0].id }) }
				}
				.sectionIndexLabel(group.letter)
			}
		}
		.environment(\.editMode, $editMode)
		.listSectionIndexVisibility(.visible)
		.searchable(text: $query)
		.navigationTitle(title)
		.toolbar {
			if editMode.isEditing {
				ToolbarItem(placement: .topBarLeading) {
					Button("Cancel") { stopSelecting() }
				}
				ToolbarItem(placement: .topBarTrailing) {
					Button("Delete\(selection.isEmpty ? "" : " (\(selection.count))")", role: .destructive) {
						delete(Array(selection))
						stopSelecting()
					}
					.disabled(selection.isEmpty)
				}
			} else {
				ToolbarItem(placement: .topBarTrailing) {
					Button("Select") { withAnimation { editMode = .active } }
				}
			}
			ToolbarItem(placement: .status) { Text("\(entries.count) entries").font(.footnote) }
		}
		.navigationBarBackButtonHidden(editMode.isEditing)
	}

	private func row(_ entry: Entry) -> some View {
		HStack(spacing: 12) {
			TextField("entry", text: Binding { entry.word } set: { rename(entry, to: $0) })
				.font(.system(.body, design: .monospaced))
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.onSubmit(onEdit)
				.disabled(editMode.isEditing)
			if let count = entry.count {
				Spacer(minLength: 0)
				Text("\(count)").monospacedDigit().foregroundStyle(.secondary)
				if !editMode.isEditing {
					Button { change(entry, by: -1) } label: { Image(systemName: "minus.circle") }
						.disabled(count <= 1)
					Button { change(entry, by: 1) } label: { Image(systemName: "plus.circle") }
				}
			}
		}
		.buttonStyle(.borderless)
	}

	private func stopSelecting() {
		withAnimation { editMode = .inactive }
		selection = []
	}

	/// Edits one line without applying yet: applied on return, like the other fields.
	private func rename(_ entry: Entry, to word: String) {
		set(Entry(id: entry.id, line: entry.count.map { "\(word) \($0)" } ?? word), at: entry.id)
	}

	private func change(_ entry: Entry, by step: Int) {
		guard let count = entry.count else { return }
		set(Entry(id: entry.id, line: "\(entry.word) \(max(1, count + step))"), at: entry.id)
		onEdit()
	}

	private func set(_ entry: Entry, at lineNumber: Int) {
		var lines = lines
		guard lines.indices.contains(lineNumber) else { return }
		lines[lineNumber] = entry.line
		text = lines.joined(separator: "\n")
	}

	private func delete(_ lineNumbers: [Int]) {
		var lines = lines
		for number in lineNumbers.sorted(by: >) where lines.indices.contains(number) {
			lines.remove(at: number)
		}
		text = lines.joined(separator: "\n")
		onEdit()
	}
}
