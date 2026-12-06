//
//  KeyFont.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The fonts the keys and the suggestion bar use, each a family and a size scale picked in the
//  app (Keyboard tab › Fonts). Source Code Pro ships in both bundles (SIL Open Font License)
//  and is registered for this process on first use, so nothing needs installing.
//

import CoreText
import UIKit

nonisolated enum KeyFont: String, CaseIterable {
	case americanTypewriter, sourceCodePro, system, menlo, avenirNext, georgia

	var title: String {
		switch self {
		case .americanTypewriter: "American Typewriter"
		case .sourceCodePro: "Source Code Pro"
		case .system: "System (SF Pro)"
		case .menlo: "Menlo"
		case .avenirNext: "Avenir Next"
		case .georgia: "Georgia"
		}
	}

	private var family: String? {
		switch self {
		case .americanTypewriter: "American Typewriter"
		case .sourceCodePro: "Source Code Pro"
		case .system: nil
		case .menlo: "Menlo"
		case .avenirNext: "Avenir Next"
		case .georgia: "Georgia"
		}
	}

	/// The font at `size` in the family's nearest weight. Falls back to the system font.
	func font(ofSize size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
		guard let family else { return .systemFont(ofSize: size, weight: weight) }
		Self.registerBundledFonts
		var attributes: [UIFontDescriptor.AttributeName: Any] = [.family: family, .traits: [UIFontDescriptor.TraitKey.weight: weight]]
		if self == .sourceCodePro {
			// A variable font: set its weight axis ("wght", 200 to 900) directly.
			attributes[UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)] = [0x7767_6874: Self.cssWeight(weight)]
		}
		let descriptor = UIFontDescriptor(fontAttributes: attributes)
		let font = UIFont(descriptor: descriptor, size: size)
		return font.familyName == family ? font : .systemFont(ofSize: size, weight: weight)
	}

	/// UIKit's weight as a CSS weight (regular 400, bold 700).
	private static func cssWeight(_ weight: UIFont.Weight) -> Int {
		let steps: [(UIFont.Weight, Int)] = [(.ultraLight, 200), (.thin, 250), (.light, 300), (.regular, 400),
			(.medium, 500), (.semibold, 600), (.bold, 700), (.heavy, 800), (.black, 900)]
		return steps.min { abs($0.0.rawValue - weight.rawValue) < abs($1.0.rawValue - weight.rawValue) }!.1
	}

	/// Registers the fonts shipped in the bundle (Source Code Pro as variable fonts: every
	/// weight, roman and italic), once.
	private static let registerBundledFonts: Void = {
		for name in ["SourceCodePro", "SourceCodePro-Italic"] {
			for bundle in [Bundle.main, Bundle(for: BundleToken.self)] {
				if let url = bundle.url(forResource: name, withExtension: "ttf") {
					CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
					break
				}
			}
		}
	}()

	private final class BundleToken {}
}

/// A font choice for one part of the keyboard: family and size scale.
nonisolated struct KeyFontChoice: Equatable {
	var font: KeyFont
	/// 0.25 to 3 times the built-in sizes (the app's slider covers 0.5–1.5; more is typed).
	static let scaleLimits = 0.25...3.0
	/// Within `scaleLimits`.
	var scale: Double

	static let `default` = KeyFontChoice(font: .americanTypewriter, scale: 1)

	func font(ofSize size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
		font.font(ofSize: size * scale, weight: weight)
	}

	/// The keys' and the suggestion bar's choices, from App Group defaults.
	static func load(_ part: Part) -> KeyFontChoice {
		let defaults = SharedSettings.defaults
		let font = (defaults?.string(forKey: part.rawValue + "Font")).flatMap(KeyFont.init(rawValue:)) ?? Self.default.font
		let scale = defaults?.object(forKey: part.rawValue + "FontScale") as? Double ?? 1
		return KeyFontChoice(font: font, scale: min(max(scale, Self.scaleLimits.lowerBound), Self.scaleLimits.upperBound))
	}

	enum Part: String { case keys, bar }
}
