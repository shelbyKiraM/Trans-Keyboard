//
//  ShareDestinationsView.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Advanced › Share destinations: the chats the share extension lists.
//

import SwiftUI

struct ShareDestinationsView: View {
	@State private var destinations = SharedSettings.shareDestinations
	@State private var editing: ShareDestination.ID?

	var body: some View {
		List {
			Section {
				ForEach($destinations) { $destination in
					NavigationLink {
						DestinationEditor(destination: $destination)
					} label: {
						VStack(alignment: .leading, spacing: 2) {
							Text(destination.name.isEmpty ? "Untitled" : destination.name)
							Text(destination.summary)
								.font(.footnote)
								.foregroundStyle(.secondary)
						}
					}
				}
				.onDelete { destinations.remove(atOffsets: $0) }
				.onMove { destinations.move(fromOffsets: $0, toOffset: $1) }
				Button("Add destination", systemImage: "plus") {
					let new = ShareDestination()
					destinations.append(new)
					editing = new.id
				}
			} footer: {
				Text("Share text or a link to Trans 🏳️‍⚧️ from the share sheet, then pick one of these.")
			}
		}
		.navigationTitle("Share destinations")
		.toolbar { EditButton() }
		.navigationDestination(item: $editing) { id in
			if let index = destinations.firstIndex(where: { $0.id == id }) {
				DestinationEditor(destination: $destinations[index])
			}
		}
		.onChange(of: destinations) { SharedSettings.shareDestinations = destinations }
	}
}

private struct DestinationEditor: View {
	@Binding var destination: ShareDestination

	var body: some View {
		Form {
			Section {
				TextField("Name", text: $destination.name)
				Picker("Type", selection: $destination.kind) {
					ForEach(ShareDestination.Kind.allCases, id: \.self) { Text($0.title) }
				}
				.onChange(of: destination.kind) { old, new in
					// Keep a template the user wrote; swap only the old type's own one.
					if destination.template == old.defaultTemplate || destination.template.isEmpty {
						destination.template = new.defaultTemplate
					}
				}
				if destination.needsTarget {
					TextField(destination.kind.targetHint, text: $destination.target)
						.textInputAutocapitalization(.never)
						.autocorrectionDisabled()
				}
			}
			Section {
				TextField("URL template", text: $destination.template, axis: .vertical)
					.textInputAutocapitalization(.never)
					.autocorrectionDisabled()
					.font(.body.monospaced())
				if destination.template != destination.kind.defaultTemplate && destination.kind != .custom {
					Button("Use the \(destination.kind.title) template") { destination.template = destination.kind.defaultTemplate }
				}
			} header: {
				Text("URL template")
			} footer: {
				Text(footer)
			}
			Section {
				Label(!destination.prefillsText ? (destination.needsTarget ? "Opens the chat. The text is copied, so paste it there." : "Opens the app only. The text is copied, so paste it in the chat.")
							: destination.picksChat ? "Opens the app's chat picker with the text filled in. Pick any chat, then send."
							: "Opens the chat with the text typed in, ready to send.",
							systemImage: destination.prefillsText ? "checkmark.circle" : "doc.on.clipboard")
				if destination.usesMessageLink && destination.messageLink == nil {
					Label("Paste a message link from the group: long-press a message › Copy Link.", systemImage: "link")
						.foregroundStyle(.orange)
				} else if destination.url(text: "test") == nil {
					Label("The template doesn't make a URL yet.", systemImage: "exclamationmark.triangle")
						.foregroundStyle(.orange)
				}
			}
		}
		.navigationTitle(destination.name.isEmpty ? "Destination" : destination.name)
	}

	private var footer: String {
		let placeholders = "{target} is the field above, {text} the shared text."
		switch destination.kind {
		case .nicegram, .telegram:
			return placeholders + " Works for chats with a public username, or use resolve?phone={target}&text={text} with a phone number. A private group has no link that takes text: use the \"Nicegram: private group\" or \"Nicegram: pick a chat\" type for those."
		case .discord:
			return placeholders + " Discord links can't carry text. The target is the DM's channel ID (the last number in discord.com/channels/@me/… when the DM is open in a browser), not the user ID. Group DMs work the same way."
		case .privateGroup:
			return "{channel} and {post} come from the message link above. Private groups have no link that takes text, so this opens the group at that message with the text copied: paste it, then send. Old basic groups have no message links; use \"Nicegram: pick a chat\" for those."
		case .pickChat:
			return "{text} is the shared text. Opens Nicegram's chat picker, so it reaches any chat, including private groups and people without a username. For Telegram, change ncg: to tg:."
		case .custom:
			return placeholders
		}
	}
}
