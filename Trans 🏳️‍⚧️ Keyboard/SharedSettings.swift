//
//  SharedSettings.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Shared by the container app and the keyboard extension. The app writes
//  settings into the App Group defaults; the keyboard reads them when it appears.
//

import CoreGraphics
import Foundation

nonisolated enum SharedSettings {
	/// Must match the App Group in both targets' entitlements.
	static let appGroup = "group.com.testproject.UnwatchedUITests"
	
	static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }
	
	/// Darwin notification the app posts after saving, so a keyboard that is up reloads live.
	static let changedNotification = appGroup + ".changed"
	
	static func postChange() {
		CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
																				 CFNotificationName(changedNotification as CFString), nil, nil, true)
	}
	
	/// Darwin notification the keyboard posts after flipping a toggle on its tools page,
	/// so the app's switches follow.
	/// The app asks the keyboard to show a page (`requestedPage`), when one of its own fields
	/// wants one: the emoji field of Emoji for words gets the emoji page.
	static let pageRequestNotification = appGroup + ".pageRequest"
	
	/// "letters" or "emoji".
	static var requestedPage: String? {
		get { defaults?.string(forKey: "requestedPage") }
		set { defaults?.set(newValue, forKey: "requestedPage") }
	}
	
	static func requestPage(_ page: String) {
		requestedPage = page
		CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
																				 CFNotificationName(pageRequestNotification as CFString), nil, nil, true)
	}
	
	static let keyboardChangedNotification = appGroup + ".keyboardChanged"
	
	static func postKeyboardChange() {
		CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
																				 CFNotificationName(keyboardChangedNotification as CFString), nil, nil, true)
	}
	
	/// Words the user added. Glide typing and suggestions treat them as known words.
	static var customWords: [String] {
		get { defaults?.stringArray(forKey: "customWords") ?? [] }
		set { defaults?.set(newValue, forKey: "customWords") }
	}
	
	/// Double-tapping space types ". ". On unless turned off.
	static var doubleSpacePeriod: Bool {
		get { defaults?.object(forKey: "doubleSpacePeriod") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "doubleSpacePeriod") }
	}
	
	/// The keyboard uses the light theme in light mode and the main one in dark mode.
	static var autoTheme: Bool {
		get { defaults?.object(forKey: "autoTheme") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "autoTheme") }
	}
	
	/// Where the bottom row's tools key sits beside space. Right unless changed.
	/// A side panel's width in design px (the keyboard is 1320 wide); 250 unless changed.
	static func sidePanelWidth(right: Bool) -> Double {
		defaults?.object(forKey: right ? "rightPanelWidth" : "leftPanelWidth") as? Double ?? (right ? 160 : 140)
	}
	
	/// Theme files imported in the app (`ThemePresets.addImported`), listed with the presets.
	static var importedThemes: [KeyboardTheme] {
		get { (defaults?.data(forKey: "importedThemes")).flatMap { try? JSONDecoder().decode([KeyboardTheme].self, from: $0) } ?? [] }
		set { defaults?.set(try? JSONEncoder().encode(newValue), forKey: "importedThemes") }
	}

	static func setSidePanelWidth(_ width: Double, right: Bool) {
		defaults?.set(width, forKey: right ? "rightPanelWidth" : "leftPanelWidth")
	}
	
	/// Leaving emoji search (its ✕, or return) goes to the letters instead of back to the emoji.
	static var emojiSearchExitsToLetters: Bool {
		get { defaults?.object(forKey: "emojiSearchExitsToLetters") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "emojiSearchExitsToLetters") }
	}
	
	/// Sliding right from ⌫ deletes forward (⌫ then deletes on release, not on touch down).
	static var backspaceSwipeDeletesForward: Bool {
		get { defaults?.bool(forKey: "backspaceSwipeDeletesForward") ?? false }
		set { defaults?.set(newValue, forKey: "backspaceSwipeDeletesForward") }
	}
	
	/// A row of tool keys above the top letter row (`ToolLayout.Area.topRow`), on every page.
	static var topToolRow: Bool {
		get { defaults?.object(forKey: "topToolRow") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "topToolRow") }
	}
	
	/// The suggestion bar and the top tool row swap: tools at the very top, the bar above the letters.
	/// Only with `topToolRow` on.
	static var topRowFlipped: Bool {
		get { defaults?.object(forKey: "topRowFlipped") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "topRowFlipped") }
	}


	/// Distance (pt) from the keyboard's top to notices ("Writer", an emoji's name): the slider's 0–50,
	/// and typed values up to `noticeTopLimits`.
	static let noticeTopRange = 0.0...50.0
	static let noticeTopLimits = 0.0...1000.0
	static var noticeTop: Double {
		get { min(max(defaults?.object(forKey: "noticeTop") as? Double ?? 1, noticeTopLimits.lowerBound), noticeTopLimits.upperBound) }
		set { defaults?.set(newValue, forKey: "noticeTop") }
	}

	/// Keeps a sample notice up at the keyboard's top, to place and color it (the Theme tab's test toggle).
	static var noticeTest: Bool {
		get { defaults?.bool(forKey: "noticeTest") ?? false }
		set { defaults?.set(newValue, forKey: "noticeTest") }
	}

	/// The keyboard's height in portrait (pt), suggestion bar included. 271 matches the stock
	/// keyboard on a 440 pt wide iPhone. Everything scales with it; Key size splits it between
	/// keys and bar.
	static let portraitHeightRange = 220...400
	/// What typing a height may set, past the slider's ends.
	static let portraitHeightLimits = 100...800
	static var portraitHeight: Int {
		get { min(max(defaults?.object(forKey: "portraitHeight") as? Int ?? 271, portraitHeightLimits.lowerBound), portraitHeightLimits.upperBound) }
		set { defaults?.set(newValue, forKey: "portraitHeight") }
	}
	
	/// Glide typing learns where your glides pass each letter and aims at that (`glideAim`).
	/// Off: glides use the keys' centers and learn nothing.
	static var glideAimEnabled: Bool {
		get { defaults?.object(forKey: "glideAimEnabled") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "glideAimEnabled") }
	}
	
	/// Milliseconds a notice ("Writer", an emoji's name) stays at the keyboard's top, 500–5000.
	static let noticeDurationRange = 500...5000
	static let noticeDurationLimits = 0...60000
	static var noticeDuration: Int {
		get { min(max(defaults?.object(forKey: "noticeDuration") as? Int ?? 1500, noticeDurationLimits.lowerBound), noticeDurationLimits.upperBound) }
		set { defaults?.set(newValue, forKey: "noticeDuration") }
	}
	
	/// Milliseconds before a key's alt menu (hold popup) opens, 0–1000: holding the key, or
	/// resting on it during a 123 slide.
	static let altMenuDelayLimits = 0...10000
	static var altMenuDelay: Int {
		get { min(max(defaults?.object(forKey: "altMenuDelay") as? Int ?? 350, altMenuDelayLimits.lowerBound), altMenuDelayLimits.upperBound) }
		set { defaults?.set(newValue, forKey: "altMenuDelay") }
	}
	
	/// How many suggestions the bar shows, 3 (Gboard's) to 5.
	static var suggestionCount: Int {
		get { min(max(defaults?.object(forKey: "suggestionCount") as? Int ?? 3, 3), 5) }
		set { defaults?.set(newValue, forKey: "suggestionCount") }
	}
	
	static var toolsKeySide: ToolsKeySide {
		get { defaults?.string(forKey: "toolsKeySide").flatMap(ToolsKeySide.init) ?? .left }
		set { defaults?.set(newValue.rawValue, forKey: "toolsKeySide") }
	}
	
	/// Typing an opening bracket or quote also types its partner, with the cursor between.
	/// Terminal mode (its tool key): arrows type escape sequences, and the bar gets an Esc key.
	static var terminalMode: Bool {
		get { defaults?.bool(forKey: "terminalMode") ?? false }
		set { defaults?.set(newValue, forKey: "terminalMode") }
	}
	
	static var autoPair: Bool {
		get { defaults?.object(forKey: "autoPair") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "autoPair") }
	}
	
	/// TEMP: the keyboard writes a debug log (it includes typed text). Off unless turned on.
	static var debugLogging: Bool {
		get { defaults?.bool(forKey: "debugLogging") ?? false }
		set {
			defaults?.set(newValue, forKey: "debugLogging")
			if !newValue, let url = debugLogURL { try? FileManager.default.removeItem(at: url) }
		}
	}
	
	/// While debug logging is on, the keyboard draws a green dot at each touch. On unless turned off.
	static var debugTapDots: Bool {
		get { defaults?.object(forKey: "debugTapDots") as? Bool ?? true }
		set { defaults?.set(newValue, forKey: "debugTapDots") }
	}
	
	/// TEMP debug: the keyboard posts this for each touch it gets, so the app can count them.
	static let debugTapNotification = appGroup + ".debugTap"
	
	static func postDebugTap() {
		CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
																				 CFNotificationName(debugTapNotification as CFString), nil, nil, true)
	}
	
	/// Readable with `devicectl device copy from` (only Library, Documents and tmp are copyable).
	static var debugLogURL: URL? {
		FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
			.appendingPathComponent("Library/debug.log")
	}
	
	/// Shows developer keys (tab, brackets…) in the suggestion bar when it has no suggestions.
	static var devRow: Bool {
		get { defaults?.bool(forKey: "devRow") ?? false }
		set { defaults?.set(newValue, forKey: "devRow") }
	}

	/// Auto-close after developer mode turns on or off: turning it on turns auto-close on and
	/// remembers what auto-close was; turning it off puts that back.
	static func autoPair(afterDevMode on: Bool, current: Bool) -> Bool {
		if on {
			defaults?.set(current, forKey: "autoPairBeforeDevMode")
			return true
		}
		return defaults?.object(forKey: "autoPairBeforeDevMode") as? Bool ?? current
	}
	
	/// Shows the landscape tool panels at the keyboard's sides in portrait too.
	static var sidePanelsInPortrait: Bool {
		get { defaults?.bool(forKey: "sidePanelsInPortrait") ?? false }
		set { defaults?.set(newValue, forKey: "sidePanelsInPortrait") }
	}
	
	/// Set by the keyboard once it runs with Full Access (only then can it write here), so the
	/// app can hide its setup steps. It stays set if Full Access is later turned off.
	static var keyboardHasFullAccess: Bool {
		get { defaults?.bool(forKey: "keyboardHasFullAccess") ?? false }
		set { defaults?.set(newValue, forKey: "keyboardHasFullAccess") }
	}
	
	/// Spelling dictionary for autocorrect and suggestions, a UITextChecker language code.
	static var dictionaryLanguage: String {
		get { defaults?.string(forKey: "dictionaryLanguage") ?? "en_AU" }
		set { defaults?.set(newValue, forKey: "dictionaryLanguage") }
	}
	
	/// Emoji typed from the keyboard's emoji page, most recent first. Written with Full Access.
	static var recentEmoji: [String] {
		get { defaults?.stringArray(forKey: "recentEmoji") ?? [] }
		set { defaults?.set(newValue, forKey: "recentEmoji") }
	}
	
	/// Edited tool layouts (`ToolLayout.Area` raw value → text). Missing areas use the default.
	static var toolLayout: [String: String] {
		get { defaults?.dictionary(forKey: "toolLayout") as? [String: String] ?? CodeDefaults.toolLayout }
		set { defaults?.set(newValue, forKey: "toolLayout") }
	}
	
	/// The user's own emoji suggestions, by lowercase word. Shown before the built-in ones.
	static var customEmoji: [String: [String]] {
		get { defaults?.dictionary(forKey: "customEmoji") as? [String: [String]] ?? [:] }
		set { defaults?.set(newValue, forKey: "customEmoji") }
	}
	
	/// The symbols page's recents, most recent first.
	static var recentSymbols: [String] {
		get { defaults?.stringArray(forKey: "recentSymbols") ?? [] }
		set { defaults?.set(newValue, forKey: "recentSymbols") }
	}
	
	/// Skin tone for suggested people and hand emoji: 0 none (yellow), 1 lightest … 5 darkest.
	static var skinTone: Int {
		get { defaults?.integer(forKey: "skinTone") ?? 0 }
		set { defaults?.set(newValue, forKey: "skinTone") }
	}
	
	/// Word pairs the keyboard learned from typing, "first next" → count, for next-word
	/// suggestions. The keyboard writes it only with Full Access.
	static var learnedPairs: [String: Int] {
		get { defaults?.dictionary(forKey: "learnedPairs") as? [String: Int] ?? [:] }
		set { defaults?.set(newValue, forKey: "learnedPairs") }
	}
	
	/// Words the user commits, word → uses. Glide and taps rank them up; 3+ uses make an
	/// unknown word glide-able and count as spelled right. Written only with Full Access.
	static var learnedWords: [String: Int] {
		get { defaults?.dictionary(forKey: "learnedWords") as? [String: Int] ?? [:] }
		set { defaults?.set(newValue, forKey: "learnedWords") }
	}
	
	/// Glide results the user corrected, word → misses. Glide ranks them down a little;
	/// each real use of the word takes one miss away.
	static var missedWords: [String: Int] {
		get { defaults?.dictionary(forKey: "missedWords") as? [String: Int] ?? [:] }
		set { defaults?.set(newValue, forKey: "missedWords") }
	}
	
	/// Words removed from suggestions (held in the bar, like Gboard), lowercase. Never suggested.
	static var blockedWords: [String] {
		get { defaults?.stringArray(forKey: "blockedWords") ?? [] }
		set { defaults?.set(newValue, forKey: "blockedWords") }
	}
	
	/// Where the user taps (or glides through) each key, learned from typing, one set per layout.
	static func keyAim(_ layout: KeyAim.Layout, _ kind: KeyAim.Kind = .tap) -> KeyAim {
		defaults?.data(forKey: layout.key(kind)).flatMap { try? JSONDecoder().decode(KeyAim.self, from: $0) } ?? KeyAim()
	}
	
	static func setKeyAim(_ aim: KeyAim, for layout: KeyAim.Layout, _ kind: KeyAim.Kind = .tap) {
		defaults?.set(try? JSONEncoder().encode(aim), forKey: layout.key(kind))
	}
	
	/// JavaScript run by the keyboard's format key: the app's last copy of the script file
	/// (see `FormatScript`). `nil` uses the bundled format.js.
	static var formatScript: String? {
		get { defaults?.string(forKey: "formatScript") }
		set { defaults?.set(newValue, forKey: "formatScript") }
	}
	
	/// Bookmark to the format script's file, made by the app.
	static var formatScriptBookmark: Data? {
		get { defaults?.data(forKey: "formatScriptBookmark") }
		set { defaults?.set(newValue, forKey: "formatScriptBookmark") }
	}
	
	/// True when the user picked the script file in Files, rather than the app's own.
	static var formatScriptPicked: Bool {
		get { defaults?.bool(forKey: "formatScriptPicked") ?? false }
		set { defaults?.set(newValue, forKey: "formatScriptPicked") }
	}
}

nonisolated struct KeyboardTheme: Codable, Equatable {
	/// Saved as a hex code: "#1e1e2e" (opaque) or "#1e1e2e88" (with alpha). Older themes saved
	/// {red, green, blue, alpha} objects, which still load.
	struct RGBA: Codable, Equatable {
		var red: Double
		var green: Double
		var blue: Double
		var alpha: Double
		
		init(red: Double, green: Double, blue: Double, alpha: Double) {
			self.red = red; self.green = green; self.blue = blue; self.alpha = alpha
		}
		
		/// "#rgb", "#rgba", "#rrggbb" or "#rrggbbaa" (the "#" optional).
		init?(hex: String) {
			var digits = hex.trimmingCharacters(in: .whitespaces)
			if digits.hasPrefix("#") { digits.removeFirst() }
			if digits.count == 3 || digits.count == 4 { digits = String(digits.flatMap { [$0, $0] }) }
			guard digits.count == 6 || digits.count == 8, let value = UInt64(digits, radix: 16) else { return nil }
			let channels = digits.count == 8 ? value : value << 8 | 0xFF
			func channel(_ shift: UInt64) -> Double { Double((channels >> shift) & 0xFF) / 255 }
			self.init(red: channel(24), green: channel(16), blue: channel(8), alpha: channel(0))
		}
		
		var hex: String {
			func byte(_ value: Double) -> String {
				let byte = Int((min(max(value, 0), 1) * 255).rounded())
				return (byte < 16 ? "0" : "") + String(byte, radix: 16)
			}
			return "#" + byte(red) + byte(green) + byte(blue) + (alpha >= 1 ? "" : byte(alpha))
		}
		
		private enum CodingKeys: String, CodingKey { case red, green, blue, alpha }
		
		init(from decoder: Decoder) throws {
			if let text = try? decoder.singleValueContainer().decode(String.self) {
				guard let color = RGBA(hex: text) else {
					throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
																									debugDescription: "Not a hex color: \(text)"))
				}
				self = color
				return
			}
			let container = try decoder.container(keyedBy: CodingKeys.self)
			self.init(red: try container.decode(Double.self, forKey: .red), green: try container.decode(Double.self, forKey: .green),
								blue: try container.decode(Double.self, forKey: .blue), alpha: try container.decode(Double.self, forKey: .alpha))
		}
		
		func encode(to encoder: Encoder) throws {
			var container = encoder.singleValueContainer()
			try container.encode(hex)
		}
	}
	
	enum GlassStyle: String, Codable, CaseIterable {
		case regular
		case clear
		/// Solid keys, no glass. Tints are drawn at full opacity.
		case flat
	}
	
	/// Tint for letter, number, symbol and space keys. `nil` keeps neutral glass.
	var letterKey: RGBA?
	/// Tint for shift, backspace, layer, globe and return keys. `nil` keeps neutral glass.
	var specialKey: RGBA?
	/// Key label color. `nil` follows the system label color (light/dark).
	var label: RGBA?
	var glass: GlassStyle = .regular
	/// Key height relative to stock, 0.9...1.1; the suggestion bar gives or takes the space,
	/// since iOS keeps third-party keyboards at a fixed height. Optional for older themes.
	var keySize: Double?
	/// Glide trail color. `nil` uses the special-key color, else the system accent.
	var trail: RGBA?
	/// Letter-key outline in the flat style, like Gboard's key borders. `nil` draws none.
	var border: RGBA?
	/// Special-key outline in the flat style. `nil` draws none.
	var specialBorder: RGBA?
	/// Outline thickness in points, per border. `nil` uses `defaultBorderWidth`.
	var borderWidth: Double?
	var specialBorderWidth: Double?
	/// Tool keys (arrows, copy, paste…). `nil` fields follow the special keys.
	var toolKey: RGBA?
	var toolBorder: RGBA?
	var toolBorderWidth: Double?
	
	/// Which of the three key looks a key uses.
	enum KeyKind { case letter, special, tool }
	
	func keyColor(_ kind: KeyKind) -> RGBA? {
		switch kind {
		case .letter: letterKey
		case .special: specialKey
		case .tool: toolKey ?? specialKey
		}
	}
	
	func border(_ kind: KeyKind) -> RGBA? {
		switch kind {
		case .letter: border
		case .special: specialBorder
		case .tool: toolBorder ?? specialBorder
		}
	}
	
	/// Key sizes typing may set (the slider is 0.9–1.1). Past about 1.11 the bar is at its 75 px
	/// minimum, so bigger does nothing more.
	static let keySizeLimits = 0.5...1.5
	
	func borderWidth(_ kind: KeyKind) -> Double {
		let width = switch kind {
		case .letter: borderWidth
		case .special: specialBorderWidth
		// With its own border color off, a tool key's border is the special keys' in color and width.
		case .tool: toolBorder == nil ? specialBorderWidth : toolBorderWidth ?? specialBorderWidth
		}
		return width ?? Self.defaultBorderWidth
	}
	/// Glide trail thickness in points. Optional so themes saved before it existed still decode.
	var trailWidth: Double?
	
	/// Background of the picked option in a held key's popup (".com", accents). `nil` uses `defaultAccent`.
	var accent: RGBA?
	/// Background of key popups: the held key's options and the tap preview. `nil` keeps the
	/// system material (held keys) and the letter-key color (tap preview).
	var popup: RGBA?
	/// Background of notices at the keyboard's top, its alpha is the opacity. `nil` uses the system background at 85%.
	var notice: RGBA?
	/// The bar's tools button: an SF Symbol name, or one character of text. `nil` uses `defaultToolsIcon`.
	var toolsIcon: String?
	/// The theme's name, shown in the app and saved in theme files ("Catppuccin Mocha").
	var name: String?
	
	/// ⚧ drawn as text, not emoji.
	static let defaultToolsIcon = "\u{26A7}\u{FE0E}"
	/// The tools button's icon before it moved to the bar.
	static let slidersToolsIcon = "slider.horizontal.3"
	static let defaultTrailWidth = 7.0
	static let defaultBorderWidth = 1.0
	/// Medium purple, #9370DB.
	static let defaultAccent = RGBA(red: 0x93 / 255, green: 0x70 / 255, blue: 0xDB / 255, alpha: 1)
	
	private static let defaultsKey = "keyboardTheme"
	
	static let transFlag = KeyboardTheme(
		letterKey: RGBA(red: 0.357, green: 0.808, blue: 0.980, alpha: 0.35),
		specialKey: RGBA(red: 0.961, green: 0.663, blue: 0.722, alpha: 0.45),
		label: RGBA(red: 1, green: 1, blue: 1, alpha: 1)
	)
	
	static func load() -> KeyboardTheme {
		let data = SharedSettings.defaults?.data(forKey: defaultsKey) ?? Data(CodeDefaults.darkThemeJSON.utf8)
		guard let theme = try? JSONDecoder().decode(KeyboardTheme.self, from: data) else { return KeyboardTheme() }
		return theme
	}
	
	func save() {
		guard let data = try? JSONEncoder().encode(self) else { return }
		SharedSettings.defaults?.set(data, forKey: Self.defaultsKey)
	}
	
	private static let lightDefaultsKey = "keyboardThemeLight"
	
	/// The theme for light mode when `SharedSettings.autoTheme` is on; nil until one is set.
	/// The main theme (`load`) is the dark one then.
	static func loadLight() -> KeyboardTheme? {
		let data = SharedSettings.defaults?.data(forKey: lightDefaultsKey) ?? Data(CodeDefaults.lightThemeJSON.utf8)
		return try? JSONDecoder().decode(KeyboardTheme.self, from: data)
	}
	
	func saveLight() {
		guard let data = try? JSONEncoder().encode(self) else { return }
		SharedSettings.defaults?.set(data, forKey: Self.lightDefaultsKey)
	}
	
	/// The theme the keyboard shows: the light one in light mode when switching by appearance,
	/// with the main theme's key size and tools icon (layout, not colors), else the main one.
	static func current(dark: Bool) -> KeyboardTheme {
		let main = load()
		guard SharedSettings.autoTheme, !dark, var light = loadLight() else { return main }
		light.keySize = main.keySize
		light.toolsIcon = main.toolsIcon
		return light
	}
}

/// Where the user really taps each key, as an offset from the key's center (design px).
/// Everything the keyboard has learned plus the user's words, as one JSON document the app
/// shows for editing.
nonisolated struct LearnedData: Codable {
	var customWords: [String]
	var learnedWords: [String: Int]
	var learnedPairs: [String: Int]
	var missedWords: [String: Int]
	/// Words removed from suggestions; never suggested again.
	var blockedWords: [String] = []
	/// Tap aim in portrait without side panels; the other layouts have their own.
	var keyAim: KeyAim
	var keyAimSidePanels = KeyAim()
	var keyAimLandscape = KeyAim()
	/// Where glides pass each letter, per layout (offsets only).
	var glideAim = KeyAim()
	var glideAimSidePanels = KeyAim()
	var glideAimLandscape = KeyAim()
	var recentEmoji: [String]
	
	/// The fields, each edited on its own in the app.
	enum Part: String, CaseIterable, Hashable {
		case customWords, learnedWords, learnedPairs, missedWords, blockedWords, keyAim, keyAimSidePanels, keyAimLandscape,
				 glideAim, glideAimSidePanels, glideAimLandscape, recentEmoji
		
		/// The layout and kind of aim this part holds, if it is one.
		var aim: (layout: KeyAim.Layout, kind: KeyAim.Kind)? {
			for kind in KeyAim.Kind.allCases {
				if let layout = KeyAim.Layout.allCases.first(where: { $0.key(kind) == rawValue }) { return (layout, kind) }
			}
			return nil
		}
		var aimLayout: KeyAim.Layout? { aim?.layout }
	}
	
	subscript(aim layout: KeyAim.Layout, kind kind: KeyAim.Kind = .tap) -> KeyAim {
		get {
			switch (kind, layout) {
			case (.tap, .portrait): keyAim
			case (.tap, .sidePanels): keyAimSidePanels
			case (.tap, .landscape): keyAimLandscape
			case (.glide, .portrait): glideAim
			case (.glide, .sidePanels): glideAimSidePanels
			case (.glide, .landscape): glideAimLandscape
			}
		}
		set {
			switch (kind, layout) {
			case (.tap, .portrait): keyAim = newValue
			case (.tap, .sidePanels): keyAimSidePanels = newValue
			case (.tap, .landscape): keyAimLandscape = newValue
			case (.glide, .portrait): glideAim = newValue
			case (.glide, .sidePanels): glideAimSidePanels = newValue
			case (.glide, .landscape): glideAimLandscape = newValue
			}
		}
	}
	
	/// Every aim set, by kind then layout, for the app's pictures.
	var keyAims: [KeyAim.Kind: [KeyAim.Layout: KeyAim]] {
		Dictionary(uniqueKeysWithValues: KeyAim.Kind.allCases.map { kind in
			(kind, Dictionary(uniqueKeysWithValues: KeyAim.Layout.allCases.map { ($0, self[aim: $0, kind: kind]) }))
		})
	}
	
	static func load() -> LearnedData {
		var data = LearnedData(customWords: SharedSettings.customWords, learnedWords: SharedSettings.learnedWords,
													 learnedPairs: SharedSettings.learnedPairs, missedWords: SharedSettings.missedWords,
													 keyAim: KeyAim(), recentEmoji: SharedSettings.recentEmoji)
		data.blockedWords = SharedSettings.blockedWords
		for kind in KeyAim.Kind.allCases {
			for layout in KeyAim.Layout.allCases { data[aim: layout, kind: kind] = SharedSettings.keyAim(layout, kind) }
		}
		return data
	}
	
	func save() {
		SharedSettings.customWords = customWords
		SharedSettings.learnedWords = learnedWords
		SharedSettings.learnedPairs = learnedPairs
		SharedSettings.missedWords = missedWords
		SharedSettings.blockedWords = blockedWords
		for kind in KeyAim.Kind.allCases {
			for layout in KeyAim.Layout.allCases { SharedSettings.setKeyAim(self[aim: layout, kind: kind], for: layout, kind) }
		}
		SharedSettings.recentEmoji = recentEmoji
	}
	
	var json: String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
	}
	
	/// Each part as text to edit: a word per line, or a word and its count per line. Key aims
	/// stay JSON, one key per line, showing its offsets.
	var parts: [Part: String] {
		var parts: [Part: String] = [
			.customWords: customWords.joined(separator: "\n"),
			.learnedWords: Self.lines(learnedWords),
			.learnedPairs: Self.lines(learnedPairs),
			.missedWords: Self.lines(missedWords),
			.blockedWords: blockedWords.joined(separator: "\n"),
			.recentEmoji: recentEmoji.joined(separator: "\n"),
		]
		for part in Part.allCases {
			if let aim = part.aim { parts[part] = Self.json(self[aim: aim.layout, kind: aim.kind].offsets) }
		}
		return parts
	}
	
	private static func lines(_ counts: [String: Int]) -> String {
		counts.keys.sorted().map { "\($0) \(counts[$0]!)" }.joined(separator: "\n")
	}
	
	private static func json(_ offsets: [String: [Double]]) -> String {
		func compact(_ value: Any) -> String {
			(try? JSONSerialization.data(withJSONObject: value, options: [.withoutEscapingSlashes, .fragmentsAllowed]))
				.flatMap { String(data: $0, encoding: .utf8) } ?? "null"
		}
		guard !offsets.isEmpty else { return "{}" }
		return "{\n" + offsets.keys.sorted().map { compact($0) + ": " + compact(offsets[$0]!) }
			.joined(separator: ",\n") + "\n}"
	}
	
	struct PartError: LocalizedError {
		let part: Part
		let line: String?
		var errorDescription: String? {
			if let line { return "\(part.rawValue): \"\(line)\" needs a word, a space and a count" }
			return "\(part.rawValue) isn't valid JSON"
		}
	}
	
	/// From the app's separate fields. Throws naming the first field that doesn't parse. A field
	/// that starts with [ or { is read as JSON, as older versions showed it.
	init(parts: [Part: String]) throws {
		func entries(_ part: Part) -> [String] {
			(parts[part] ?? "").split(whereSeparator: \.isNewline)
				.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
		}
		func jsonValue<T: Decodable>(_ part: Part, _ type: T.Type) throws -> T? {
			let text = (parts[part] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
			guard text.hasPrefix("[") || text.hasPrefix("{") else { return nil }
			do { return try JSONDecoder().decode(T.self, from: Data(text.utf8)) } catch { throw PartError(part: part, line: nil) }
		}
		func words(_ part: Part) throws -> [String] {
			try jsonValue(part, [String].self) ?? entries(part)
		}
		func counts(_ part: Part) throws -> [String: Int] {
			if let value = try jsonValue(part, [String: Int].self) { return value }
			var counts: [String: Int] = [:]
			for line in entries(part) {
				// The count is after the last space: pairs have a space of their own.
				guard let space = line.lastIndex(of: " "), let count = Int(line[line.index(after: space)...]) else {
					throw PartError(part: part, line: line)
				}
				counts[line[..<space].trimmingCharacters(in: .whitespaces)] = count
			}
			return counts
		}
		self.init(customWords: try words(.customWords), learnedWords: try counts(.learnedWords),
							learnedPairs: try counts(.learnedPairs), missedWords: try counts(.missedWords),
							keyAim: KeyAim(), recentEmoji: try words(.recentEmoji))
		blockedWords = try words(.blockedWords).map { $0.lowercased() }
		for part in Part.allCases {
			guard let aim = part.aim else { continue }
			// A missing field (older copies of the app) keeps that layout empty.
			guard parts[part] != nil else { continue }
			guard let offsets = try jsonValue(part, [String: [Double]].self) else { throw PartError(part: part, line: nil) }
			self[aim: aim.layout, kind: aim.kind] = KeyAim(offsets: offsets)
		}
	}
	
	init(customWords: [String], learnedWords: [String: Int], learnedPairs: [String: Int],
			 missedWords: [String: Int], keyAim: KeyAim, recentEmoji: [String]) {
		self.customWords = customWords
		self.learnedWords = learnedWords
		self.learnedPairs = learnedPairs
		self.missedWords = missedWords
		self.keyAim = keyAim
		self.recentEmoji = recentEmoji
	}
	
	/// Files shared before recentEmoji existed still load.
	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		customWords = try container.decode([String].self, forKey: .customWords)
		learnedWords = try container.decode([String: Int].self, forKey: .learnedWords)
		learnedPairs = try container.decode([String: Int].self, forKey: .learnedPairs)
		missedWords = try container.decode([String: Int].self, forKey: .missedWords)
		blockedWords = try container.decodeIfPresent([String].self, forKey: .blockedWords) ?? []
		keyAim = try container.decode(KeyAim.self, forKey: .keyAim)
		keyAimSidePanels = try container.decodeIfPresent(KeyAim.self, forKey: .keyAimSidePanels) ?? KeyAim()
		keyAimLandscape = try container.decodeIfPresent(KeyAim.self, forKey: .keyAimLandscape) ?? KeyAim()
		glideAim = try container.decodeIfPresent(KeyAim.self, forKey: .glideAim) ?? KeyAim()
		glideAimSidePanels = try container.decodeIfPresent(KeyAim.self, forKey: .glideAimSidePanels) ?? KeyAim()
		glideAimLandscape = try container.decodeIfPresent(KeyAim.self, forKey: .glideAimLandscape) ?? KeyAim()
		recentEmoji = try container.decodeIfPresent([String].self, forKey: .recentEmoji) ?? []
	}
	
	/// Throws with a readable reason when the text isn't valid.
	init(json: String) throws {
		self = try JSONDecoder().decode(LearnedData.self, from: Data(json.utf8))
	}
}

/// The bottom row's tools key: left or right of space, or none (the bar's tools button stays).
nonisolated enum ToolsKeySide: String, CaseIterable {
	case left, right, off
}

nonisolated struct KeyAim: Codable {
	/// Each layout has its own aim: keys differ in size, and thumbs reach differently.
	enum Layout: CaseIterable {
		case portrait, sidePanels, landscape
		
		/// Its App Group key, also its learned-data field name.
		func key(_ kind: Kind) -> String {
			let base = kind == .tap ? "keyAim" : "glideAim"
			switch self {
			case .portrait: return base
			case .sidePanels: return base + "SidePanels"
			case .landscape: return base + "Landscape"
			}
		}
	}
	
	/// Taps learn a target and spread per key; glides learn where their paths pass each letter.
	enum Kind: CaseIterable { case tap, glide }
	
	/// Per key: [x, y] offset of the tap target from the key's center (design px), then
	/// [width, height] scale of its tap spread (1 is the default spread). Older entries have
	/// only the offset.
	var offsets: [String: [Double]] = [:]
	
	private static let rate = 0.05
	/// Spread learns slower: it needs many taps to settle.
	private static let spreadRate = 0.03
	/// A quarter of a key either way at most; past that a key grows instead of moving.
	private static let maxShift = (x: 28.0, y: 30.0)
	private static let scaleRange = 0.7...1.6
	
	func offset(for key: String) -> CGPoint {
		guard let value = offsets[key], value.count >= 2 else { return .zero }
		return CGPoint(x: min(max(value[0], -Self.maxShift.x), Self.maxShift.x),
									 y: min(max(value[1], -Self.maxShift.y), Self.maxShift.y))
	}
	
	func scale(for key: String) -> CGSize {
		guard let value = offsets[key], value.count == 4 else { return CGSize(width: 1, height: 1) }
		return CGSize(width: value[2], height: value[3])
	}
	
	/// Moves a glide's point for the key a little toward where a kept glide passed it. Only the
	/// offset: the decoder has no spread.
	mutating func learnOffset(_ key: String, _ offset: CGPoint) {
		let old = self.offset(for: key)
		offsets[key] = [min(max(old.x + (offset.x - old.x) * Self.rate, -Self.maxShift.x), Self.maxShift.x),
										min(max(old.y + (offset.y - old.y) * Self.rate, -Self.maxShift.y), Self.maxShift.y)]
	}
	
	/// Moves the key's target a little toward this tap and learns how widely taps on it spread
	/// (exponential moving averages). `spread` is the tap model's default spread in design px.
	mutating func learn(_ key: String, tapOffset: CGPoint, spread: CGSize) {
		let old = offset(for: key)
		let oldScale = scale(for: key)
		let x = old.x + (tapOffset.x - old.x) * Self.rate
		let y = old.y + (tapOffset.y - old.y) * Self.rate
		// A normal spread's mean distance from its center is 0.8 of its sigma.
		let width = oldScale.width + (abs(tapOffset.x - old.x) / spread.width / 0.8 - oldScale.width) * Self.spreadRate
		let height = oldScale.height + (abs(tapOffset.y - old.y) / spread.height / 0.8 - oldScale.height) * Self.spreadRate
		offsets[key] = [min(max(x, -Self.maxShift.x), Self.maxShift.x), min(max(y, -Self.maxShift.y), Self.maxShift.y),
										min(max(width, Self.scaleRange.lowerBound), Self.scaleRange.upperBound),
										min(max(height, Self.scaleRange.lowerBound), Self.scaleRange.upperBound)]
	}
}

/// Defaults until the user changes them: the author's theme and tool layout. Learned words are not here.
enum CodeDefaults {
	static let darkThemeJSON = "{\"glass\":\"flat\",\"letterKey\":\"#090911\",\"trail\":\"#9370db\",\"notice\":\"#542d927f\",\"border\":\"#6b48b3\",\"specialBorderWidth\":1.8,\"trailWidth\":9,\"popup\":\"#141526\",\"borderWidth\":1,\"specialBorder\":\"#6b48b3\",\"toolBorderWidth\":1.5,\"keySize\":1,\"label\":\"#f8f8f2\",\"specialKey\":\"#141526\",\"accent\":\"#6b48b3\"}"
	static let lightThemeJSON = "{\"border\":\"#cba6f7\",\"label\":\"#4c4f69\",\"specialBorder\":\"#cba6f7\",\"trail\":\"#8839ef\",\"keySize\":1,\"accent\":\"#8839ef\",\"borderWidth\":1.5,\"notice\":\"#542d927f\",\"letterKey\":\"#eff1f5\",\"trailWidth\":9,\"glass\":\"flat\",\"specialKey\":\"#ccd0da\",\"specialBorderWidth\":2,\"toolKey\":\"#dce0e8\"}"
	static let toolLayout: [String: String] = [
		"rightPanel": "wordStart wordEnd\n\nup down\n\nleft right\n\ndismiss",
		"topRow": "dismiss tab undo redo openApp copy colorPicker  sidePanels format left right ",
		"toolsPage": "format:R devKeys autoPair:R textStyle:R copy paste:R openApp sidePanels:R colorPicker dismiss\n\nsymbols:123 tab undo linestart up lineend redo terminal:R deleteForward:delete\n\n123 wordStart left down right wordEnd backspace\n\nabc emoji format:R space longDot:R return\n",
		"leftPanel": "tab\n\nundo redo\n\n?:2 longExclamation:3\n\nsidePanels",
	]
}
