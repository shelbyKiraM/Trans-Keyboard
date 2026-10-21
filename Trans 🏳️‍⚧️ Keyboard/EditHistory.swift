//
//  EditHistory.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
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
