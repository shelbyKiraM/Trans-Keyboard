//
//  ShareViewController.swift
//  Trans 🏳️‍⚧️ Share
//
//  Share extension: shows the shared text and the destinations from the app, and opens the
//  picked one's link. Links without {text} only open the app, so the text goes to the clipboard.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
	override func viewDidLoad() {
		super.viewDidLoad()
		Task {
			let text = await sharedText()
			let view = ShareView(text: text, destinations: SharedSettings.shareDestinations,
													 send: { [weak self] in self?.send(to: $0, text: $1) },
													 cancel: { [weak self] in self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled)) })
			let host = UIHostingController(rootView: view)
			addChild(host)
			host.view.frame = self.view.bounds
			host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
			self.view.addSubview(host.view)
			host.didMove(toParent: self)
		}
	}

	/// The post's text, then any link or text attachment not already in it, one per line.
	private func sharedText() async -> String {
		var parts: [String] = []
		for item in extensionContext?.inputItems as? [NSExtensionItem] ?? [] {
			if let text = item.attributedContentText?.string, !text.isEmpty { parts.append(text) }
			for provider in item.attachments ?? [] {
				if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
					 let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL {
					parts.append(url.absoluteString)
				} else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
									let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String {
					parts.append(text)
				}
			}
		}
		var unique: [String] = []
		for part in parts where !unique.contains(where: { $0.contains(part) }) { unique.append(part) }
		return unique.joined(separator: "\n")
	}

	private func send(to destination: ShareDestination, text: String) {
		guard let url = destination.url(text: text) else {
			return alert("\(destination.name)'s URL template doesn't make a link. Fix it in the app's Share destinations.")
		}
		if !destination.prefillsText { UIPasteboard.general.string = text }
		guard open(url) else { return alert("Couldn't open \(url.scheme ?? "the link").") }
		extensionContext?.completeRequest(returningItems: nil)
	}

	/// Extensions can't call UIApplication.shared; the responder chain still reaches it
	/// (as the keyboard's `openContainerApp` does).
	private func open(_ url: URL) -> Bool {
		var responder: UIResponder? = self
		while let current = responder {
			if let application = current as? UIApplication {
				application.open(url, options: [:], completionHandler: nil)
				return true
			}
			responder = current.next
		}
		return false
	}

	private func alert(_ message: String) {
		let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
		alert.addAction(UIAlertAction(title: "OK", style: .default))
		present(alert, animated: true)
	}
}

private struct ShareView: View {
	@State var text: String
	let destinations: [ShareDestination]
	let send: (ShareDestination, String) -> Void
	let cancel: () -> Void

	var body: some View {
		NavigationStack {
			Form {
				Section {
					TextField("Text", text: $text, axis: .vertical)
						.lineLimit(2...8)
				}
				Section {
					if destinations.isEmpty {
						Text("No destinations yet. Add them in the Trans 🏳️‍⚧️ Keyboard app: Advanced › Share destinations.")
							.foregroundStyle(.secondary)
					}
					ForEach(destinations) { destination in
						Button { send(destination, text) } label: {
							VStack(alignment: .leading, spacing: 2) {
								Text(destination.name.isEmpty ? "Untitled" : destination.name)
									.foregroundStyle(.primary)
								Label(destination.summary, systemImage: destination.prefillsText ? "paperplane" : "doc.on.clipboard")
									.font(.footnote)
									.foregroundStyle(.secondary)
							}
						}
					}
				} header: {
					Text("Send to")
				}
			}
			.navigationTitle("Trans 🏳️‍⚧️")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: cancel) }
			}
		}
	}
}
