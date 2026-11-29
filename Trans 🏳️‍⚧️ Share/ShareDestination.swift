//
//  ShareDestination.swift
//  Trans 🏳️‍⚧️ Share
//
//  A chat the share extension sends to. Also built into the app, which edits the list.
//

import Foundation

/// One chat: a URL template filled with the target and the shared text.
nonisolated struct ShareDestination: Codable, Identifiable, Hashable {
	enum Kind: String, Codable, CaseIterable {
		case nicegram, telegram, pickChat, privateGroup, discord, custom

		var title: String {
			switch self {
			case .nicegram: "Nicegram"
			case .telegram: "Telegram"
			case .pickChat: "Nicegram: pick a chat"
			case .privateGroup: "Nicegram: private group"
			case .discord: "Discord DM"
			case .custom: "Custom"
			}
		}

		/// What the target field holds, for its placeholder.
		var targetHint: String {
			switch self {
			case .nicegram, .telegram: "username (no @)"
			case .discord: "DM channel ID"
			case .privateGroup: "message link (t.me/c/…)"
			case .pickChat, .custom: "target"
			}
		}

		/// Telegram's `resolve` link takes the draft text (core.telegram.org/api/links);
		/// Nicegram, a Telegram fork, does the same under `ncg:`. Discord has no draft text:
		/// it only opens a DM it already has, by the DM's channel ID (not the user ID).
		/// `msg_url` opens the app's own chat picker with the text; its `url` is required, so the
		/// text goes there (telegram.me/share/url is the same thing, but opens Telegram).
		/// A private group has no username and no link that takes text; `privatepost` opens it
		/// at one of its messages, from a copied message link (see `messageLink`).
		var defaultTemplate: String {
			switch self {
			case .nicegram: "ncg://resolve?domain={target}&text={text}"
			case .telegram: "tg://resolve?domain={target}&text={text}"
			case .pickChat: "ncg://msg_url?url={text}"
			case .privateGroup: "ncg://privatepost?channel={channel}&post={post}"
			case .discord: "discord://-/channels/@me/{target}"
			case .custom: ""
			}
		}
	}

	var id = UUID()
	var name: String
	var kind: Kind
	/// Username, phone number or channel ID, put in for `{target}`.
	var target: String
	/// URL with `{target}` and `{text}` placeholders.
	var template: String

	init(name: String = "", kind: Kind = .nicegram, target: String = "") {
		self.name = name
		self.kind = kind
		self.target = target
		template = kind.defaultTemplate
	}

	/// The template can put the text in the chat. Without `{text}`, the link only opens the
	/// app, and the share extension copies the text for pasting.
	var prefillsText: Bool { template.contains("{text}") }

	/// The link goes to the app's chat picker, not one chat.
	var picksChat: Bool { template.contains("msg_url") || template.contains("/share/url") }
	
	/// The template has a target to fill in.
	var needsTarget: Bool { template.contains("{target}") || usesMessageLink }
	
	/// The template takes `{channel}` and `{post}` from a message link in the target.
	var usesMessageLink: Bool { template.contains("{channel}") || template.contains("{post}") }
	
	/// The target as a private group's copied message link: t.me/c/<channel>/<post>, or
	/// t.me/c/<channel>/<topic>/<post> in a group with topics.
	var messageLink: (channel: String, post: String)? {
		let parts = target.trimmingCharacters(in: .whitespaces).split(separator: "?").first?
			.split(separator: "/").map(String.init) ?? []
		guard let c = parts.lastIndex(of: "c"), parts.count - c >= 3 else { return nil }
		let channel = parts[c + 1], post = parts[parts.count - 1]
		guard channel.allSatisfy(\.isNumber), post.allSatisfy(\.isNumber) else { return nil }
		return (channel, post)
	}
	
	/// What sending does, in a few words.
	var behavior: String {
		!prefillsText ? (needsTarget ? "opens the chat, text copied" : "opens the app only, text copied")
		: picksChat ? "pick the chat, text filled in"
		: "opens the chat with the text"
	}
	
	/// Type and what sending does, for lists.
	var summary: String { "\(kind.title) · \(behavior)" }

	/// The template filled in; nil when it doesn't make a URL.
	func url(text: String) -> URL? {
		let target = target.trimmingCharacters(in: .whitespaces)
		var filled = template
		if usesMessageLink {
			guard let link = messageLink else { return nil }
			filled = filled.replacingOccurrences(of: "{channel}", with: link.channel).replacingOccurrences(of: "{post}", with: link.post)
		}
		filled = filled
			.replacingOccurrences(of: "{target}", with: Self.encode(target.hasPrefix("@") ? String(target.dropFirst()) : target))
			.replacingOccurrences(of: "{text}", with: Self.encode(text))
		guard let url = URL(string: filled), url.scheme != nil else { return nil }
		return url
	}

	/// Percent-encoded for a query value: spaces as %20, and & = + ? # / encoded too.
	private static func encode(_ value: String) -> String {
		var allowed = CharacterSet.urlQueryAllowed
		allowed.remove(charactersIn: "&=+?#/")
		return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
	}
}

nonisolated extension SharedSettings {
	/// The share extension's chats, in the order shown.
	static var shareDestinations: [ShareDestination] {
		get { defaults?.data(forKey: "shareDestinations").flatMap { try? JSONDecoder().decode([ShareDestination].self, from: $0) } ?? [] }
		set { defaults?.set(try? JSONEncoder().encode(newValue), forKey: "shareDestinations") }
	}
}
