import SwiftUI
import Playgrounds
import UniformTypeIdentifiers

@main struct MyApp: App {
	init() {
		// Relay the keyboard's Darwin notification (which carries no context) to SwiftUI.
		CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
			DispatchQueue.main.async { NotificationCenter.default.post(name: .keyboardChangedSettings, object: nil) }
		}, SharedSettings.keyboardChangedNotification as CFString, nil, .deliverImmediately)
		CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), nil, { _, _, _, _, _ in
			DispatchQueue.main.async { NotificationCenter.default.post(name: .keyboardGotTap, object: nil) }
		}, SharedSettings.debugTapNotification as CFString, nil, .deliverImmediately)
	}
	
	var body: some Scene {
		WindowGroup {
			ContentView()
		}
	}
}

enum AppTab: Hashable {
	case keyboard, theme, advanced
	/// Not a page: the tab bar's button that shows or hides the keyboard.
	case showKeyboard
}

struct ContentView: View {
	/// The theme being edited: the main (dark) one, or the light one while `editingLight`.
	@State private var theme = KeyboardTheme.load()
	/// The other one of the two, when switching by appearance.
	@State private var otherTheme = KeyboardTheme.loadLight() ?? KeyboardTheme.load()
	@State private var autoTheme = SharedSettings.autoTheme
	@State private var editingLight = false
	@State private var importedThemes = SharedSettings.importedThemes
	@Environment(\.colorScheme) private var colorScheme
	/// The system's own light or dark, last seen: the Theme tab's Editing picker follows it.
	@State private var systemLight: Bool?
	/// On the Theme tab, the app shows in the scheme of the theme being edited, so the keyboard
	/// on screen (which follows the app) shows that theme too. nil follows the system.
	@State private var previewScheme: ColorScheme?
	@State private var customWords = SharedSettings.customWords
	@State private var newWord = ""
	@State private var doubleSpacePeriod = SharedSettings.doubleSpacePeriod
	@State private var toolsKeySide = SharedSettings.toolsKeySide
	@State private var devRow = SharedSettings.devRow
	@State private var autoPair = SharedSettings.autoPair
	@State private var sidePanelsInPortrait = SharedSettings.sidePanelsInPortrait
	@State private var topToolRow = SharedSettings.topToolRow
	@State private var skinTone = SharedSettings.skinTone
	@AppStorage("emojiSearchExitsToLetters", store: SharedSettings.defaults) private var emojiSearchExitsToLetters = true
	@AppStorage("suggestionCount", store: SharedSettings.defaults) private var suggestionCount = 3
	@AppStorage("backspaceSwipeDeletesForward", store: SharedSettings.defaults) private var backspaceSwipeDeletesForward = false
	@AppStorage("altMenuDelay", store: SharedSettings.defaults) private var altMenuDelay = 350
	@AppStorage("noticeDuration", store: SharedSettings.defaults) private var noticeDuration = 1500
	@AppStorage("glideAimEnabled", store: SharedSettings.defaults) private var glideAimEnabled = true
	@AppStorage("portraitHeight", store: SharedSettings.defaults) private var portraitHeight = 271
	@AppStorage("topRowFlipped", store: SharedSettings.defaults) private var topRowFlipped = true
	@AppStorage("noticeTop", store: SharedSettings.defaults) private var noticeTop = 1.0
	@AppStorage("noticeTest", store: SharedSettings.defaults) private var noticeTest = false
	@AppStorage("keysFont", store: SharedSettings.defaults) private var keysFont = KeyFontChoice.default.font
	@AppStorage("keysFontScale", store: SharedSettings.defaults) private var keysFontScale = 1.0
	@AppStorage("barFont", store: SharedSettings.defaults) private var barFont = KeyFontChoice.default.font
	@AppStorage("barFontScale", store: SharedSettings.defaults) private var barFontScale = 1.0
	@State private var keyboardHasFullAccess = SharedSettings.keyboardHasFullAccess
	@State private var dictionaryLanguage = SharedSettings.dictionaryLanguage
	@State private var debugLogging = SharedSettings.debugLogging
	@AppStorage("debugTapDots", store: SharedSettings.defaults) private var debugTapDots = true
	@State private var savedLogName: String?
	/// The script file's text, for the test field.
	@State private var script = ScriptFile.sync()
	@State private var pickingScript = false
	@State private var importingBackup = false
	@State private var importingTheme = false
	@State private var themeImportError: String?
	@Environment(\.scenePhase) private var scenePhase
	@State private var scriptInput = "https://youtu.be/JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY"
	@State private var testText = ""
	/// Each part of the learned data as text, one field each.
	@State private var learnedTexts: [LearnedData.Part: String] = [:]
	@State private var learnedError: String?
	/// The fields differ from what's saved; applied on leaving a field or with Apply.
	@State private var learnedDirty = false
	/// The fields as last loaded or applied, so typing doesn't re-encode everything per key.
	@State private var savedLearnedTexts: [LearnedData.Part: String] = [:]
	/// Fields on screen; the Apply bar shows while any is.
	@State private var visibleLearnedParts: Set<LearnedData.Part> = []
	@State private var keyAims = LearnedData.load().keyAims
	@State private var aimLayout = KeyAim.Layout.portrait
	/// The learned-data editor being edited, if any.
	@State private var learnedFocus: LearnedData.Part?
	/// The learned-data list open in its A–Z browser.
	@State private var browsingPart: LearnedData.Part?
	/// The tap aim page (picture and the three keyAim fields) is open.
	@State private var showingKeyAim = false
	@FocusState private var testFieldFocused: Bool
	@State private var testKeyboardType = UIKeyboardType.default
	@State private var testReturnKey = TestReturnKey.return
	@State private var selectedTab = AppTab.keyboard
	/// Text typed into the hidden field the tab bar's keyboard button focuses.
	@State private var previewText = ""
	@FocusState private var previewFocused: Bool
	/// The keyboard button brought the keyboard up and it should come back after a color picker.
	@State private var previewWanted = false
	@State private var keyboardUp = false
	/// Where the tab bar copy above the keyboard is, in window points, so taps there keep the keyboard.
	@State private var keyboardTabBarFrame = CGRect.null
	/// Pages pushed on the Keyboard tab, so its tab button can go back to the top.
	@State private var keyboardPath: [KeyboardPage] = []
	@State private var showingLog = false

	enum KeyboardPage: Hashable { case toolLayout, emojiWords }
	
	init() {
		ScriptFile.prepare()
	}
	
	var body: some View {
		savingKeyboardSettings(savingAppSettings(tabs))
			// The script may have been edited in Files meanwhile.
			.onChange(of: scenePhase) {
				if scenePhase == .active { script = ScriptFile.sync(); followSystemAppearance() }
			}
			.onChange(of: colorScheme) { followSystemAppearance() }
			.onAppear(perform: followSystemAppearance)
			.preferredColorScheme(selectedTab == .theme ? previewScheme : nil)
	}
	
	private var tabs: some View {
		TabView(selection: Binding { selectedTab } set: { tab in
			if tab == .showKeyboard { toggleKeyboard() } else { selectedTab = tab }
		}) {
			Tab("Keyboard", systemImage: "keyboard", value: AppTab.keyboard) {
				NavigationStack(path: $keyboardPath) {
					mainForm
						.navigationTitle("Trans 🏳️‍⚧️ Keyboard")
						.navigationDestination(for: KeyboardPage.self) { page in
							switch page {
							case .toolLayout: ToolLayoutView()
							case .emojiWords: EmojiWordsView()
							}
						}
				}
			}
			Tab("Theme", systemImage: "paintpalette", value: AppTab.theme) {
				NavigationStack {
					Form {
						appearanceSection
						themeSection
						topRowSection
						presetSection("Dark themes", ThemePresets.dark, imported: importedThemes.filter { !$0.isLight })
						presetSection("Light themes", ThemePresets.light, imported: importedThemes.filter(\.isLight))
						themeFileSection
					}
					.navigationTitle("Theme")
					.toolbar {
						ToolbarItem(placement: .topBarTrailing) {
							// Shows the app and keyboard in the other scheme; the iOS setting itself stays.
							let dark = (previewScheme ?? colorScheme) == .dark
							Button { previewScheme = dark ? .light : .dark } label: {
								Image(systemName: dark ? "sun.max" : "moon")
							}
							.accessibilityLabel(dark ? "Show light mode" : "Show dark mode")
						}
					}
				}
			}
			Tab("Advanced", systemImage: "gearshape.2", value: AppTab.advanced) {
				NavigationStack {
					Form {
						NotesSection()
						learnedDataSection
						scriptSection
						Section {
							NavigationLink("Share destinations") { ShareDestinationsView() }
						} footer: {
							Text("Chats the share sheet's Trans 🏳️‍⚧️ button sends to.")
						}
						Section {
							Toggle("Debug logging", isOn: $debugLogging)
							if debugLogging {
								Toggle("Keyboard tap dots", isOn: $debugTapDots)
									.onChange(of: debugTapDots) { SharedSettings.postChange() }
								Button("Save last 2 minutes") { savedLogName = DebugLogFile.save() ?? "" }
									.alert(savedLogName == "" ? "Nothing logged yet" : "Log saved", isPresented: Binding { savedLogName != nil } set: { if !$0 { savedLogName = nil } }) {
										Button("OK") {}
									} message: {
										if let savedLogName, !savedLogName.isEmpty {
											Text("Files › On My iPhone › Trans 🏳️‍⚧️ Keyboard › Debug logs › \(savedLogName)")
										}
									}
								Button { showingLog = true } label: {
									HStack {
										Text("View log")
										Spacer()
										Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
									}
									.contentShape(Rectangle())
								}
								.foregroundStyle(.primary)
							}
						} footer: {
							Text("Saves the last 2 minutes of key presses, including what you type, for troubleshooting. Turning it off deletes the log. Save last 2 minutes keeps a copy in Files, which turning it off doesn't delete.")
						}
						Section {
							Text("Glide typing word list: hermitdave/FrequencyWords (OpenSubtitles 2018), CC-BY-SA 4.0. Next-word pairs: Peter Norvig, norvig.com/ngrams.")
								.font(.footnote)
								.foregroundStyle(.secondary)
						}
					}
					// On the Form, not the section: there it merged the whole section into one row.
					.navigationDestination(item: $browsingPart) { part in
						WordListView(title: part.rawValue, text: Binding { learnedTexts[part] ?? "" } set: { learnedTexts[part] = $0 },
												 ordered: part == .recentEmoji, onEdit: applyLearnedJSON)
					}
					.navigationDestination(isPresented: $showingKeyAim) { keyAimPage }
					.navigationDestination(isPresented: $showingLog) { DebugLogView() }
					.navigationTitle("Advanced")
				}
			}
			Tab(keyboardUp ? "Hide keyboard" : "Show keyboard",
					systemImage: keyboardUp ? "keyboard.chevron.compact.down" : "keyboard",
					value: AppTab.showKeyboard, role: .search) {
				Color.clear
			}
		}
		.background {
			TextField("", text: $previewText)
				.focused($previewFocused)
				.frame(width: 1, height: 1)
				.opacity(0.01)
				.allowsHitTesting(false)
				.accessibilityHidden(true)
		}
		.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardUp = true }
		.onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardUp = false }
		.onChange(of: previewFocused) {
			if previewFocused { return }
			previewText = ""
			if previewWanted { Task { await restoreAfterPicker() } }
		}
		.tint(theme.trail.map(Color.init(rgba:)) ?? trailFallback)  // switches use the glide color
		// Taps outside text fields hide the keyboard, except on Theme so you can watch it while
		// changing colors.
		.background(KeyboardDismisser(isOn: selectedTab != .theme, keep: keyboardUp ? keyboardTabBarFrame : .null))
		// The keyboard covers the tab bar, so a copy sits above it.
		.overlay(alignment: .bottom) {
			if keyboardUp { keyboardTabBar }
		}
		// Room to scroll every page's end out from under that copy (scroll views on all tabs and
		// pushed pages pick this up).
		.contentMargins(.bottom, keyboardUp ? 80 : 0, for: .scrollContent)
		.background(TapMarkers(isOn: debugLogging))  // red dots: taps the app got (debug)
		.overlay(alignment: .top) {
			if debugLogging { TapCounter().padding(.top, 4) }
		}
	}
	
	private func popToTop(_ tab: AppTab) {
		switch tab {
		case .keyboard: keyboardPath.removeAll()
		case .advanced:
			browsingPart = nil
			showingKeyAim = false
			showingLog = false
		default: break
		}
	}

	private var keyboardTabBar: some View {
		HStack(spacing: 4) {
			ForEach([(AppTab.keyboard, "Keyboard", "keyboard"), (.theme, "Theme", "paintpalette"),
							 (.advanced, "Advanced", "gearshape.2")], id: \.0) { tab, name, image in
				// Tapping the open tab goes back to its top page, like the system tab bar.
				Button { if selectedTab == tab { popToTop(tab) } else { selectedTab = tab } } label: {
					Label(name, systemImage: image)
						.labelStyle(.iconOnly)
						.frame(width: 52, height: 40)
						.foregroundStyle(selectedTab == tab ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
				}
				.accessibilityAddTraits(selectedTab == tab ? .isSelected : [])
			}
			Button(action: toggleKeyboard) {
				Label("Hide keyboard", systemImage: "keyboard.chevron.compact.down")
					.labelStyle(.iconOnly)
					.frame(width: 52, height: 40)
			}
		}
		.buttonStyle(.plain)
		.font(.title3)
		.padding(4)
		.glassEffect(.regular.interactive(), in: .capsule)
		.padding(.bottom, 8)
		.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { keyboardTabBarFrame = $0 }
	}
	
	/// The tab bar's keyboard button: hides any keyboard that's up, else shows one.
	private func toggleKeyboard() {
		if keyboardUp {
			previewWanted = false
			UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
		} else {
			previewWanted = true
			previewFocused = true
		}
	}
	
	/// A color picker takes the keyboard away when it opens. Brings it back once the picker
	/// closes; any other way of losing focus ends the preview.
	private func restoreAfterPicker() async {
		for _ in 0..<10 where !KeyboardDismisserView.isPresenting {
			try? await Task.sleep(for: .milliseconds(50))
		}
		guard KeyboardDismisserView.isPresenting else { previewWanted = false; return }
		while KeyboardDismisserView.isPresenting {
			try? await Task.sleep(for: .milliseconds(200))
		}
		if previewWanted && !keyboardUp { previewFocused = true }
	}
	
	/// When the system switches light or dark, the Theme tab's Editing picker switches with it.
	/// Reads the scene's style, which the app's own `preferredColorScheme` doesn't change.
	private func followSystemAppearance() {
		let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
		guard let style = scene?.traitCollection.userInterfaceStyle else { return }
		// While a preview is on, the scene shows the preview's scheme: not a system change.
		guard previewScheme == nil else { return }
		let light = style != .dark
		guard light != systemLight else { return }
		systemLight = light
		previewScheme = nil
		if autoTheme, editingLight != light { editingLight = light }
	}

	/// Saves app-side edits for the keyboard and posts the change.
	private func savingAppSettings(_ content: some View) -> some View {
		content
		.onChange(of: theme) { editingLight ? theme.saveLight() : theme.save(); SharedSettings.postChange() }
		.onChange(of: otherTheme) {
			guard autoTheme else { return }
			editingLight ? otherTheme.save() : otherTheme.saveLight(); SharedSettings.postChange()
		}
		.onChange(of: editingLight) {
			swap(&theme, &otherTheme)
			// Show the keyboard in the theme being edited while it differs from the system's.
			previewScheme = !autoTheme || editingLight == systemLight ? nil : editingLight ? .light : .dark
		}
		.onChange(of: autoTheme) {
			if !autoTheme && editingLight { editingLight = false }
			if autoTheme && KeyboardTheme.loadLight() == nil { otherTheme.saveLight() }
			SharedSettings.autoTheme = autoTheme; SharedSettings.postChange()
		}
		.onChange(of: customWords) { SharedSettings.customWords = customWords; SharedSettings.postChange() }
		.onChange(of: skinTone) { SharedSettings.skinTone = skinTone; SharedSettings.postChange() }
		.onChange(of: dictionaryLanguage) { SharedSettings.dictionaryLanguage = dictionaryLanguage; SharedSettings.postChange() }
		.onChange(of: doubleSpacePeriod) { SharedSettings.doubleSpacePeriod = doubleSpacePeriod; SharedSettings.postChange() }
		.onChange(of: toolsKeySide) { SharedSettings.toolsKeySide = toolsKeySide; SharedSettings.postChange() }
		.onChange(of: debugLogging) { SharedSettings.debugLogging = debugLogging; SharedSettings.postChange() }
	}
	
	/// Toggles the keyboard can change too, kept in step both ways.
	private func savingKeyboardSettings(_ content: some View) -> some View {
		content
		// Skip saving when the value came from the keyboard: it already has it.
		.onChange(of: autoPair) {
			guard autoPair != SharedSettings.autoPair else { return }
			SharedSettings.autoPair = autoPair; SharedSettings.postChange()
		}
		.onChange(of: devRow) {
			guard devRow != SharedSettings.devRow else { return }
			SharedSettings.devRow = devRow
			autoPair = SharedSettings.autoPair(afterDevMode: devRow, current: autoPair)
			SharedSettings.autoPair = autoPair
			SharedSettings.postChange()
		}
		.onChange(of: sidePanelsInPortrait) {
			guard sidePanelsInPortrait != SharedSettings.sidePanelsInPortrait else { return }
			SharedSettings.sidePanelsInPortrait = sidePanelsInPortrait; SharedSettings.postChange()
		}
		.onChange(of: topToolRow) {
			guard topToolRow != SharedSettings.topToolRow else { return }
			SharedSettings.topToolRow = topToolRow; SharedSettings.postChange()
		}
		.onReceive(NotificationCenter.default.publisher(for: .keyboardChangedSettings)) { _ in
			autoPair = SharedSettings.autoPair
			sidePanelsInPortrait = SharedSettings.sidePanelsInPortrait
			topToolRow = SharedSettings.topToolRow
			devRow = SharedSettings.devRow
			keyboardHasFullAccess = SharedSettings.keyboardHasFullAccess
		}
	}
	
	private var mainForm: some View {
		Form {
			// Setup is done once the keyboard has run with Full Access.
			if !keyboardHasFullAccess { setupSection }
			tryItSection
			wordsSection
			Section("Typing") {
				NavigationLink(value: KeyboardPage.toolLayout) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Tools layout")
						Text("Keys on the tools page and side panels, as text.").font(.footnote).foregroundStyle(.secondary)
					}
				}
				VStack(alignment: .leading) {
					NumberSlider(title: "Key size", value: keySize, range: 0.9...1.1, step: 0.02, bumpStep: 0.01, defaultValue: 1, limits: KeyboardTheme.keySizeLimits,
											 unit: "%", display: 100)
					Text("Splits the keyboard's height between keys and suggestion bar: bigger keys make the bar slimmer.")
						.font(.footnote).foregroundStyle(.secondary)
				}
				VStack(alignment: .leading) {
					NumberSlider(title: "Keyboard height (portrait)", value: Self.double($portraitHeight),
											 range: Double(SharedSettings.portraitHeightRange.lowerBound)...Double(SharedSettings.portraitHeightRange.upperBound),
											 step: 5, bumpStep: 1, defaultValue: 271, limits: Double(SharedSettings.portraitHeightLimits.lowerBound)...Double(SharedSettings.portraitHeightLimits.upperBound),
											 unit: "pt", onCommit: SharedSettings.postChange)
					Text("Keys and suggestion bar together; 271 is the stock keyboard's. Taller makes both bigger, and Key size above shares it out between them.")
						.font(.footnote).foregroundStyle(.secondary)
				}
				Stepper("Suggestions shown: \(suggestionCount)", value: $suggestionCount, in: 3...5)
					.onChange(of: suggestionCount) { SharedSettings.postChange() }
				Toggle("\".\" shortcut (double-tap space)", isOn: $doubleSpacePeriod)
				Toggle("Slide right from ⌫ to delete forward", isOn: $backspaceSwipeDeletesForward)
					.onChange(of: backspaceSwipeDeletesForward) { SharedSettings.postChange() }
				VStack(alignment: .leading, spacing: 2) {
					Toggle("Learn glide aim", isOn: $glideAimEnabled)
						.onChange(of: glideAimEnabled) { SharedSettings.postChange() }
					Text("Glides learn where you pass each letter and aim there. Off: glides use the key centers and learn nothing (what was learned stays).")
						.font(.footnote).foregroundStyle(.secondary)
				}
				VStack(alignment: .leading) {
					NumberSlider(title: "Alt menu delay", value: Self.double($altMenuDelay), range: 0...1000, step: 50, bumpStep: 5, defaultValue: 350,
											 limits: Double(SharedSettings.altMenuDelayLimits.lowerBound)...Double(SharedSettings.altMenuDelayLimits.upperBound),
											 unit: "ms", onCommit: SharedSettings.postChange)
					Text("How long to hold a key, or rest on one while sliding from 123, before its alt menu opens.")
						.font(.footnote).foregroundStyle(.secondary)
				}
				VStack(alignment: .leading) {
					NumberSlider(title: "Notice time", value: Self.double($noticeDuration),
											 range: Double(SharedSettings.noticeDurationRange.lowerBound)...Double(SharedSettings.noticeDurationRange.upperBound),
											 step: 250, bumpStep: 50, defaultValue: 1500, limits: Double(SharedSettings.noticeDurationLimits.lowerBound)...Double(SharedSettings.noticeDurationLimits.upperBound),
											 unit: "ms", onCommit: SharedSettings.postChange)
					Text("How long notices (\"Writer\", \"Nothing to undo\", an emoji's name) stay at the keyboard's top.")
						.font(.footnote).foregroundStyle(.secondary)
				}
				Toggle("Developer mode (code keys and completions)", isOn: $devRow)
				Toggle("Auto-close brackets and quotes", isOn: $autoPair)
				Toggle("Side tool panels in portrait (always in landscape)", isOn: $sidePanelsInPortrait)
				VStack(alignment: .leading, spacing: 2) {
					Toggle("Top tool row", isOn: $topToolRow)
					Text("A row of tool keys above the letters, on every page; edit it in Tools layout. On the keyboard, hold the side panels key for Side and Top.")
						.font(.footnote).foregroundStyle(.secondary)
				}
				Picker("Tools key beside space", selection: $toolsKeySide) {
					Text("Left").tag(ToolsKeySide.left)
					Text("Right").tag(ToolsKeySide.right)
					Text("None").tag(ToolsKeySide.off)
				}
				toolsIconRow
			}
			fontsSection
			emojiSection
			Section {
				Picker("English", selection: $dictionaryLanguage) {
					ForEach(Self.englishVariants, id: \.code) { Text($0.name).tag($0.code) }
				}
			} header: {
				Text("Dictionary")
			} footer: {
				Text("Spelling used for autocorrect and suggestions.")
			}
		}
	}
	
	/// Font and text size for the keys and for the suggestion bar (`KeyFontChoice`).
	private var fontsSection: some View {
		Section {
			fontRows("Keys", font: $keysFont, scale: $keysFontScale)
			fontRows("Suggestions", font: $barFont, scale: $barFontScale)
		} header: {
			Text("Fonts")
		} footer: {
			Text("Source Code Pro comes with the app, so it needs no install. Characters a font lacks (symbols, emoji) use the system font.")
		}
	}
	
	@ViewBuilder
	private func fontRows(_ title: String, font: Binding<KeyFont>, scale: Binding<Double>) -> some View {
		Picker(title, selection: font) {
			ForEach(KeyFont.allCases, id: \.self) { option in
				Text(option.title).font(Font(option.font(ofSize: 17))).tag(option)
			}
		}
		.onChange(of: font.wrappedValue) { SharedSettings.postChange() }
		NumberSlider(title: "\(title) text size", value: scale, range: 0.5...1.5, step: 0.05, bumpStep: 0.01, defaultValue: 1,
								 limits: KeyFontChoice.scaleLimits, unit: "%", display: 100,
								 titleFont: Font(font.wrappedValue.font(ofSize: 17 * scale.wrappedValue)))
			.onChange(of: scale.wrappedValue) { SharedSettings.postChange() }
	}
	
	private static let englishVariants: [(code: String, name: String)] = [
		("en_AU", "Australia"), ("en_CA", "Canada"), ("en_IN", "India"), ("en_NZ", "New Zealand"),
		("en_PH", "Philippines"), ("en_SG", "Singapore"), ("en_ZA", "South Africa"),
		("en_GB", "United Kingdom"), ("en_US", "United States"),
	]
	
	private var tryItSection: some View {
		Section("Try it") {
			Group {
				if testReturnKey == .return {
					TextField("Type here with the keyboard", text: $testText, axis: .vertical)
						.lineLimit(4...)
				} else {
					// A multi-line field's return key always says "return".
					TextField("Type here with the keyboard", text: $testText)
						.submitLabel(testReturnKey.label)
				}
			}
			.keyboardType(testKeyboardType)
			.textInputAutocapitalization([.URL, .emailAddress, .webSearch].contains(testKeyboardType) ? .never : .sentences)
			.focused($testFieldFocused)
			.contentShape(.rect)
			.onTapGesture { testFieldFocused = true }
			Picker("Field type", selection: $testKeyboardType) {
				ForEach(Self.keyboardTypes, id: \.0) { type, name in
					Text(name).tag(type)
				}
			}
			Picker("Return key", selection: $testReturnKey) {
				ForEach(TestReturnKey.allCases, id: \.self) { key in
					Text(key.rawValue.capitalized).tag(key)
				}
			}
		}
		// The keyboard reads a field's type when it gains focus: refocus so the change shows.
		.onChange(of: testKeyboardType) { refocusTestField() }
		.onChange(of: testReturnKey) { refocusTestField() }
	}
	
	private func refocusTestField() {
		guard testFieldFocused else { return }
		testFieldFocused = false
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { testFieldFocused = true }
	}
	
	private static let keyboardTypes: [(UIKeyboardType, String)] = [
		(.default, "Default"), (.asciiCapable, "ASCII"), (.numbersAndPunctuation, "Numbers and punctuation"),
		(.URL, "URL"), (.numberPad, "Number pad"), (.phonePad, "Phone pad"), (.namePhonePad, "Name and phone"),
		(.emailAddress, "Email"), (.decimalPad, "Decimal pad"), (.twitter, "Social (@ and #)"),
		(.webSearch, "Web search"), (.asciiCapableNumberPad, "ASCII number pad"),
	]
	
	private var setupSection: some View {
		Section {
#if canImport(UIKit)
			if let url = URL(string: UIApplication.openSettingsURLString) {
				Link(destination: url) {
					Label("Open Settings", systemImage: "gear")
				}
			}
#endif
		} header: {
			Text("Setup")
		} footer: {
			Text("Tap Open Settings, then Keyboards. Turn on Trans 🏳️‍⚧️, then Allow Full Access (needed for copy, paste and format). Switch to it with the globe key.")
		}
	}
	
	// MARK: Theme
	
	/// Switching themes by light and dark mode, and which of the two the rows below edit.
	private var appearanceSection: some View {
		Section {
			Toggle("Match light and dark mode", isOn: $autoTheme)
			if autoTheme {
				Picker("Editing", selection: $editingLight) {
					Text("Dark theme").tag(false)
					Text("Light theme").tag(true)
				}
				.pickerStyle(.segmented)
			}
		} footer: {
			if autoTheme {
				Text("The keyboard uses the dark theme in dark mode (or a field that asks for a dark keyboard) and the light theme otherwise. Tapping a theme in either list sets the one you're editing. Key size and the tools icon come from the dark theme.")
			}
		}
	}
	
	/// The theme in the dark slot (main) or the light slot.
	private func slot(light: Bool) -> KeyboardTheme {
		light == editingLight ? theme : otherTheme
	}
	
	/// Ready-made themes to tap; the one in use has a check. Switching by appearance, each list
	/// fills its own slot; otherwise any of them becomes the theme.
	/// Either list sets the slot being edited, so a light theme can be the dark-mode one too.
	/// Ready-made themes, then the imported ones of the same kind (swipe to remove those).
	private func presetSection(_ title: String, _ presets: [KeyboardTheme], imported: [KeyboardTheme]) -> some View {
		Section(title) {
			ForEach(Array((presets + imported).enumerated()), id: \.offset) { index, preset in
				let applied = ThemePresets.applying(preset, to: theme)
				Button {
					theme = applied
				} label: {
					HStack {
						HStack(spacing: -6) {
							ForEach(Array([preset.letterKey, preset.specialKey, preset.label, preset.trail].enumerated()), id: \.offset) { _, color in
								Circle()
									.fill(color.map(Color.init(rgba:)) ?? .clear)
									.overlay(Circle().stroke(.secondary.opacity(0.4), lineWidth: 0.5))
									.frame(width: 22, height: 22)
							}
						}
						Text(preset.name ?? "")
							.foregroundStyle(.primary)
						Spacer()
						if applied == theme { Image(systemName: "checkmark") }
					}
				}
				.swipeActions {
					if index >= presets.count {
						Button("Remove", role: .destructive) {
							importedThemes.removeAll { $0.name == preset.name }
							SharedSettings.importedThemes = importedThemes
						}
					}
				}
			}
		}
	}
	
	/// The theme as a JSON file with hex colors: share it, or import one.
	private var themeFileSection: some View {
		Section {
			TextField("Theme name", text: Binding { theme.name ?? "" } set: { theme.name = $0.isEmpty ? nil : $0 })
			HStack {
				ShareLink(item: ThemeFile(theme: theme), preview: SharePreview(ThemeFile.fileName(theme))) {
					Label("Share", systemImage: "square.and.arrow.up")
				}
				Spacer()
				Button("Import") { importingTheme = true }
			}
			.buttonStyle(.borderless)
			.fileImporter(isPresented: $importingTheme, allowedContentTypes: [.json, .plainText]) { result in
				guard case .success(let url) = result else { return }
				let scoped = url.startAccessingSecurityScopedResource()
				defer { if scoped { url.stopAccessingSecurityScopedResource() } }
				guard let text = try? String(contentsOf: url, encoding: .utf8) else { return }
				switch ThemeFile.theme(from: text) {
				case .success(var imported):
					imported.toolsIcon = theme.toolsIcon  // the icon isn't part of a theme file
					theme = imported; themeImportError = nil
					// Kept in the Dark or Light themes list, by its label color.
					ThemePresets.addImported(imported)
					importedThemes = SharedSettings.importedThemes
				case .failure(let error): themeImportError = error.localizedDescription
				}
			}
			if let themeImportError {
				Text(themeImportError).font(.footnote).foregroundStyle(.red)
			}
		} header: {
			Text("Theme file")
		} footer: {
			Text("A JSON file of the settings above, with its name. Colors are hex codes: \"#1e1e2e\" is opaque, \"#1e1e2e88\" adds alpha (00 clear to ff opaque). Fields left out of an imported file take their defaults. Keys: letterKey, specialKey, toolKey, label, trail, accent, popup, border, specialBorder, toolBorder (colors); glass (regular, clear, flat); borderWidth, specialBorderWidth, toolBorderWidth, trailWidth, keySize (numbers); name (text).")
		}
	}
	
	private var themeSection: some View {
		Section("Key colors") {
			Picker("Key style", selection: $theme.glass) {
				Text("Glass").tag(KeyboardTheme.GlassStyle.regular)
				Text("Clear glass").tag(KeyboardTheme.GlassStyle.clear)
				Text("Flat").tag(KeyboardTheme.GlassStyle.flat)
			}
			keyPreview
			colorRow("Letter keys", \.letterKey, fallback: .white.opacity(0.2))
			colorRow("Special keys", \.specialKey, fallback: .white.opacity(0.2))
			colorRow("Tool keys (follow special keys when off)", \.toolKey,
							 fallback: theme.specialKey.map(Color.init(rgba:)) ?? .white.opacity(0.2))
			colorRow("Labels", \.label, fallback: .primary)
			colorRow("Glide trail", \.trail, fallback: trailFallback)
			colorRow("Accent (held key's picked option)", \.accent, fallback: Color(rgba: KeyboardTheme.defaultAccent))
			colorRow("Key popups (held keys, tap preview)", \.popup, fallback: .gray.opacity(0.5))
			if theme.glass == .flat {
				colorRow("Letter key borders", \.border, fallback: .white.opacity(0.35))
				if theme.border != nil { borderWidthRow("Letter border width", \.borderWidth) }
				colorRow("Special key borders", \.specialBorder, fallback: .white.opacity(0.35))
				if theme.specialBorder != nil { borderWidthRow("Special border width", \.specialBorderWidth) }
				colorRow("Tool key borders (follow special keys when off)", \.toolBorder,
								 fallback: theme.specialBorder.map(Color.init(rgba:)) ?? .white.opacity(0.35))
				if theme.toolBorder != nil { borderWidthRow("Tool border width", \.toolBorderWidth) }
			}
			VStack(alignment: .leading) {
				NumberSlider(title: "Glide trail width", value: trailWidth, range: 2...20, step: 1, defaultValue: KeyboardTheme.defaultTrailWidth, limits: 0...100, unit: "pt")
				Capsule()
					.fill(theme.trail.map(Color.init(rgba:)) ?? trailFallback)
					.frame(width: 160, height: trailWidth.wrappedValue)
					.mask(LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing))
					.frame(maxWidth: .infinity, minHeight: 20)
			}
			HStack {
				Button("Trans flag") { theme = .transFlag }
				Spacer()
				Button("Reset", role: .destructive) { theme = KeyboardTheme() }
			}
			.buttonStyle(.borderless)
		}
	}
	
	/// The top tool row's flip, and the notice's color, place and test. Notices are the bar's
	/// "Writer", "Nothing to undo" and an emoji's name, shown at the keyboard's top.
	private var topRowSection: some View {
		Section {
			Toggle("Flip suggestions and top tool row", isOn: $topRowFlipped)
				.onChange(of: topRowFlipped) { SharedSettings.postChange() }
			colorRow("Notice background", \.notice, fallback: Color(red: 0x54 / 255, green: 0x2d / 255, blue: 0x92 / 255, opacity: 0x7f / 255))
			NumberSlider(title: "Notice position", value: $noticeTop, range: 0...50, step: 1, bumpStep: 1, defaultValue: 1,
									 limits: SharedSettings.noticeTopLimits, unit: "pt", onCommit: SharedSettings.postChange)
			Toggle("Test notice (lorem ipsum)", isOn: $noticeTest)
				.onChange(of: noticeTest) { SharedSettings.postChange() }
		} header: {
			Text("Top row and notices")
		} footer: {
			Text("Flip needs the top tool row on: the tools go to the very top, and the suggestions sit just above the letters. The test notice stays up at the keyboard's top until you turn it off, to place and color it.")
		}
	}

	private enum ToolsIcon: Hashable { case trans, flag, sliders, text }
	private static let transFlag = "\u{1F3F3}\u{FE0F}\u{200D}\u{26A7}\u{FE0F}"
	
	/// The tools button's icon: ⚧︎, the sliders symbol, or a character of the user's own.
	@ViewBuilder private var toolsIconRow: some View {
		let icon = toolsIcon
		let choice = Binding<ToolsIcon> {
			switch icon.wrappedValue ?? KeyboardTheme.defaultToolsIcon {
			case KeyboardTheme.defaultToolsIcon: .trans
			case Self.transFlag: .flag
			case KeyboardTheme.slidersToolsIcon: .sliders
			default: .text
			}
		} set: { choice in
			switch choice {
			case .trans: icon.wrappedValue = nil
			case .flag: icon.wrappedValue = Self.transFlag
			case .sliders: icon.wrappedValue = KeyboardTheme.slidersToolsIcon
			case .text: icon.wrappedValue = "★"
			}
		}
		Picker("Tools button", selection: choice) {
			Text(KeyboardTheme.defaultToolsIcon).tag(ToolsIcon.trans)
			Text(Self.transFlag).tag(ToolsIcon.flag)
			Image(systemName: KeyboardTheme.slidersToolsIcon).tag(ToolsIcon.sliders)
			Text("Text").tag(ToolsIcon.text)
		}
		if choice.wrappedValue == .text {
			TextField("One character", text: Binding {
				icon.wrappedValue ?? ""
			} set: { text in
				// The newest character typed replaces the old one.
				if let last = text.last { icon.wrappedValue = String(last) }
			})
		}
	}
	
	/// Matches the keyboard: special-key color at full opacity, else the accent color.
	private var trailFallback: Color {
		theme.specialKey.map { Color(rgba: KeyboardTheme.RGBA(red: $0.red, green: $0.green, blue: $0.blue, alpha: 1)) }
		?? .accentColor
	}
	
	private var toolsIcon: Binding<String?> {
		// The tools icon lives in the main (dark) theme too.
		Binding(get: { slot(light: false).toolsIcon },
						set: { if editingLight { otherTheme.toolsIcon = $0 } else { theme.toolsIcon = $0 } })
	}
	
	/// An Int setting as the Double a slider takes.
	private static func double(_ value: Binding<Int>) -> Binding<Double> {
		Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0.rounded()) })
	}
	
	private var keySize: Binding<Double> {
		// Key size lives in the main (dark) theme.
		Binding(get: { slot(light: false).keySize ?? 1 },
						set: { if editingLight { otherTheme.keySize = $0 } else { theme.keySize = $0 } })
	}
	
	/// Mirrors the keyboard's flat key color.
	private func flatPreviewColor(_ kind: KeyboardTheme.KeyKind) -> Color {
		if let tint = theme.keyColor(kind) {
			return Color(rgba: tint)
		}
		return Color(white: kind == .special ? 0.27 : 0.42)
	}
	
	private func borderWidthRow(_ title: String, _ keyPath: WritableKeyPath<KeyboardTheme, Double?>) -> some View {
		let width = Binding(get: { theme[keyPath: keyPath] ?? KeyboardTheme.defaultBorderWidth },
												set: { theme[keyPath: keyPath] = $0 })
		return NumberSlider(title: title, value: width, range: 0.5...4, step: 0.5, bumpStep: 0.1, defaultValue: KeyboardTheme.defaultBorderWidth, limits: 0...30, unit: "pt", fractionDigits: 1)
	}
	
	private var trailWidth: Binding<Double> {
		Binding(get: { theme.trailWidth ?? KeyboardTheme.defaultTrailWidth },
						set: { theme.trailWidth = $0 })
	}
	
	private static let previewKeys: [(key: String, kind: KeyboardTheme.KeyKind)] = [
		("shift", .special), ("Q", .letter), ("W", .letter), ("E", .letter), ("delete.left", .special),
		("doc.on.clipboard", .tool),
	]
	
	private var keyPreview: some View {
		HStack(spacing: 6) {
			ForEach(Self.previewKeys, id: \.key) { key, kind in
				Group {
					if kind == .letter { Text(key) } else { Image(systemName: key) }
				}
				.font(.title3)
				.foregroundStyle(theme.label.map(Color.init(rgba:)) ?? .primary)
				.frame(width: kind == .letter ? 37 : 46, height: 45)
				.background(theme.glass == .flat ? flatPreviewColor(kind) : .clear, in: .rect(cornerRadius: 9))
				.glassEffect(theme.glass == .flat ? .identity : glass(tint: theme.keyColor(kind)), in: .rect(cornerRadius: 9))
				.overlay {
					if theme.glass == .flat, let border = theme.border(kind) {
						RoundedRectangle(cornerRadius: 9).strokeBorder(Color(rgba: border), lineWidth: theme.borderWidth(kind))
					}
				}
			}
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 12)
		.background(LinearGradient(colors: [.indigo, .black], startPoint: .top, endPoint: .bottom),
								in: .rect(cornerRadius: 12))
	}
	
	private func glass(tint: KeyboardTheme.RGBA?) -> Glass {
		let base: Glass = theme.glass == .clear ? .clear : .regular
		return tint.map { base.tint(Color(rgba: $0)) } ?? base
	}
	
	/// A color picker with a switch: off means "follow the system default".
	private func colorRow(_ title: String, _ keyPath: WritableKeyPath<KeyboardTheme, KeyboardTheme.RGBA?>,
												fallback: Color) -> some View {
		let isCustom = Binding(
			get: { theme[keyPath: keyPath] != nil },
			set: { theme[keyPath: keyPath] = $0 ? KeyboardTheme.RGBA(fallback) : nil }
		)
		let color = Binding(
			get: { theme[keyPath: keyPath].map(Color.init(rgba:)) ?? fallback },
			set: { theme[keyPath: keyPath] = KeyboardTheme.RGBA($0) }
		)
		return HStack(spacing: 16) {
			Toggle(title, isOn: isCustom)
			ColorPicker(title, selection: color, supportsOpacity: true)
				.labelsHidden()
				.disabled(!isCustom.wrappedValue)
		}
	}
	
	// MARK: Words
	
	/// All learned data, a field per part. Edits apply when a field loses focus, or with Apply.
	private var learnedDataSection: some View {
		Section {
			ForEach(LearnedData.Part.allCases, id: \.self) { part in
				// Word lists open as a browsable list; the three keyAim parts share one page.
				if part.aim == nil || (part.aim?.layout == .portrait && part.aim?.kind == .tap) {
					Button {
						if part.aimLayout == nil { browsingPart = part } else { showingKeyAim = true }
					} label: {
						HStack {
							Text(part.rawValue).font(.body.monospaced())
							Spacer()
							if part.aimLayout == nil {
								Text("\((learnedTexts[part] ?? "").split(whereSeparator: \.isNewline).count)")
									.monospacedDigit().foregroundStyle(.secondary)
							}
							Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
						}
						.contentShape(Rectangle())
					}
					.foregroundStyle(.primary)
				}
			}
			if let learnedError {
				Text(learnedError).font(.footnote).foregroundStyle(.red)
			}
			HStack {
				Button("Apply", action: applyLearnedJSON).disabled(!learnedDirty)
				Spacer()
				ShareLink(item: BackupFile(parts: learnedTexts), preview: SharePreview("Trans Keyboard.json")) {
					Label("Share", systemImage: "square.and.arrow.up")
				}
				Spacer()
				Button("Import") { importingBackup = true }
				Spacer()
				Button("Reload") { loadLearnedJSON() }
			}
			.buttonStyle(.borderless)
			.fileImporter(isPresented: $importingBackup, allowedContentTypes: [.json, .javaScript, .plainText]) { result in
				guard case .success(let url) = result else { return }
				let scoped = url.startAccessingSecurityScopedResource()
				defer { if scoped { url.stopAccessingSecurityScopedResource() } }
				if let text = try? String(contentsOf: url, encoding: .utf8) { applyBackup(text) }
			}
		} header: {
			Text("Learned data")
		} footer: {
			Text("Tap a list to browse, add, rename or delete entries. customWords: words you added. learnedWords: words you type, each followed by its use count; 3 or more makes a word glide-able and never marked misspelled, and higher counts don't change anything else yet. learnedPairs: word pairs and how often you typed them; higher counts rank that next word first. missedWords: glide results you corrected, ranked down a little. blockedWords: words you removed by holding them in the suggestion bar; never suggested again (delete one here to bring it back). keyAim: the tap aim picture and each layout's learned tap targets. recentEmoji: the emoji page's recents, newest first; drag to reorder. Share exports everything, settings and the format script (as transformScript) too, as one file. Import restores all of it.")
		}
		.onAppear { if learnedTexts.isEmpty { loadLearnedJSON() } }
		.onChange(of: learnedTexts) { learnedDirty = learnedTexts != savedLearnedTexts }
	}
	
	/// Tap aim: the picture for each layout and its keyAim field as JSON.
	private var keyAimPage: some View {
		Form {
			Section {
				Picker("Layout", selection: $aimLayout) {
					Text("Portrait").tag(KeyAim.Layout.portrait)
					Text("Side panels").tag(KeyAim.Layout.sidePanels)
					Text("Landscape").tag(KeyAim.Layout.landscape)
				}
				.pickerStyle(.segmented)
				KeyAimPicture(aim: keyAims[.tap]?[aimLayout] ?? KeyAim(), accent: Color(rgba: theme.accent ?? KeyboardTheme.defaultAccent))
			} header: {
				Text("Taps")
			} footer: {
				Text("Gray is each key, purple is where the keyboard now thinks you aim for it. Each layout learns its own.")
			}
			Section {
				KeyAimPicture(aim: keyAims[.glide]?[aimLayout] ?? KeyAim(), accent: Color(rgba: theme.accent ?? KeyboardTheme.defaultAccent))
			} header: {
				Text("Glides")
			} footer: {
				Text("Purple is the point glide typing matches each letter against: where your kept glides pass it. Learned only while Typing › Learn glide aim is on.")
			}
			ForEach(LearnedData.Part.allCases.filter { $0.aimLayout != nil }, id: \.self) { part in
				Section(part.rawValue) {
					PlainTextEditor(text: learnedText(part), monospaced: true, plain: true) { editing in
						if editing { learnedFocus = part } else if learnedFocus == part { learnedFocus = nil }
					}
					.frame(height: 180)
					.onScrollVisibilityChange { visible in
						if visible { visibleLearnedParts.insert(part) } else { visibleLearnedParts.remove(part) }
					}
				}
			}
			Section {
				Text("Each letter's tap target in portrait, portrait with side panels, and landscape, as its offset in key-layout pixels and then the width and height of its spread (1 is normal). glideAim fields hold each letter's glide point offset only. Edits apply when you leave a field. Pasting a shared backup file into a field restores all of it.")
					.font(.footnote).foregroundStyle(.secondary)
			}
		}
		.safeAreaInset(edge: .top, spacing: 0) { learnedApplyBar }
		.onChange(of: learnedFocus) { old, _ in if old != nil && learnedDirty { applyLearnedJSON() } }
		.navigationTitle("keyAim")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	/// A part's text. A whole shared file pasted into any field is spread over all of them.
	private func learnedText(_ part: LearnedData.Part) -> Binding<String> {
		Binding {
			learnedTexts[part] ?? ""
		} set: { text in
			if SettingsBackup.isBackup(text) {
				applyBackup(text)
			} else if text.contains("\"learnedWords\""), let data = try? LearnedData(json: text) {
				learnedTexts = data.parts
			} else {
				learnedTexts[part] = text
			}
		}
	}
	
	/// Stays at the top of the screen while a learned-data field is on screen with unapplied edits.
	@ViewBuilder private var learnedApplyBar: some View {
		if learnedDirty && !visibleLearnedParts.isEmpty {
			HStack {
				Text(learnedError ?? "Learned data edited").font(.footnote)
					.foregroundStyle(learnedError == nil ? Color.secondary : Color.red)
					.lineLimit(1)
				Spacer()
				Button("Apply", action: applyLearnedJSON).buttonStyle(.borderedProminent)
			}
			.padding(.horizontal).padding(.vertical, 8)
			.background(.bar)
		}
	}
	
	private func applyLearnedJSON() {
		do {
			let data = try LearnedData(parts: learnedTexts)
			data.save()
			learnedError = nil
			learnedDirty = false
			savedLearnedTexts = learnedTexts
			keyAims = data.keyAims
			if customWords != data.customWords { customWords = data.customWords }
			SharedSettings.postChange()
		} catch {
			learnedError = "Not applied: \(error.localizedDescription)"
		}
	}
	
	/// Restores a whole backup: settings, learned data and the script, then shows them.
	private func applyBackup(_ text: String) {
		do {
			try SettingsBackup.apply(text)
		} catch {
			learnedError = "Not imported: \(error.localizedDescription)"
			return
		}
		editingLight = false
		theme = KeyboardTheme.load()
		otherTheme = KeyboardTheme.loadLight() ?? theme
		importedThemes = SharedSettings.importedThemes
		autoTheme = SharedSettings.autoTheme
		customWords = SharedSettings.customWords
		doubleSpacePeriod = SharedSettings.doubleSpacePeriod
		toolsKeySide = SharedSettings.toolsKeySide
		devRow = SharedSettings.devRow
		autoPair = SharedSettings.autoPair
		sidePanelsInPortrait = SharedSettings.sidePanelsInPortrait
		skinTone = SharedSettings.skinTone
		dictionaryLanguage = SharedSettings.dictionaryLanguage
		script = ScriptFile.sync()
		loadLearnedJSON()
	}
	
	private func loadLearnedJSON() {
		let data = LearnedData.load()
		learnedTexts = data.parts
		savedLearnedTexts = learnedTexts
		keyAims = data.keyAims
		learnedError = nil
		learnedDirty = false
	}
	
	private var wordsSection: some View {
		Section {
			HStack {
				TextField("Add a word", text: $newWord)
					.autocorrectionDisabled()
					.onSubmit(addWord)
				Button("Add", action: addWord)
					.disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
			}
		} header: {
			Text("Custom words")
		} footer: {
			Text("Used by glide typing and suggestions. See and remove them under customWords in Learned data. Text Replacements from Settings › General › Keyboard work automatically.")
		}
	}
	
	private func addWord() {
		let word = newWord.trimmingCharacters(in: .whitespaces)
		guard !word.isEmpty, !customWords.contains(word) else { return }
		customWords.append(word)
		newWord = ""
		// Saved now, not in onChange, so the JSON field shows the new word.
		SharedSettings.customWords = customWords
		if !learnedDirty { loadLearnedJSON() }
	}
	
	private static let skinToneNames = ["No skin tone", "Light", "Medium-light", "Medium", "Medium-dark", "Dark"]
	
	/// The skin tone the keyboard gives suggested people and hand emoji.
	private var emojiSection: some View {
		let accent = Color(rgba: theme.accent ?? KeyboardTheme.defaultAccent)
		return Section {
			HStack(spacing: 4) {
				ForEach(0...5, id: \.self) { tone in
					let shape = RoundedRectangle(cornerRadius: 10)
					Button { skinTone = tone } label: {
						Text(EmojiWords.toned("🤷‍♀️", tone))
							.font(.system(size: 30))
							.frame(maxWidth: .infinity, minHeight: 48)
							.background(shape.fill(tone == skinTone ? accent.opacity(0.3) : .clear))
							.overlay(shape.stroke(tone == skinTone ? accent : .clear, lineWidth: 2))
					}
					.buttonStyle(.plain)
					.accessibilityLabel(Self.skinToneNames[tone])
					.accessibilityAddTraits(tone == skinTone ? .isSelected : [])
				}
			}
			NavigationLink("Emoji for words", value: KeyboardPage.emojiWords)
			Toggle("Leaving emoji search goes to ABC", isOn: $emojiSearchExitsToLetters)
				.onChange(of: emojiSearchExitsToLetters) { SharedSettings.postChange() }
			Button("Clear recent emoji", role: .destructive) {
				SharedSettings.recentEmoji = []
				SharedSettings.postChange()
				if !learnedDirty { loadLearnedJSON() }
			}
		} header: {
			Text("Emoji")
		} footer: {
			Text("Skin tone for people and hands in emoji suggestions. Typing a word like idk suggests its emoji: tapping one replaces the word, or after a space adds it after the word. Emoji for words lists them and lets you add your own. The emoji page keeps your last 40 emoji as recents.")
		}
	}
	
	// MARK: Format script
	
	private var scriptSection: some View {
		Section {
			LabeledContent("File", value: ScriptFile.location)
			if let link = ScriptFile.folderLink {
				Link(destination: link) { Label("Open folder in Files", systemImage: "folder") }
			}
			Button("Choose another file…") { pickingScript = true }
			if SharedSettings.formatScriptPicked {
				Button("Use the app's own file") { ScriptFile.useDefault(); script = ScriptFile.sync() }
			}
			TextField("Test input", text: $scriptInput, axis: .vertical)
				.font(.footnote)
			Text(scriptOutput)
				.font(.footnote.monospaced())
				.foregroundStyle(.secondary)
				.textSelection(.enabled)
			Button("Restore default script") { ScriptFile.write(ScriptFile.bundled); script = ScriptFile.sync() }
				.disabled(script == ScriptFile.bundled)
		} header: {
			Text("Format script")
		} footer: {
			Text("The keyboard's format key (tools page) runs this on selected text, or on the clipboard and pastes the result. Input is $text; return the new text. Edit the file in Files with any editor (Runestone…). The keyboard reads the file when it can, else the copy saved when this app last opened.")
		}
		.fileImporter(isPresented: $pickingScript, allowedContentTypes: [.javaScript, .sourceCode, .plainText]) { result in
			guard case .success(let url) = result else { return }
			ScriptFile.pick(url)
			script = ScriptFile.sync()
		}
	}
	
	private var scriptOutput: String {
		switch ScriptRunner.run(script, on: scriptInput) {
		case .success(let output): "→ " + output
		case .failure(.script(let message)): "Error: " + message
		case .failure(.notText): "Error: script must return text"
		}
	}
}

nonisolated private extension Color {
	init(rgba: KeyboardTheme.RGBA) {
		self.init(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
	}
}

nonisolated private extension KeyboardTheme.RGBA {
	init(_ color: Color) {
		let resolved = color.resolve(in: EnvironmentValues())
		self.init(red: Double(resolved.red), green: Double(resolved.green),
							blue: Double(resolved.blue), alpha: Double(resolved.opacity))
	}
}

#Preview {
	ContentView()
}

#Playground {
	_ = 1 + 2
}

extension Notification.Name {
	/// The keyboard flipped a toggle on its tools page.
	static let keyboardChangedSettings = Notification.Name("keyboardChangedSettings")
}

/// Copies of the debug log kept past its 2-minute window, in Documents/Debug logs (Files).
enum DebugLogFile {
	/// Saves the log's last 2 minutes; returns the file name, or nil when there is nothing.
	static func save() -> String? {
		guard let text = SharedSettings.debugLogURL.flatMap({ try? String(contentsOf: $0, encoding: .utf8) }) else { return nil }
		// Lines start with a CACurrentMediaTime stamp, the same clock in the keyboard and the app.
		let now = CACurrentMediaTime()
		let lines = text.split(separator: "\n").filter { line in
			line.split(separator: " ", maxSplits: 1).first.flatMap { Double($0) }.map { now - $0 < 120 } ?? false
		}
		guard !lines.isEmpty else { return nil }
		let folder = URL.documentsDirectory.appending(path: "Debug logs")
		try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
		let stamp = DateFormatter()
		stamp.dateFormat = "yyyy-MM-dd HH.mm.ss"
		let name = "debug " + stamp.string(from: .now) + ".log"
		do {
			try (lines.joined(separator: "\n") + "\n").write(to: folder.appending(path: name), atomically: true, encoding: .utf8)
		} catch {
			return nil
		}
		return name
	}
}

/// The keyboard's debug log, newest last.
struct DebugLogView: View {
	@State private var text = ""
	
	var body: some View {
		ScrollViewReader { proxy in
			ScrollView {
				Text(text.isEmpty ? "Nothing logged yet. Use the keyboard, then tap Refresh." : text)
					.font(.system(.caption, design: .monospaced))
					.textSelection(.enabled)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding()
				Color.clear.frame(height: 1).id("end")
			}
			.navigationTitle("Debug log")
			.toolbar {
				Button("Refresh") { load(); proxy.scrollTo("end") }
			}
			.onAppear { load(); proxy.scrollTo("end") }
		}
	}
	
	private func load() {
		text = SharedSettings.debugLogURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
	}
}

/// Return key labels the Try it field can ask for.
enum TestReturnKey: String, CaseIterable {
	case `return`, done, go, send, join, route, search, next, `continue`
	
	var label: SubmitLabel {
		switch self {
		case .return: .return
		case .done: .done
		case .go: .go
		case .send: .send
		case .join: .join
		case .route: .route
		case .search: .search
		case .next: .next
		case .continue: .continue
		}
	}
}

/// The letter keys at true proportions, each with its learned tap target drawn over it.
struct KeyAimPicture: View {
	let aim: KeyAim
	let accent: Color
	
	// Same geometry as KeyboardLayout's letter rows (design px).
	private static let rows: [(letters: String, x: Double, y: Double)] = [
		("qwertyuiop", 19, 0), ("asdfghjkl", 84, 169.5), ("zxcvbnm", 214, 339),
	]
	private static let size = CGSize(width: 1320, height: 490.5)
	
	var body: some View {
		Canvas { context, canvas in
			let scale = canvas.width / Self.size.width
			for row in Self.rows {
				for (index, letter) in row.letters.enumerated() {
					let key = CGRect(x: (row.x + Double(index) * 130) * scale, y: row.y * scale,
													 width: 112 * scale, height: 151.5 * scale)
					context.stroke(Path(roundedRect: key, cornerRadius: 6), with: .color(.gray.opacity(0.6)))
					let offset = aim.offset(for: String(letter))
					// Sized by the learned spread: a key tapped loosely draws bigger.
					let spread = aim.scale(for: String(letter))
					let target = key.offsetBy(dx: offset.x * scale, dy: offset.y * scale)
						.insetBy(dx: key.width * (1 - spread.width) / 2, dy: key.height * (1 - spread.height) / 2)
					context.fill(Path(roundedRect: target, cornerRadius: 6), with: .color(accent.opacity(0.35)))
					context.stroke(Path(roundedRect: target, cornerRadius: 6), with: .color(accent))
					context.draw(Text(String(letter)).font(.caption), at: CGPoint(x: target.midX, y: target.midY))
				}
			}
		}
		.aspectRatio(Self.size.width / Self.size.height, contentMode: .fit)
	}
}
