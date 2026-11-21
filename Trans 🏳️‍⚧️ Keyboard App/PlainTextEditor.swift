//
//  PlainTextEditor.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A multi-line text field for the app's long fields (tools layout, learned data, notes).
//  SwiftUI's TextEditor in a Form moved the caret to the end after the first typed character
//  (with any keyboard), so text typed after a tap mid-text landed at the end. This wraps a
//  UITextView directly and only writes text back when it really differs, keeping the selection.
//

import SwiftUI
import UIKit

struct PlainTextEditor: UIViewRepresentable {
	@Binding var text: String
	var monospaced = false
	/// Plain text for code-like content: no autocorrect or automatic capitals.
	var plain = false
	/// Called with true when editing starts and false when it ends.
	var onEditingChanged: (Bool) -> Void = { _ in }

	func makeUIView(context: Context) -> UITextView {
		let view = UITextView()
		view.delegate = context.coordinator
		view.backgroundColor = .clear
		view.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
		view.textContainer.lineFragmentPadding = 0
		view.adjustsFontForContentSizeCategory = true
		view.font = monospaced
			? UIFont.monospacedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .regular)
			: UIFont.preferredFont(forTextStyle: .body)
		if plain {
			view.autocorrectionType = .no
			view.autocapitalizationType = .none
			view.smartQuotesType = .no
			view.smartDashesType = .no
		}
		view.text = text
		return view
	}

	func updateUIView(_ view: UITextView, context: Context) {
		context.coordinator.parent = self
		// Writing the same text again would put the caret at the end.
		guard view.text != text else { return }
		let selection = view.selectedRange
		view.text = text
		let length = (text as NSString).length
		view.selectedRange = NSRange(location: min(selection.location, length), length: 0)
	}

	func makeCoordinator() -> Coordinator { Coordinator(self) }

	final class Coordinator: NSObject, UITextViewDelegate {
		var parent: PlainTextEditor

		init(_ parent: PlainTextEditor) { self.parent = parent }

		func textViewDidChange(_ view: UITextView) {
			if parent.text != view.text { parent.text = view.text }
		}

		func textViewDidBeginEditing(_ view: UITextView) { parent.onEditingChanged(true) }

		func textViewDidEndEditing(_ view: UITextView) { parent.onEditingChanged(false) }
	}
}
