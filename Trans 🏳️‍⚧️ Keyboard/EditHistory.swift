//
//  EditHistory.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Undo and redo for the keyboard's own edits. Keyboards can't reach the app's undo, and they
//  only see part of the text around the caret, so each edit (insert, delete, caret move) is
//  recorded and played back exactly instead of diffing the text.
//

import UIKit

@MainActor
final class EditHistory {
	enum Kind { case letters, backspace, other }
	
	private enum Op {
		case insert(String)
		case delete(String)
		case move(Int)  // UTF-16 offset, as adjustTextPosition takes
	}
	
	private struct Step {
		var ops: [Op] = []
		/// Text around the caret when the step was last applied (or undone, for redo). Undo
		/// and redo only run when it still matches, so text changed elsewhere is never touched.
		var state = ""
	}
	
	private static let limit = 20
	
	private let proxy: () -> UITextDocumentProxy
	/// Letters and digits are inserted in this style (𝚆𝚛𝚒𝚝𝚎𝚛, 𝔊𝔬𝔱𝔥𝔦𝔠…).
	var style = TextStyle.regular
	private var undoSteps: [Step] = []
	private var redoSteps: [Step] = []
	private var lastKind: Kind?
	
	init(proxy: @escaping () -> UITextDocumentProxy) {
		self.proxy = proxy
	}
	
	/// Starts a step for the next edits. Letters of one word, and one run of backspaces,
	/// share a step, so undo takes back a word at a time.
	func begin(_ kind: Kind) {
		if kind != .other, kind == lastKind, let last = undoSteps.last, last.state == currentState {
			return
		}
		if let last = undoSteps.last, last.state != currentState {
			undoSteps.removeAll()  // the text changed outside the keyboard: old steps no longer apply
		}
		undoSteps.append(Step(state: currentState))
		if undoSteps.count > Self.limit { undoSteps.removeFirst() }
		redoSteps.removeAll()
		lastKind = kind
	}
	
	/// Closes the open step, so the next letters start a new one (after a word's space).
	func endGroup() {
		lastKind = nil
	}
	
	func insert(_ text: String) {
		let text = style.apply(text)
		// Typing over a selection replaces it: record that deletion so undo brings it back.
		if let selection = proxy().selectedText, !selection.isEmpty { record(.delete(selection)) }
		proxy().insertText(text)
		record(.insert(text))
	}
	
	func deleteBackward() {
		let proxy = proxy()
		let selection = proxy.selectedText.flatMap { $0.isEmpty ? nil : $0 }
		let deleted = selection ?? proxy.documentContextBeforeInput?.last.map(String.init)
		proxy.deleteBackward()
		if let deleted { record(.delete(deleted)) }
	}
	
	/// Deletes the character after the caret (or the selection), like fn-delete on a Mac.
	func deleteForward() {
		let proxy = proxy()
		if let selection = proxy.selectedText, !selection.isEmpty { return deleteBackward() }
		if let next = proxy.documentContextAfterInput?.first.map(String.init) {
			proxy.adjustTextPosition(byCharacterOffset: next.utf16.count)
			record(.move(next.utf16.count))
			proxy.deleteBackward()
			record(.delete(next))
			return
		}
		// Apps often give only the current paragraph, so at its end the line break is hidden.
		// Step over it and delete it, once the context shows the step crossed something
		// (at the document's end it doesn't, and nothing is deleted).
		let context = Self.context(proxy)
		proxy.adjustTextPosition(byCharacterOffset: 1)
		Self.whenContextChanges(from: context, proxy: self.proxy) { [self] in
			let proxy = self.proxy()
			// A Windows line break is "\r\n": step over its second half too.
			var step = 1
			if proxy.documentContextBeforeInput?.last == "\r" { proxy.adjustTextPosition(byCharacterOffset: 1); step = 2 }
			record(.move(step))
			proxy.deleteBackward()
			record(.delete(step == 2 ? "\r\n" : "\n"))
		}
	}
	
	static func context(_ proxy: UITextDocumentProxy) -> String {
		(proxy.documentContextBeforeInput ?? "") + "\u{0}" + (proxy.documentContextAfterInput ?? "")
	}
	
	/// Runs `action` once the app reports text around the caret different from `old`, which
	/// some apps do only a moment after a caret move. Gives up after about 0.4 s (the move
	/// went nowhere, e.g. at the document's end).
	static func whenContextChanges(from old: String, proxy: @escaping () -> UITextDocumentProxy,
																 tries: Int = 20, action: @escaping () -> Void) {
		if context(proxy()) != old { return action() }
		guard tries > 0 else { return }
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
			whenContextChanges(from: old, proxy: proxy, tries: tries - 1, action: action)
		}
	}
	
	func move(by offset: Int) {
		proxy().adjustTextPosition(byCharacterOffset: offset)
		record(.move(offset))
	}
	
	/// Takes back the last step. False when there is nothing to undo here.
	func undo() -> Bool {
		lastKind = nil
		guard let step = undoSteps.popLast(), !step.ops.isEmpty else { return false }
		guard step.state == currentState else { undoSteps.removeAll(); redoSteps.removeAll(); return false }
		for op in step.ops.reversed() { apply(op, reversed: true) }
		redoSteps.append(Step(ops: step.ops, state: currentState))
		return true
	}
	
	/// Applies the last undone step again. False when there is nothing to redo here.
	func redo() -> Bool {
		lastKind = nil
		guard let step = redoSteps.popLast() else { return false }
		guard step.state == currentState else { redoSteps.removeAll(); return false }
		for op in step.ops { apply(op, reversed: false) }
		undoSteps.append(Step(ops: step.ops, state: currentState))
		return true
	}
	
	private func record(_ op: Op) {
		if undoSteps.isEmpty { undoSteps.append(Step()) }
		undoSteps[undoSteps.count - 1].ops.append(op)
		undoSteps[undoSteps.count - 1].state = currentState
	}
	
	private func apply(_ op: Op, reversed: Bool) {
		let proxy = proxy()
		switch (op, reversed) {
		case (.insert(let text), false), (.delete(let text), true):
			proxy.insertText(text)
		case (.insert(let text), true), (.delete(let text), false):
			for _ in text { proxy.deleteBackward() }
		case (.move(let offset), _):
			proxy.adjustTextPosition(byCharacterOffset: reversed ? -offset : offset)
		}
	}
	
	private var currentState: String {
		let proxy = proxy()
		return String((proxy.documentContextBeforeInput ?? "").suffix(40)) + "\u{0}"
		+ String((proxy.documentContextAfterInput ?? "").prefix(40))
	}
}
