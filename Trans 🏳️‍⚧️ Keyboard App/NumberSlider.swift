//
//  NumberSlider.swift
//  Trans 🏳️‍⚧️ Keyboard App
//
//  A slider with its value in a text field beside the title, to type an exact value.
//

import SwiftUI

/// A titled slider whose value also shows in a number field: drag within `range`, or type any
/// value within `limits` (wider, and not snapped to the steps). A typed value past the slider's
/// ends stretches the slider to reach it. The field shows `value × display`, so a 0.5–1.5 scale
/// can read as 50–150 %.
struct NumberSlider: View {
	let title: String
	@Binding var value: Double
	let range: ClosedRange<Double>
	let step: Double
	/// What − and + move by; the slider's step when nil.
	var bumpStep: Double?
	/// What the reset button (after an "are you sure") puts back.
	let defaultValue: Double
	/// What typing may set; the slider's own range when nil.
	var limits: ClosedRange<Double>?
	var unit = ""
	var display = 1.0
	var fractionDigits = 0
	var titleFont: Font?
	/// Runs when a drag ends or a typed value goes in.
	var onCommit: () -> Void = {}

	@State private var text = ""
	/// The slider's ends: `range`, stretched to a typed value past it. Set on appear and when a
	/// value is typed, not while dragging, so the ends hold still under the finger.
	@State private var ends: ClosedRange<Double>?
	@FocusState private var focused: Bool
	@State private var confirmingReset = false

	var body: some View {
		VStack(alignment: .leading) {
			HStack {
				Text(title).font(titleFont)
				Spacer()
				TextField("", text: $text)
					.keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
					.multilineTextAlignment(.trailing)
					.textFieldStyle(.roundedBorder)
					.frame(width: 72)
					.focused($focused)
				if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
				// Bumps by `bumpStep`, also past the slider's ends (within `limits`).
				Stepper(title, onIncrement: { bump(1) }, onDecrement: { bump(-1) })
					.labelsHidden()
			}
			HStack {
				Slider(value: $value, in: ends ?? range, step: step) { editing in
					if !editing { onCommit() }
				}
				Button {
					confirmingReset = true
				} label: {
					Image(systemName: "arrow.counterclockwise")
				}
				.buttonStyle(.borderless)
				.disabled(value == defaultValue)
				.accessibilityLabel("Reset \(title)")
			}
		}
		.alert("Reset \(title)?", isPresented: $confirmingReset) {
			Button("Reset", role: .destructive) { set(defaultValue) }
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Back to \(format(defaultValue))\(unit.isEmpty ? "" : " " + unit).")
		}
		.onAppear {
			text = formatted
			stretchEnds()
		}
		.onChange(of: value) { if !focused { text = formatted } }
		.onChange(of: focused) { if !focused { commitText() } }
		.toolbar {
			if focused {
				ToolbarItemGroup(placement: .keyboard) {
					Spacer()
					Button("Done") { focused = false }
				}
			}
		}
	}

	private var formatted: String { format(value) }

	private func format(_ number: Double) -> String {
		(number * display).formatted(.number.precision(.fractionLength(0...fractionDigits)).grouping(.never))
	}

	/// Puts the typed value in, kept to the range; anything unreadable puts the old one back.
	private func commitText() {
		let typed = text.replacingOccurrences(of: ",", with: ".")
		if let number = Double(typed) {
			let limits = limits ?? range
			let newValue = min(max(number / display, limits.lowerBound), limits.upperBound)
			if newValue != value {
				value = newValue
				onCommit()
			}
		}
		text = formatted
		stretchEnds()
	}

	private func bump(_ direction: Double) {
		let limits = limits ?? range
		let step = bumpStep ?? step
		// Rounded to the step, so a typed 273 bumps to 275, not 278.
		let stepped = ((value + direction * step) / step).rounded() * step
		set(min(max(stepped, limits.lowerBound), limits.upperBound))
	}

	private func set(_ newValue: Double) {
		value = newValue
		text = formatted
		stretchEnds()
		onCommit()
	}

	private func stretchEnds() {
		ends = min(range.lowerBound, value)...max(range.upperBound, value)
	}
}
