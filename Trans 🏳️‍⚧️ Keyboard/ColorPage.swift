//
//  ColorPage.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The keyboard's color picker page, shown in place of its keys: a preview swatch, OKLCH sliders
//  (lightness, chroma, hue, alpha). The keyboard shows the color as hex, hsl() and oklch() in its
//  suggestion bar (`formats`), where a tap types it.
//

import UIKit

// MARK: Color math

/// Color conversions and text formats, kept free of UIKit. The picker's own model is OKLCH
/// (`LCHA`), using Björn Ottosson's OKLab matrices on linearized sRGB.
enum ColorMath {
	/// A color in HSL with alpha. `h` is in degrees (0 up to 360), the rest run from 0 to 1.
	struct HSLA {
		var h: Double
		var s: Double
		var l: Double
		var a: Double
	}

	/// A color in OKLCH with alpha. `l` and `a` run from 0 to 1, `c` from 0 to about 0.4, `h` is in degrees.
	struct LCHA {
		var l: Double
		var c: Double
		var h: Double
		var a: Double

		/// In sRGB; colors outside it are clamped channel by channel.
		var hsla: HSLA { ColorMath.hsl(from: ColorMath.rgb(fromOKLCH: l, chroma: c, hue: h), fallbackHue: 0, alpha: a) }
	}

	/// Non-linear (gamma encoded) sRGB, each channel from 0 to 1.
	struct RGB {
		var r: Double
		var g: Double
		var b: Double
	}

	static func clamp(_ value: Double, _ low: Double = 0, _ high: Double = 1) -> Double {
		min(max(value, low), high)
	}

	static func wrapHue(_ hue: Double) -> Double {
		let wrapped = hue.truncatingRemainder(dividingBy: 360)
		return wrapped < 0 ? wrapped + 360 : wrapped
	}

	// MARK: HSL ↔ sRGB

	static func rgb(from hsl: HSLA) -> RGB {
		let s = clamp(hsl.s), l = clamp(hsl.l)
		let chroma = (1 - abs(2 * l - 1)) * s
		let sector = wrapHue(hsl.h) / 60
		let x = chroma * (1 - abs(sector.truncatingRemainder(dividingBy: 2) - 1))
		let offset = l - chroma / 2
		let (r, g, b): (Double, Double, Double)
		switch Int(sector) {
		case 0: (r, g, b) = (chroma, x, 0)
		case 1: (r, g, b) = (x, chroma, 0)
		case 2: (r, g, b) = (0, chroma, x)
		case 3: (r, g, b) = (0, x, chroma)
		case 4: (r, g, b) = (x, 0, chroma)
		default: (r, g, b) = (chroma, 0, x)
		}
		return RGB(r: r + offset, g: g + offset, b: b + offset)
	}

	/// `fallbackHue` is kept for grays, which have no hue of their own.
	static func hsl(from rgb: RGB, fallbackHue: Double = 0, alpha: Double = 1) -> HSLA {
		let high = max(rgb.r, rgb.g, rgb.b), low = min(rgb.r, rgb.g, rgb.b)
		let l = (high + low) / 2
		let delta = high - low
		guard delta > 1e-9 else { return HSLA(h: fallbackHue, s: 0, l: l, a: alpha) }
		let s = delta / (1 - abs(2 * l - 1))
		var h: Double
		if high == rgb.r {
			h = (rgb.g - rgb.b) / delta
		} else if high == rgb.g {
			h = (rgb.b - rgb.r) / delta + 2
		} else {
			h = (rgb.r - rgb.g) / delta + 4
		}
		h = wrapHue(h * 60)
		return HSLA(h: h, s: clamp(s), l: clamp(l), a: alpha)
	}

	// MARK: sRGB ↔ OKLab / OKLCH

	static func linear(_ channel: Double) -> Double {
		channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
	}

	static func gamma(_ channel: Double) -> Double {
		channel <= 0.0031308 ? channel * 12.92 : 1.055 * pow(channel, 1 / 2.4) - 0.055
	}

	/// L from 0 to 1, chroma from 0 to about 0.4, hue in degrees.
	static func oklch(from rgb: RGB) -> (l: Double, c: Double, h: Double) {
		let r = linear(rgb.r), g = linear(rgb.g), b = linear(rgb.b)
		let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
		let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
		let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
		let lightness = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
		let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
		let bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
		let chroma = (a * a + bb * bb).squareRoot()
		// Grays have no hue; their a and b are only rounding noise.
		let hue = chroma < 1e-4 ? 0 : wrapHue(atan2(bb, a) * 180 / .pi)
		return (lightness, chroma, hue)
	}

	/// An sRGB color in OKLCH; grays keep `fallbackHue` (degrees).
	static func lcha(from rgb: RGB, alpha: Double, fallbackHue: Double) -> LCHA {
		let lch = oklch(from: rgb)
		return LCHA(l: clamp(lch.l), c: lch.c, h: lch.c < 1e-4 ? fallbackHue : lch.h, a: alpha)
	}

	/// Colors outside sRGB are clamped channel by channel.
	static func rgb(fromOKLCH lightness: Double, chroma: Double, hue: Double) -> RGB {
		let radians = hue * .pi / 180
		let a = chroma * cos(radians), b = chroma * sin(radians)
		let l = pow(lightness + 0.3963377774 * a + 0.2158037573 * b, 3)
		let m = pow(lightness - 0.1055613458 * a - 0.0638541728 * b, 3)
		let s = pow(lightness - 0.0894841775 * a - 1.2914855480 * b, 3)
		let r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
		let g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
		let bl = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
		return RGB(r: gamma(clamp(r)), g: gamma(clamp(g)), b: gamma(clamp(bl)))
	}

	// MARK: Text formats

	/// Alpha to two decimals, without trailing zeros ("0.5", "0.25", "0").
	private static func alphaText(_ alpha: Double) -> String {
		var text = String(format: "%.2f", (clamp(alpha) * 100).rounded() / 100)
		while text.hasSuffix("0") { text.removeLast() }
		if text.hasSuffix(".") { text.removeLast() }
		return text
	}

	/// Whether alpha, as shown, is below 1.
	private static func hasAlpha(_ color: HSLA) -> Bool { (clamp(color.a) * 100).rounded() < 100 }

	static func hexText(_ color: HSLA) -> String {
		let rgb = rgb(from: color)
		func byte(_ value: Double) -> Int { Int((clamp(value) * 255).rounded()) }
		var text = String(format: "#%02x%02x%02x", byte(rgb.r), byte(rgb.g), byte(rgb.b))
		if hasAlpha(color) { text += String(format: "%02x", byte(color.a)) }
		return text
	}

	static func hslText(_ color: HSLA) -> String {
		var hue = Int(wrapHue(color.h).rounded())
		if hue == 360 { hue = 0 }
		var text = "hsl(\(hue) \(Int((clamp(color.s) * 100).rounded()))% \(Int((clamp(color.l) * 100).rounded()))%"
		if hasAlpha(color) { text += " / \(alphaText(color.a))" }
		return text + ")"
	}

	static func oklchText(_ color: LCHA) -> String {
		var text = String(format: "oklch(%.1f%% %.3f %.1f", clamp(color.l) * 100, max(color.c, 0), wrapHue(color.h))
		if (clamp(color.a) * 100).rounded() < 100 { text += " / \(alphaText(color.a))" }
		return text + ")"
	}

	// MARK: Parsing

	/// `parse` in OKLCH. oklch() text is kept as written (no trip through sRGB); grays keep `fallbackHue`.
	static func parseLCH(_ text: String, fallbackHue: Double = 0) -> LCHA? {
		let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		if trimmed.hasPrefix("oklch") {
			guard let open = trimmed.firstIndex(of: "("), let close = trimmed.lastIndex(of: ")"), open < close else { return nil }
			let inside = String(trimmed[trimmed.index(after: open)..<close].map { ",/".contains($0) ? " " : $0 })
			let parts = inside.split(whereSeparator: \.isWhitespace).map(String.init)
			guard parts.count == 3 || parts.count == 4, var lightness = number(parts[0], percentOf: 1),
						let chroma = number(parts[1], percentOf: 0.4), let h = hue(parts[2]) else { return nil }
			// A bare number above 1 is a percent ("62.7").
			if !parts[0].hasSuffix("%"), lightness > 1 { lightness /= 100 }
			var alpha = 1.0
			if parts.count == 4 {
				guard let value = number(parts[3], percentOf: 1) else { return nil }
				alpha = clamp(value)
			}
			return LCHA(l: clamp(lightness), c: max(chroma, 0), h: h, a: alpha)
		}
		guard let hsla = parse(trimmed) else { return nil }
		return lcha(from: rgb(from: hsla), alpha: hsla.a, fallbackHue: fallbackHue)
	}

	/// Reads "#rgb", "#rgba", "#rrggbb", "#rrggbbaa" (6 or 8 digits also without "#"), "hsl(…)",
	/// "hsla(…)" and "oklch(…)", with spaces or commas between the numbers. `fallbackHue` is the hue for grays.
	static func parse(_ text: String, fallbackHue: Double = 0) -> HSLA? {
		let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		if text.hasPrefix("#") { return parseHex(String(text.dropFirst()), fallbackHue: fallbackHue) }
		if text.count == 6 || text.count == 8, text.allSatisfy(\.isHexDigit) { return parseHex(text, fallbackHue: fallbackHue) }
		guard let open = text.firstIndex(of: "("), let close = text.lastIndex(of: ")"), open < close else { return nil }
		let name = text[..<open].trimmingCharacters(in: .whitespaces)
		let inside = String(text[text.index(after: open)..<close].map { ",/".contains($0) ? " " : $0 })
		let parts = inside.split(whereSeparator: \.isWhitespace).map(String.init)
		guard parts.count == 3 || parts.count == 4 else { return nil }
		var alpha = 1.0
		if parts.count == 4 {
			guard let value = number(parts[3], percentOf: 1) else { return nil }
			alpha = clamp(value)
		}
		switch name {
		case "hsl", "hsla":
			guard let h = hue(parts[0]), let s = number(parts[1], percentOf: 100), let l = number(parts[2], percentOf: 100)
			else { return nil }
			return HSLA(h: h, s: clamp(s / 100), l: clamp(l / 100), a: alpha)
		case "oklch":
			guard var lightness = number(parts[0], percentOf: 1), let chroma = number(parts[1], percentOf: 0.4),
						let h = hue(parts[2]) else { return nil }
			// A bare number above 1 is a percent ("62.7").
			if !parts[0].hasSuffix("%"), lightness > 1 { lightness /= 100 }
			let rgb = rgb(fromOKLCH: clamp(lightness), chroma: max(chroma, 0), hue: h)
			return hsl(from: rgb, fallbackHue: fallbackHue, alpha: alpha)
		default:
			return nil
		}
	}

	/// A number, or a percent of `percentOf`.
	private static func number(_ text: String, percentOf: Double) -> Double? {
		if text.hasSuffix("%") { return Double(text.dropLast()).map { $0 / 100 * percentOf } }
		return Double(text)
	}

	private static func hue(_ text: String) -> Double? {
		Double(text.hasSuffix("deg") ? String(text.dropLast(3)) : text).map(wrapHue)
	}

	private static func parseHex(_ digits: String, fallbackHue: Double) -> HSLA? {
		guard digits.allSatisfy(\.isHexDigit) else { return nil }
		var expanded = digits
		if digits.count == 3 || digits.count == 4 { expanded = digits.map { "\($0)\($0)" }.joined() }
		guard expanded.count == 6 || expanded.count == 8, let value = UInt64(expanded, radix: 16) else { return nil }
		let hasAlpha = expanded.count == 8
		let bits = hasAlpha ? value : value << 8 | 0xFF
		func channel(_ shift: UInt64) -> Double { Double((bits >> shift) & 0xFF) / 255 }
		return hsl(from: RGB(r: channel(24), g: channel(16), b: channel(8)), fallbackHue: fallbackHue, alpha: channel(0))
	}
}

// MARK: Color page

/// One horizontal slider: a gradient track (over a checkerboard, when it shows alpha) with a round thumb.
/// A touch moves the thumb to the finger and drags it from there.
final class GradientSlider: UIControl {
	/// From 0 to 1. Setting it moves the thumb but doesn't call `onChange`.
	var value: CGFloat = 0 { didSet { setNeedsLayout() } }
	/// Called as the finger moves the thumb, with the new value.
	var onChange: ((CGFloat) -> Void)?

	private static let thumbSize: CGFloat = 26
	private static let trackHeight: CGFloat = 14
	private let checker = CALayer()
	private let gradient = CAGradientLayer()
	private let thumb = UIView()

	init(checkered: Bool) {
		super.init(frame: .zero)
		checker.backgroundColor = ColorPageView.checkerboard.cgColor
		checker.isHidden = !checkered
		checker.cornerRadius = Self.trackHeight / 2
		checker.masksToBounds = true
		layer.addSublayer(checker)
		gradient.startPoint = CGPoint(x: 0, y: 0.5)
		gradient.endPoint = CGPoint(x: 1, y: 0.5)
		gradient.cornerRadius = Self.trackHeight / 2
		gradient.borderWidth = 0.5
		gradient.borderColor = UIColor.label.withAlphaComponent(0.25).cgColor
		layer.addSublayer(gradient)
		thumb.isUserInteractionEnabled = false
		thumb.backgroundColor = .white
		thumb.layer.cornerRadius = Self.thumbSize / 2
		thumb.layer.borderWidth = 0.5
		thumb.layer.borderColor = UIColor.black.withAlphaComponent(0.3).cgColor
		thumb.layer.shadowColor = UIColor.black.cgColor
		thumb.layer.shadowOpacity = 0.3
		thumb.layer.shadowRadius = 2
		thumb.layer.shadowOffset = CGSize(width: 0, height: 1)
		addSubview(thumb)
	}

	required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

	/// The track's colors, left to right.
	func setColors(_ colors: [UIColor]) {
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		gradient.colors = colors.map(\.cgColor)
		CATransaction.commit()
	}

	private var trackInset: CGFloat { Self.thumbSize / 2 }

	override func layoutSubviews() {
		super.layoutSubviews()
		let track = CGRect(x: trackInset, y: (bounds.height - Self.trackHeight) / 2,
											 width: max(bounds.width - 2 * trackInset, 1), height: Self.trackHeight)
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		checker.frame = track
		gradient.frame = track
		CATransaction.commit()
		thumb.bounds = CGRect(x: 0, y: 0, width: Self.thumbSize, height: Self.thumbSize)
		thumb.center = CGPoint(x: track.minX + min(max(value, 0), 1) * track.width, y: bounds.midY)
	}

	private func move(to touch: UITouch) {
		let width = max(bounds.width - 2 * trackInset, 1)
		value = min(max((touch.location(in: self).x - trackInset) / width, 0), 1)
		layoutIfNeeded()
		onChange?(value)
	}

	override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
		move(to: touch)
		return true
	}

	override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
		move(to: touch)
		return true
	}
}

/// The color picker page. The keyboard puts a full-size touch view underneath, so this view only
/// takes touches inside `controlsFrame`; the keyboard's own keys, such as ABC, work everywhere else.
final class ColorPageView: UIView {
	/// The color changed. Called with `formats`.
	var onChange: (([String]) -> Void)?
	/// The color as hex, hsl() and oklch() text.
	var formats: [String] {
		let hsla = color.hsla
		return [ColorMath.hexText(hsla), ColorMath.hslText(hsla), ColorMath.oklchText(color)]
	}
	/// Text color for the labels and buttons.
	var labelColor: UIColor = .label { didSet { updateColors() } }
	/// Where the page's controls go, in this view: the key area above the bottom row.
	var controlsFrame: CGRect = .zero { didSet { setNeedsLayout() } }

	/// Gray and white squares, tiled, for showing alpha.
	static let checkerboard: UIColor = {
		let square: CGFloat = 5
		let image = UIGraphicsImageRenderer(size: CGSize(width: square * 2, height: square * 2)).image { context in
			UIColor.white.setFill()
			context.fill(CGRect(x: 0, y: 0, width: square * 2, height: square * 2))
			UIColor(white: 0.8, alpha: 1).setFill()
			context.fill(CGRect(x: 0, y: 0, width: square, height: square))
			context.fill(CGRect(x: square, y: square, width: square, height: square))
		}
		return UIColor(patternImage: image)
	}()

	/// What the four sliders set. Each mode reads and writes `values`, four numbers from 0 to 1
	/// (alpha always last); the color itself is kept as OKLCH.
	enum Mode: Int, CaseIterable {
		case oklch, hsl, rgb

		var title: String { ["OKLCH", "HSL", "RGB"][rawValue] }
		var labels: [String] { [["L", "C", "H", "A"], ["H", "S", "L", "A"], ["R", "G", "B", "A"]][rawValue] }
		var names: [String] {
			[["Lightness", "Chroma", "Hue", "Alpha"], ["Hue", "Saturation", "Lightness", "Alpha"],
			 ["Red", "Green", "Blue", "Alpha"]][rawValue]
		}
		/// The slider that wraps around (hue), if any.
		var hueIndex: Int? { [2, 0, nil][rawValue] }
		/// One ‹ › step per slider, in slider units: 0.5% L, 0.002 C, 1° H, 1% S, L and alpha, 1/255 RGB.
		var steps: [Double] {
			let degree: Double = 1.0 / 360, byte: Double = 1.0 / 255
			switch self {
			case .oklch: return [0.005, 0.002 / ColorPageView.maxChroma, degree, 0.01]
			case .hsl: return [degree, 0.01, 0.01, 0.01]
			case .rgb: return [byte, byte, byte, 0.01]
			}
		}

		func values(of color: ColorMath.LCHA, hueFallback: Double) -> [Double] {
			switch self {
			case .oklch:
				return [color.l, min(color.c / ColorPageView.maxChroma, 1), ColorMath.wrapHue(color.h) / 360, color.a]
			case .hsl:
				let hsla = ColorMath.hsl(from: ColorMath.rgb(fromOKLCH: color.l, chroma: color.c, hue: color.h),
																 fallbackHue: hueFallback * 360, alpha: color.a)
				return [hsla.h / 360, hsla.s, hsla.l, hsla.a]
			case .rgb:
				let rgb = ColorMath.rgb(fromOKLCH: color.l, chroma: color.c, hue: color.h)
				return [rgb.r, rgb.g, rgb.b, color.a]
			}
		}

		/// `hueFallback` (degrees) is the hue grays keep.
		func color(from values: [Double], hueFallback: Double) -> ColorMath.LCHA {
			switch self {
			case .oklch:
				return ColorMath.LCHA(l: values[0], c: values[1] * ColorPageView.maxChroma, h: values[2] * 360, a: values[3])
			case .hsl:
				let hsla = ColorMath.HSLA(h: values[0] * 360, s: values[1], l: values[2], a: values[3])
				return ColorMath.lcha(from: ColorMath.rgb(from: hsla), alpha: values[3], fallbackHue: hueFallback)
			case .rgb:
				return ColorMath.lcha(from: ColorMath.RGB(r: values[0], g: values[1], b: values[2]), alpha: values[3],
															fallbackHue: hueFallback)
			}
		}
	}

	/// The most chroma the C slider offers.
	static let maxChroma = 0.4
	private var color = ColorMath.LCHA(l: 0, c: 0, h: 0, a: 1)
	private var mode = Mode.oklch
	/// The sliders' values in `mode`, kept apart from `color` so grays keep their HSL hue.
	private var values: [Double] = [0, 0, 0, 1]
	/// Never fully clear: iOS drops still taps where a keyboard draws nothing.
	private let backing = UIView()
	private let modeControl = UISegmentedControl(items: Mode.allCases.map(\.title))
	private let swatchChecker = UIView()
	private let swatchColor = UIView()
	private let sliders = [GradientSlider(checkered: false), GradientSlider(checkered: false),
												 GradientSlider(checkered: false), GradientSlider(checkered: true)]
	private let sliderLabels = (0..<4).map { _ -> UILabel in
		let label = UILabel()
		label.font = .systemFont(ofSize: 12, weight: .semibold)
		label.textAlignment = .center
		label.isUserInteractionEnabled = false
		return label
	}
	/// ‹ and › beside each slider: a tap nudges it one step, holding repeats faster and faster.
	private let nudgeButtons: [(down: UIButton, up: UIButton)] = (0..<4).map { _ in
		(UIButton(type: .system), UIButton(type: .system))
	}
	private var nudgeTimer: Timer?

	override init(frame: CGRect) {
		super.init(frame: frame)
		backing.backgroundColor = UIColor.black.withAlphaComponent(0.01)
		addSubview(backing)
		modeControl.selectedSegmentIndex = mode.rawValue
		modeControl.addAction(UIAction { [weak self] _ in
			guard let self, let mode = Mode(rawValue: modeControl.selectedSegmentIndex) else { return }
			setMode(mode)
		}, for: .valueChanged)
		addSubview(modeControl)
		swatchChecker.backgroundColor = Self.checkerboard
		swatchChecker.layer.cornerRadius = 10
		swatchChecker.layer.masksToBounds = true
		swatchChecker.layer.borderWidth = 0.5
		swatchChecker.layer.borderColor = UIColor.label.withAlphaComponent(0.25).cgColor
		swatchChecker.isUserInteractionEnabled = false
		swatchChecker.addSubview(swatchColor)
		addSubview(swatchChecker)

		for (index, slider) in sliders.enumerated() {
			slider.onChange = { [weak self] value in self?.sliderMoved(index, to: Double(value)) }
			addSubview(sliderLabels[index])
			addSubview(slider)
			for (button, direction) in [(nudgeButtons[index].down, -1.0), (nudgeButtons[index].up, 1.0)] {
				button.setImage(UIImage(systemName: direction < 0 ? "chevron.left" : "chevron.right"), for: .normal)
				button.addAction(UIAction { [weak self] _ in self?.startNudging(index, direction: direction) }, for: .touchDown)
				for event: UIControl.Event in [.touchUpInside, .touchUpOutside, .touchCancel] {
					button.addAction(UIAction { [weak self] _ in self?.stopNudging() }, for: event)
				}
				addSubview(button)
			}
		}
		updateColors()
		setMode(.oklch)
		load(from: "#9370db")
	}

	required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

	/// Sets the picker from a color written as "#rgb", "#rrggbb", "#rrggbbaa", "hsl(…)", "hsla(…)" or
	/// "oklch(…)". Returns false, leaving the picker as it was, if the text isn't one of those.
	@discardableResult func load(from text: String) -> Bool {
		guard let parsed = ColorMath.parseLCH(text, fallbackHue: color.h) else { return false }
		color = parsed
		values = mode.values(of: color, hueFallback: mode == .hsl ? values[0] : 0)
		refresh()
		return true
	}

	/// Shows `mode`'s sliders, set from the current color.
	private func setMode(_ mode: Mode) {
		let hueFallback = self.mode == .hsl ? values[0] : ColorMath.wrapHue(color.h) / 360
		self.mode = mode
		modeControl.selectedSegmentIndex = mode.rawValue
		values = mode.values(of: color, hueFallback: hueFallback)
		for index in sliders.indices {
			sliderLabels[index].text = mode.labels[index]
			sliders[index].accessibilityLabel = mode.names[index]
			nudgeButtons[index].down.accessibilityLabel = "\(mode.names[index]) down"
			nudgeButtons[index].up.accessibilityLabel = "\(mode.names[index]) up"
		}
		refresh()
	}

	// MARK: Touches

	override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
		guard controlsFrame.contains(point) else { return nil }
		return super.hitTest(point, with: event)
	}

	// MARK: Layout

	override func layoutSubviews() {
		super.layoutSubviews()
		backing.frame = controlsFrame
		let area = controlsFrame.insetBy(dx: 10, dy: 6)
		guard area.width > 0, area.height > 0 else { return }
		let gap: CGFloat = 8
		let modeHeight = min(30, area.height / 6)
		modeControl.frame = CGRect(x: area.minX, y: area.minY, width: area.width, height: modeHeight)
		let top = area.minY + modeHeight + gap
		let height = area.maxY - top
		let swatchWidth = min(72, area.width / 5)
		swatchChecker.frame = CGRect(x: area.minX, y: top, width: swatchWidth, height: height)
		swatchColor.frame = swatchChecker.bounds
		let labelWidth: CGFloat = 14
		let nudgeWidth = min(44, area.width / 10)
		let sliderX = swatchChecker.frame.maxX + gap
		let rowHeight = height / CGFloat(sliders.count)
		for (index, slider) in sliders.enumerated() {
			let y = top + CGFloat(index) * rowHeight
			sliderLabels[index].frame = CGRect(x: sliderX, y: y, width: labelWidth, height: rowHeight)
			nudgeButtons[index].down.frame = CGRect(x: sliderX + labelWidth, y: y, width: nudgeWidth, height: rowHeight)
			nudgeButtons[index].up.frame = CGRect(x: area.maxX - nudgeWidth, y: y, width: nudgeWidth, height: rowHeight)
			slider.frame = CGRect(x: sliderX + labelWidth + nudgeWidth, y: y,
														width: area.maxX - sliderX - labelWidth - 2 * nudgeWidth, height: rowHeight)
		}
	}

	// MARK: Updating

	private func updateColors() {
		sliderLabels.forEach { $0.textColor = labelColor.withAlphaComponent(0.7) }
		for pair in nudgeButtons { [pair.down, pair.up].forEach { $0.tintColor = labelColor } }
		modeControl.setTitleTextAttributes([.foregroundColor: labelColor], for: .normal)
	}

	/// One step now; after a short hold, repeats that grow up to 10 steps each.
	private func startNudging(_ index: Int, direction: Double) {
		stopNudging()
		nudge(index, by: direction * mode.steps[index])
		var ticks = 0
		nudgeTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
			MainActor.assumeIsolated {
				self?.nudgeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
					MainActor.assumeIsolated {
						guard let self else { return }
						ticks += 1
						self.nudge(index, by: direction * self.mode.steps[index] * min(1 + Double(ticks) / 8, 10))
					}
				}
			}
		}
	}

	private func stopNudging() {
		nudgeTimer?.invalidate()
		nudgeTimer = nil
	}

	/// Moves slider `index` by `delta` (slider units); hue wraps around, the others stop at the ends.
	private func nudge(_ index: Int, by delta: Double) {
		let value = values[index] + delta
		sliderMoved(index, to: index == mode.hueIndex ? value - floor(value) : min(max(value, 0), 1))
	}

	private func sliderMoved(_ index: Int, to value: Double) {
		values[index] = value
		color = mode.color(from: values, hueFallback: color.h)
		refresh()
	}

	/// Redraws the sliders, their tracks and the swatch for `values`, and reports the new formats.
	private func refresh() {
		for index in sliders.indices {
			sliders[index].value = CGFloat(values[index])
			sliders[index].setColors(trackColors(index))
		}
		swatchColor.backgroundColor = UIColor(color: color.hsla)
		onChange?(formats)
	}

	/// Slider `index`'s track: the color with that value swept from 0 to 1 (opaque, except on the
	/// alpha track). Several stops, since OKLCH and HSL steps aren't straight lines in sRGB. Hue
	/// tracks show colorful hues even for grays.
	private func trackColors(_ index: Int) -> [UIColor] {
		let stops = index == mode.hueIndex ? 12 : (index == 3 ? 1 : 8)
		return (0...stops).map { stop in
			var swept = values
			swept[index] = Double(stop) / Double(stops)
			if index != 3 { swept[3] = 1 }
			if index == mode.hueIndex {
				switch mode {
				case .oklch: swept[1] = max(swept[1], 0.3)
				case .hsl: swept[1] = max(swept[1], 0.5); swept[2] = min(max(swept[2], 0.25), 0.75)
				case .rgb: break
				}
			}
			return UIColor(color: mode.color(from: swept, hueFallback: color.h).hsla)
		}
	}
}

private extension UIColor {
	convenience init(color: ColorMath.HSLA) {
		let rgb = ColorMath.rgb(from: color)
		self.init(red: ColorMath.clamp(rgb.r), green: ColorMath.clamp(rgb.g), blue: ColorMath.clamp(rgb.b),
							alpha: ColorMath.clamp(color.a))
	}
}
