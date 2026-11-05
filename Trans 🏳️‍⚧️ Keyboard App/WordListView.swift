//
//  WordListView.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A long learned-data list (one entry per line) as a sorted list with an A–Z index down the
//  side, like Contacts, plus search and swipe to delete.
//

import SwiftUI

struct WordListView: View {
	let title: String
	/// The part's text, one entry per line, as the learned-data field holds it.
	@Binding var text: String
	/// Called after a delete, to apply the edited text.
	let onEdit: () -> Void
	@State private var query = ""

	private struct Entry: Identifiable {
		let id: Int  // line number in `text`
		let line: String
	}

	private var entries: [Entry] {
		text.split(separator: "\n", omittingEmptySubsequences: false).enumerated()
			.map { Entry(id: $0.offset, line: $0.element.trimmingCharacters(in: .whitespaces)) }
			.filter { !$0.line.isEmpty }
	}

	/// Entries under their first letter (anything else under #), each group sorted.
	private var groups: [(letter: String, entries: [Entry])] {
		let shown = query.isEmpty ? entries : entries.filter { $0.line.localizedCaseInsensitiveContains(query) }
		let grouped = Dictionary(grouping: shown) { entry in
			entry.line.first.map { $0.isLetter ? String($0).uppercased() : "#" } ?? "#"
		}
		return grouped.keys.sorted { $0 == "#" ? false : $1 == "#" ? true : $0 < $1 }.map { letter in
			(letter, grouped[letter]!.sorted { $0.line.localizedCaseInsensitiveCompare($1.line) == .orderedAscending })
		}
	}

	var body: some View {
		List {
			ForEach(groups, id: \.letter) { group in
				Section(group.letter) {
					ForEach(group.entries) { entry in
						Text(entry.line).font(.system(.body, design: .monospaced))
					}
					.onDelete { offsets in delete(offsets.map { group.entries[$0].id }) }
				}
				.sectionIndexLabel(group.letter)
			}
		}
		.listSectionIndexVisibility(.visible)
		.searchable(text: $query)
		.navigationTitle(title)
		.toolbar {
			ToolbarItem(placement: .status) { Text("\(entries.count) entries").font(.footnote) }
		}
	}

	private func delete(_ lineNumbers: [Int]) {
		var lines = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
		for number in lineNumbers.sorted(by: >) where lines.indices.contains(number) {
			lines.remove(at: number)
		}
		text = lines.joined(separator: "\n")
		onEdit()
	}
}
