//
//  KeyboardDismisser.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  Hides the keyboard when you tap anywhere that isn't a text field or its row.
//

import SwiftUI
import UIKit

struct KeyboardDismisser: UIViewRepresentable {
	var isOn: Bool
	/// An area, in window points, where taps keep the keyboard.
	var keep = CGRect.null

	func makeUIView(context: Context) -> KeyboardDismisserView { KeyboardDismisserView() }

	func updateUIView(_ view: KeyboardDismisserView, context: Context) {
		view.isOn = isOn
		view.keep = keep
	}
}

/// Puts a tap recognizer on its window that ends editing. It lets every touch through, so
/// buttons, switches and pickers still work on the same tap.
final class KeyboardDismisserView: UIView, UIGestureRecognizerDelegate {
	var isOn = true { didSet { tap.isEnabled = isOn } }
	var keep = CGRect.null
	private lazy var tap: UITapGestureRecognizer = {
		let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
		tap.cancelsTouchesInView = false
		tap.delegate = self
		return tap
	}()

	override init(frame: CGRect) {
		super.init(frame: frame)
		isUserInteractionEnabled = false
	}

	required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

	override func didMoveToWindow() {
		super.didMoveToWindow()
		tap.view?.removeGestureRecognizer(tap)
		window?.addGestureRecognizer(tap)
	}

	/// Whether the app's window shows something presented over it, like a color picker.
	static var isPresenting: Bool {
		UIApplication.shared.connectedScenes.lazy
			.compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController?.presentedViewController }
			.first != nil
	}

	@objc private func tapped() {
		window?.endEditing(true)
	}

	/// Taps in a text field, or anywhere in a form row holding one, keep the keyboard.
	func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
		if keep.contains(touch.location(in: window)) { return false }
		var view = touch.view
		while let current = view {
			if Self.isTextInput(current) { return false }
			if current is UICollectionViewCell || current is UITableViewCell {
				return !Self.containsTextInput(current)
			}
			view = current.superview
		}
		return true
	}

	func gestureRecognizer(_ recognizer: UIGestureRecognizer,
												 shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

	private static func isTextInput(_ view: UIView) -> Bool {
		view is UITextField || view is UITextView
	}

	private static func containsTextInput(_ view: UIView) -> Bool {
		isTextInput(view) || view.subviews.contains(where: containsTextInput)
	}
}
