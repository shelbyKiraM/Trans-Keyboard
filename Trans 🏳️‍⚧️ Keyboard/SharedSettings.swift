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
	
	/// Typing an opening bracket or quote also types its partner, with the cursor between.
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
	
	/// Where the user taps each key, learned from typing.
	static var keyAim: KeyAim {
		get { defaults?.data(forKey: "keyAim").flatMap { try? JSONDecoder().decode(KeyAim.self, from: $0) } ?? KeyAim() }
		set { defaults?.set(try? JSONEncoder().encode(newValue), forKey: "keyAim") }
	}
	
	/// JavaScript run by the keyboard's format key. `nil` uses the bundled format.js.
	static var formatScript: String? {
		get { defaults?.string(forKey: "formatScript") }
		set { defaults?.set(newValue, forKey: "formatScript") }
	}
}

nonisolated struct KeyboardTheme: Codable, Equatable {
	struct RGBA: Codable, Equatable {
		var red: Double
		var green: Double
		var blue: Double
		var alpha: Double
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
	/// Glide trail thickness in points. Optional so themes saved before it existed still decode.
	var trailWidth: Double?
	
	/// Background of the picked option in a held key's popup (".com", accents). `nil` uses `defaultAccent`.
	var accent: RGBA?
	
	static let defaultTrailWidth = 7.0
	/// Medium purple, #9370DB.
	static let defaultAccent = RGBA(red: 0x93 / 255, green: 0x70 / 255, blue: 0xDB / 255, alpha: 1)
	
	private static let defaultsKey = "keyboardTheme"
	
	static let transFlag = KeyboardTheme(
		letterKey: RGBA(red: 0.357, green: 0.808, blue: 0.980, alpha: 0.35),
		specialKey: RGBA(red: 0.961, green: 0.663, blue: 0.722, alpha: 0.45),
		label: RGBA(red: 1, green: 1, blue: 1, alpha: 1)
	)
	
	static func load() -> KeyboardTheme {
		guard let data = SharedSettings.defaults?.data(forKey: defaultsKey),
					let theme = try? JSONDecoder().decode(KeyboardTheme.self, from: data)
						else { return KeyboardTheme() }
		return theme
	}
	
	func save() {
		guard let data = try? JSONEncoder().encode(self) else { return }
		SharedSettings.defaults?.set(data, forKey: Self.defaultsKey)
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
	var keyAim: KeyAim
	
	static func load() -> LearnedData {
		LearnedData(customWords: SharedSettings.customWords, learnedWords: SharedSettings.learnedWords,
								learnedPairs: SharedSettings.learnedPairs, missedWords: SharedSettings.missedWords,
								keyAim: SharedSettings.keyAim)
	}
	
	func save() {
		SharedSettings.customWords = customWords
		SharedSettings.learnedWords = learnedWords
		SharedSettings.learnedPairs = learnedPairs
		SharedSettings.missedWords = missedWords
		SharedSettings.keyAim = keyAim
	}
	
	var json: String {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
		return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
	}
	
	init(customWords: [String], learnedWords: [String: Int], learnedPairs: [String: Int],
			 missedWords: [String: Int], keyAim: KeyAim) {
		self.customWords = customWords
		self.learnedWords = learnedWords
		self.learnedPairs = learnedPairs
		self.missedWords = missedWords
		self.keyAim = keyAim
	}
	
	/// Throws with a readable reason when the text isn't valid.
	init(json: String) throws {
		self = try JSONDecoder().decode(LearnedData.self, from: Data(json.utf8))
	}
}

nonisolated struct KeyAim: Codable {
	var offsets: [String: [Double]] = [:]
	
	private static let rate = 0.05
	private static let maxShift = (x: 40.0, y: 45.0)
	
	func offset(for key: String) -> CGPoint {
		guard let value = offsets[key], value.count == 2 else { return .zero }
		return CGPoint(x: value[0], y: value[1])
	}
	
	/// Moves the key's target a little toward this tap (exponential moving average).
	mutating func learn(_ key: String, tapOffset: CGPoint) {
		let old = offset(for: key)
		let x = old.x + (tapOffset.x - old.x) * Self.rate
		let y = old.y + (tapOffset.y - old.y) * Self.rate
		offsets[key] = [min(max(x, -Self.maxShift.x), Self.maxShift.x), min(max(y, -Self.maxShift.y), Self.maxShift.y)]
	}
}
