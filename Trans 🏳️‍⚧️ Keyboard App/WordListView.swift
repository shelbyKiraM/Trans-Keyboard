//
//  WordListView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A long learned-data list (one entry per line) as a sorted list with an A–Z index down the
//  side, like Contacts, plus search and a field at the top to add one. Entries can be renamed
//  in place; the list keeps its order while you type and sorts again once editing ends (return,
//  another field, or the keyboard going away). Counted entries show their count with − and +
//  buttons. Select picks entries to delete (drag along the checks to pick many); swipe to delete one.
//  An `ordered` list (recent emoji) keeps its own order instead, newest first, and its entries
//  can be dragged into a new order.
//

import SwiftUI

struct WordListView: View {
	let title: String
	/// The part's text, one entry per line, as the learned-data field holds it.
	@Binding var text: String
	/// Keep the lines' order (no A–Z sections); entries can be dragged, and new ones go first.
	var ordered = false
	/// Called after an edit, to apply the edited text.
	let onEdit: () -> Void
	@State private var query = ""
	@State private var editMode = EditMode.inactive
	@State private var selection: Set<Int> = []
	@State private var newEntry = ""
	/// The count a new entry starts with, for counted parts.
	@State private var newCount = 1
	/// The entry being renamed (its line number).
	@FocusState private var editing: Int?
	/// The order shown when renaming started (letter, line numbers), kept until it ends so rows
	/// don't jump while you type.
	@State private var frozenOrder: [(letter: String, ids: [Int])]?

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

	/// `sortedGroups`, or the order frozen while an entry is renamed.
	private var groups: [(letter: String, entries: [Entry])] {
		if ordered {
			let shown = query.isEmpty ? entries : entries.filter { $0.word.localizedCaseInsensitiveContains(query) }
			return shown.isEmpty ? [] : [("", shown)]
		}
		guard let frozenOrder else { return sortedGroups }
		let byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
		return frozenOrder.map { group in (group.letter, group.ids.compactMap { byID[$0] }) }.filter { !$0.entries.isEmpty }
	}

	/// Entries under their first letter (anything else under #), each group sorted.
	private var sortedGroups: [(letter: String, entries: [Entry])] {
		let shown = query.isEmpty ? entries : entries.filter { $0.word.localizedCaseInsensitiveContains(query) }
		let grouped = Dictionary(grouping: shown) { entry in
			entry.word.first.map { $0.isLetter ? String($0).uppercased() : "#" } ?? "#"
		}
		return grouped.keys.sorted { $0 == "#" ? false : $1 == "#" ? true : $0 < $1 }.map { letter in
			(letter, grouped[letter]!.sorted { $0.word.localizedCaseInsensitiveCompare($1.word) == .orderedAscending })
		}
	}

	var body: some View {
		ScrollViewReader { proxy in
			list.safeAreaInset(edge: .top) { addBar(proxy) }
		}
		.onChange(of: editing) { old, new in
			// Leaving a field (return, another field, keyboard dismissed) applies and re-sorts.
			if old != nil {
				frozenOrder = nil
				onEdit()
			}
			if new != nil { frozenOrder = sortedGroups.map { ($0.letter, $0.entries.map(\.id)) } }
		}
		.environment(\.editMode, $editMode)
		.listSectionIndexVisibility(ordered ? .hidden : .visible)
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

	private var list: some View {
		List(selection: $selection) {
			ForEach(groups, id: \.letter) { group in
				Section(group.letter) {
					ForEach(group.entries) { entry in
						row(entry)
					}
					.onDelete { offsets in delete(offsets.map { group.entries[$0].id }) }
					.onMove(perform: ordered && query.isEmpty ? { from, to in move(group.entries, from: from, to: to) } : nil)
				}
				.sectionIndexLabel(group.letter)
			}
		}
	}

	/// Whether entries carry a use count (learnedWords, pairs, misses).
	private var counted: Bool { entries.contains { $0.count != nil } }

	private func row(_ entry: Entry) -> some View {
		HStack(spacing: 12) {
			TextField("entry", text: Binding { entry.word } set: { rename(entry, to: $0) })
				.font(.system(.body, design: .monospaced))
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.focused($editing, equals: entry.id)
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

	/// Pinned above the list: types a new entry (with − and + for its count in counted lists),
	/// added on return or the add button, then scrolled to the middle of the screen.
	private func addBar(_ proxy: ScrollViewProxy) -> some View {
		HStack(spacing: 12) {
			TextField("Add an entry", text: $newEntry)
				.font(.system(.body, design: .monospaced))
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.onSubmit { add(proxy) }
			if counted {
				Text("\(newCount)").monospacedDigit().foregroundStyle(.secondary)
				Button { newCount -= 1 } label: { Image(systemName: "minus.circle") }
					.disabled(newCount <= 1)
				Button { newCount += 1 } label: { Image(systemName: "plus.circle") }
			}
			Button { add(proxy) } label: { Image(systemName: "plus.circle.fill").font(.title2) }
				.disabled(newEntry.trimmingCharacters(in: .whitespaces).isEmpty)
		}
		.buttonStyle(.borderless)
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
		.background(.bar)
		.disabled(editMode.isEditing)
	}

	/// Adds `newEntry` as a new line (with `newCount` when the list's entries are counted) and
	/// scrolls it to the middle of the screen.
	private func add(_ proxy: ScrollViewProxy) {
		let word = newEntry.trimmingCharacters(in: .whitespaces)
		guard !word.isEmpty else { return }
		let line = counted ? "\(word) \(newCount)" : word
		text = text.isEmpty ? line : ordered ? line + "\n" + text : text + "\n" + line
		let id = ordered ? 0 : lines.count - 1  // the new line's number, the row's id
		newEntry = ""
		newCount = 1
		onEdit()
		// After the list has the new row.
		DispatchQueue.main.async {
			withAnimation { proxy.scrollTo(id, anchor: .center) }
		}
	}

	private func stopSelecting() {
		withAnimation { editMode = .inactive }
		selection = []
	}

	/// Edits one line without applying yet: applied once editing ends.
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

	/// Drags entries to a new place (ordered lists): rewrites the lines in the new order.
	private func move(_ shown: [Entry], from source: IndexSet, to destination: Int) {
		var reordered = shown
		reordered.move(fromOffsets: source, toOffset: destination)
		text = reordered.map(\.line).joined(separator: "\n")
		onEdit()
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
