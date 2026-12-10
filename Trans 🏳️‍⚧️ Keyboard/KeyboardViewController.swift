//
//  KeyboardViewController.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Created by Shelby Marvell on 2026-10-18.
//

import UIKit

class KeyboardViewController: UIInputViewController, UIGestureRecognizerDelegate {
	
	private enum ShiftState { case off, on, locked }
	
	private enum CursorEdge { case up, down, left, right }
	
	private struct ActiveTouch {
		enum Mode: Equatable {
			case tap, glide, cursor, alternates, layerSlide(returnTo: KeyboardLayer)
			/// Already acted on (a swipe on the tools button); release does nothing more.
			case consumed
		}
		var key: Int
		var path: [CGPoint]
		var mode: Mode = .tap
		var cursorAnchor: CGPoint = .zero
		/// Edge the finger is held at in cursor mode, which keeps moving the caret.
		var cursorEdge: CursorEdge?
		var task: Task<Void, Never>?
		/// A held key has started repeating.
		var repeated = false
		/// A popup opened by resting on a key during a page slide (123): picking from it goes back here.
		var alternatesReturn: KeyboardLayer?
	}
	
	/// A word chosen from the suggestion bar (by glide or by tap). The bar keeps showing
	/// `options` with `word` highlighted, so another tap swaps it.
	private struct Pick {
		var word: String
		var options: [String]
	}
	
	/// Height in portrait (`SharedSettings.portraitHeight`, 271 by default: the stock keyboard's
	/// on a 440 pt wide iPhone).
	private var portraitHeight: CGFloat = 271
	private static let landscapeHeight: CGFloat = 207
	/// Glide starts once a touch on a letter travels this far (design px, about 1 key).
	private static let glideThreshold: CGFloat = 100
	/// Space-bar cursor: design px of drag per character / per line.
	private static let cursorColumnStep: CGFloat = 27
	private static let cursorLineStep: CGFloat = 40
	/// Holding the finger this close (design px) to the top or bottom edge keeps moving lines.
	private static let cursorEdgeZone: CGFloat = 20
	
	private let glassContainer = UIVisualEffectView(effect: UIGlassContainerEffect())
	private let touchSurface = TouchSurface()
	private let suggestionBar = UIStackView()
	/// How many suggestions the bar shows (`SharedSettings.suggestionCount`, 3 to 5).
	private var slots = 3
	private let alternatesView = AlternatesView()
	private let keyPopup = KeyPopupView()
	private let glideTrail = GlideTrailView()
	private let emojiPage = EmojiPageView()
	private let colorPage = ColorPageView()
	/// The emoji search typed so far, while the letter keys type into it instead of the text.
	private var emojiSearch: String?
	/// The word just glided into the search; backspace removes it whole, like a glided word.
	private var emojiSearchGlide: String?
	/// How far the results for a search are scrolled, kept when the bar redraws after a pick.
	private var emojiResultsScroll: (query: String, offset: CGFloat) = ("", 0)
	private var keyViews: [KeyView] = []
	private var keys: [KeySpec] = []
	private var heightConstraint: NSLayoutConstraint?
	
	private var layer: KeyboardLayer = .letters
	/// The page the tools page was opened from; the tools button goes back to it.
	private var layerBeforeTools: KeyboardLayer = .letters
	private var shift: ShiftState = .off
	private var lastShiftTap = Date.distantPast
	private var lastSpaceTap = Date.distantPast
	private var doubleSpacePeriod = true
	private var toolsKeySide = ToolsKeySide.right
	private var devRow = false
	private var autoPair = false
	/// Terminal mode: arrows type escape sequences; the bar shows Esc (`SharedSettings.terminalMode`).
	private var terminalMode = false
	/// Sliding right from ⌫ deletes forward (`SharedSettings.backspaceSwipeDeletesForward`).
	private var backspaceSwipeDeletesForward = false
	/// Hold time before a key's alt menu opens, also when resting on it in a page slide (`SharedSettings.altMenuDelay`).
	private var altMenuDelay = 350
	/// How long a notice stays up, in ms (`SharedSettings.noticeDuration`).
	private var noticeDuration = 1500
	/// Ctrl was tapped: the next letter types its control character.
	private var controlArmed = false
	/// Set while a held opener ("(" from its popup or the code keys) is typed: auto-close does
	/// the opposite of `autoPair` for it.
	private var flipPairing = false
	/// The style letters and digits type in. Back to Regular each time the keyboard appears.
	private var textStyle = TextStyle.regular {
		didSet {
			guard textStyle != oldValue else { return }
			history.style = textStyle
			refreshLabels()
			if layer != .tools { redrawBar?() }
		}
	}
	/// Text before the caret with styled letters read as plain ones (same character count),
	/// so words, shortcuts and suggestions work in any style.
	private var beforeInput: String? {
		textDocumentProxy.documentContextBeforeInput.map(TextStyle.plain)
	}
	/// The side panels in portrait too (the tools page's panel key, or the app's switch).
	private var sidePanelsInPortrait = false
	/// The top tool row above the letters (`SharedSettings.topToolRow`; hold the side panels key).
	private var topToolRow = false
	/// The suggestion bar and top tool row swapped (`SharedSettings.topRowFlipped`).
	private var topRowFlipped = false
	/// Points between the top tool row and the letters (`SharedSettings.topRowGap`).
	private var topRowGap: CGFloat = 0
	/// Distance from the keyboard's top to notices, in points (`SharedSettings.noticeTop`).
	private var noticeTop: CGFloat = 1
	/// The test notice is up (`SharedSettings.noticeTest`).
	private var noticeTestShown = false
	private var skinTone = 0
	/// The keyboard's own edits, for the undo and redo keys.
	private lazy var history = EditHistory { [unowned self] in textDocumentProxy }
	/// Where the finger was when an alternates popup opened; small moves keep the preselection.
	private var alternatesOrigin: CGPoint = .zero
	private var showsGlobe = false
	/// The focused field's keyboard type, and what it means for the keys.
	private var fieldKeyboardType: UIKeyboardType?
	private var fieldKind = FieldKind.text
	/// Landscape adds tool panels at both sides (see `KeyboardLayout.leftPanelWidth`).
	private var sidePanels = false
	private var theme = KeyboardTheme()
	private var activeTouches: [ObjectIdentifier: ActiveTouch] = [:]
	private var decoder: GlideDecoder?
	private var decoderExtraWords: [String]?
	/// The key points the decoder was built with (default centers moved by glide aim).
	private var decoderCenters: [Character: CGPoint] = [:]
	private var lastPick: Pick?
	private var shownSuggestions: [String] = []
	/// The words in the bar, without its emoji.
	private var shownWords: [String] = []
	/// Fix for a misspelled word being typed; space swaps it in (autocorrect).
	private var pendingCorrection: (typed: String, fix: String)?
	/// True while the bar shows next-word predictions rather than corrections or glide options.
	private var barShowsPredictions = false
	/// Shows the bar again as last asked, so a shift change restyles it ("the a it" → "THE A IT").
	private var redrawBar: (() -> Void)?
	/// What the bar offered for recent glided, picked or autocorrected words, most recent last.
	/// Backspacing (or moving the caret) to the end of one shows its bar again. A new line or
	/// field clears it.
	private var wordBars: [(word: String, options: [String])] = []
	
	private var predictor: NextWordPredictor?
	private var prefixModel: PrefixModel?
	private var learnedWords: [String: Int] = [:] {
		didSet {
			learnedWordsLowercased = learnedWords.reduce(into: [:]) { $0[$1.key.lowercased(), default: 0] += $1.value }
			letterOdds = nil
		}
	}
	/// `resolveTap`'s next-letter odds for the last prefix it saw.
	private var letterOdds: (prefix: String, odds: [Character: Double])?
	/// `learnedWords` by lowercase spelling, for lookups that ignore case (glide, tap model).
	private var learnedWordsLowercased: [String: Int] = [:]
	private var missedWords: [String: Int] = [:]
	/// Words removed from suggestions by holding them in the bar (lowercase).
	private var blockedWords: Set<String> = []
	/// A glided word the user just backspaced away; the word typed instead teaches glide.
	private var rejectedGlide: String?
	/// The tap aim of `aimLayout`, the layout on screen.
	private var keyAim = KeyAim()
	private var aimLayout = KeyAim.Layout.portrait
	private var aimChangesSinceSave = 0
	/// The current word's letter taps, learned when the word is kept (`learnAim`).
	private var pendingAim: [(letter: String, offset: CGPoint)] = []
	/// Where glides pass each letter in `aimLayout` (`SharedSettings.glideAimEnabled`); used by
	/// the decoder and learned from kept glides.
	private var glideAim = KeyAim()
	private var glideAimEnabled = true
	private var glideAimChangesSinceSave = 0
	/// The last glide's path (decoder space) and its options, learned once its word is kept.
	private var pendingGlide: (path: [CGPoint], options: [String])?
	/// Tap model: spread of taps around a key's target (design px), and how much the
	/// likely next letter counts against distance.
	private static let tapSigma = CGSize(width: 56, height: 67)
	private static let letterWeight = 0.5
	/// Apostrophe-less spelling → contraction, e.g. "im" → "I'm", from words.txt.
	private var contractions: [String: String] = [:]
	/// Apostrophe-less spellings that are also real words ("ill", "cant"): suggested, never auto-fixed.
	private var contractionKeysThatAreWords: Set<String> = []
	private var learnedPairs: [String: Int] = [:]
	
	private let textChecker = UITextChecker()
	private var customWords: Set<String> = []
	/// Words with a case of their own, by lowercase spelling: contact names ("Shelby"),
	/// added words ("nooOOOooOoooo"), learned words like addEventListener.
	private var spellings: [String: String] = [:]
	/// Settings > General > Keyboard > Text Replacements, as (shortcut, phrase).
	private var textReplacements: [(shortcut: String, phrase: String)] = []
	
	/// Our own input view, so it can report the height it wants (see `SizingInputView`).
	// .keyboard gives the system keyboard backdrop. Without it the clear keyboard showed the
	// previous keyboard (Emoji, or an old copy of this one) through it. Bar taps once missed
	// with this style, but the touch surface's 1% fill fixed those.
	private let sizingView = SizingInputView(frame: .zero, inputViewStyle: .keyboard)
	
	override func loadView() {
		sizingView.allowsSelfSizing = true
		sizingView.onHitTest = { [weak self] point, event in
			self?.debugLog("hittest \(Int(point.x)),\(Int(point.y)) type=\(event?.type.rawValue ?? -1)")
			self?.showTapDot(at: point)
		}
		inputView = sizingView
	}
	
	override func viewDidLoad() {
		super.viewDidLoad()
		// Light and dark mode can bring a different theme.
		registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, previous: UITraitCollection) in
			if previous.userInterfaceStyle != self.traitCollection.userInterfaceStyle { self.fieldAppearanceStale = true }
			self.applyAppearance()
		}
		view.backgroundColor = .clear
		inputView?.backgroundColor = .clear
		// Without this the input view keeps the system height and ignores our height constraint.
		inputView?.allowsSelfSizing = true
		
		glassContainer.frame = view.bounds
		glassContainer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		(glassContainer.effect as? UIGlassContainerEffect)?.spacing = 0
		view.addSubview(glassContainer)
		
		suggestionBar.axis = .horizontal
		suggestionBar.distribution = .fillEqually
		// Slots nearly touch, so words reach close to the dividers between them.
		suggestionBar.spacing = 1
		glassContainer.contentView.addSubview(suggestionBar)
		
		touchSurface.isMultipleTouchEnabled = true
		// iOS drops a still tap on a spot where the keyboard draws nothing (seen on the clear
		// suggestion bar; a slide across a word's letters still got through). A nearly invisible
		// fill makes every spot count, as Gboard's solid background does.
		touchSurface.backgroundColor = UIColor.black.withAlphaComponent(0.01)
		touchSurface.onTouches = { [weak self] phase, touches, event in
			self?.handle(phase, touches, event)
		}
		glassContainer.contentView.addSubview(touchSurface)
		// Above the touch surface, which it lets through outside its grid and category strip.
		emojiPage.isHidden = true
		emojiPage.onPick = { [weak self] emoji in
			self?.typeEmoji(emoji)
			if let name = EmojiCatalog.name(of: emoji) { self?.showNotice(name) }
		}
		emojiPage.onSwitch = { [weak self] in self?.showSymbols(!(self?.showsSymbols ?? false)) }
		glassContainer.contentView.addSubview(emojiPage)
		// Above the touch surface too, which gets ABC and ⌫ below it.
		colorPage.isHidden = true
		colorPage.onChange = { [weak self] _ in
			if self?.layer == .color { self?.showSuggestions([]) }
		}
		glassContainer.contentView.addSubview(colorPage)
		alternatesView.isHidden = true
		glideTrail.frame = view.bounds
		glideTrail.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		view.addSubview(glideTrail)
		keyPopup.isHidden = true
		view.addSubview(keyPopup)
		
		// Hairline along the top: taps above it land in the app, not the suggestion bar.
		let pixel = 1 / max(traitCollection.displayScale, 1)
		let topLine = FadedLine()
		topLine.backgroundColor = UIColor.label.withAlphaComponent(0.22)
		topLine.isUserInteractionEnabled = false
		// 80% wide, centered; resizing keeps the 10% margins.
		topLine.frame = CGRect(x: view.bounds.width * 0.1, y: 0, width: view.bounds.width * 0.8, height: pixel)
		topLine.autoresizingMask = [.flexibleWidth, .flexibleLeftMargin, .flexibleRightMargin, .flexibleBottomMargin]
		view.addSubview(topLine)
		view.addSubview(alternatesView)
		
		let height = view.heightAnchor.constraint(equalToConstant: portraitHeight)
		height.priority = .required - 1
		heightConstraint = height
		
		rebuildKeys()
	}
	
	/// Everything that isn't drawing the keys, run once the keyboard is on screen and working
	/// (the main loop's next turn after `viewDidAppear`), so the keys come up as fast as they can.
	private var setUpAfterRender = false
	/// Between `viewWillAppear` and `afterRender`: only drawing happens.
	private var waitingForRender = false
	private func afterRender() {
		waitingForRender = false
		if !setUpAfterRender {
			setUpAfterRender = true
			observeSettingChanges()
			// TEMP: logs where every touch lands and which view would receive it.
			let probe = UITapGestureRecognizer()
			probe.delegate = self
			probe.cancelsTouchesInView = false
			view.addGestureRecognizer(probe)
		}
		// Learning first: it starts glide's decoder. The rest isn't needed to type.
		loadLearning()
		if hasFullAccess && !SharedSettings.keyboardHasFullAccess {
			SharedSettings.keyboardHasFullAccess = true
			SharedSettings.postKeyboardChange()
		}
		loadEmojiPageIfNeeded()
	}
	
	/// The emoji page's emoji, read on first need: after render, or when the page opens first.
	private func loadEmojiPageIfNeeded() {
		if emojiPage.categories.isEmpty && !showsSymbols { emojiPage.categories = EmojiCatalog.categories }
	}
	
	/// TEMP: the suggestion bar sometimes gets no touches while keys do. Log any view in the
	/// keyboard's window, outside our own, that could cover the top strip and take them.
	private func logTopStripCovers() {
		guard debugLogging, let window = view.window else { return }
		let strip = CGRect(x: 0, y: view.convert(CGPoint.zero, to: window).y, width: window.bounds.width, height: 60)
		var found: [String] = []
		func walk(_ candidate: UIView, depth: Int) {
			guard candidate !== view, !candidate.isHidden, candidate.alpha > 0.01, depth < 12 else { return }
			let frame = candidate.convert(candidate.bounds, to: window)
			if frame.intersects(strip), candidate.isUserInteractionEnabled, !candidate.isDescendant(of: view),
				 !view.isDescendant(of: candidate) {
				found.append("\(type(of: candidate))@\(Int(frame.minY))+\(Int(frame.height))")
			}
			candidate.subviews.forEach { walk($0, depth: depth + 1) }
		}
		walk(window, depth: 0)
		let hit = window.hitTest(CGPoint(x: strip.midX, y: strip.minY + 25), with: nil)
		debugLog("top strip: hit=\(hit.map { String(describing: type(of: $0)) } ?? "nil") others=\(found)")
	}
	
	/// Debug aid: a green dot where the keyboard got a touch (the app draws red ones for
	/// touches that fell through to it).
	private func showTapDot(at point: CGPoint) {
		guard debugLogging else { return }
		SharedSettings.postDebugTap()
		guard debugTapDots else { return }
		let dot = UIView(frame: CGRect(x: point.x - 7, y: point.y - 7, width: 14, height: 14))
		dot.backgroundColor = .systemGreen
		dot.layer.cornerRadius = 7
		dot.isUserInteractionEnabled = false
		view.addSubview(dot)
		UIView.animate(withDuration: 0.4, delay: 1.2) { dot.alpha = 0 } completion: { _ in dot.removeFromSuperview() }
	}
	
	private var stallTimer: Timer?
	
	/// TEMP: logs main-thread stalls, only while Debug logging is on (it wakes 10 times a second).
	private func updateStallTimer() {
		guard debugLogging else { stallTimer?.invalidate(); stallTimer = nil; return }
		guard stallTimer == nil else { return }
		var lastBeat = CACurrentMediaTime()
		stallTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
			let now = CACurrentMediaTime()
			if now - lastBeat > 0.3 { MainActor.assumeIsolated { self?.debugLog("STALL \(String(format: "%.2f", now - lastBeat))s") } }
			lastBeat = now
		}
	}
	
	func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
		guard debugLogging else { return false }
		let point = touch.location(in: view)
		let hit = view.hitTest(point, with: nil)
		debugLog("touch \(Int(point.x)),\(Int(point.y)) hit=\(hit.map { String(describing: type(of: $0)) } ?? "nil") touchView=\(touch.view.map { String(describing: type(of: $0)) } ?? "nil")")
		return false
	}
	
	override func viewWillAppear(_ animated: Bool) {
		super.viewWillAppear(animated)
		appearedAt = Date()
		reachedHeight = false
		// The second is up: lay out again, so a keyboard still hidden as too short shows.
		DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { [weak self] in self?.view.setNeedsLayout() }
		emojiSearch = nil
		textStyle = .regular
		if showsSymbols { showSymbols(false) }
		wordBars = []  // a new field
		waitingForRender = true
		reloadSettings()
		updateFieldKind()
		updateAutoShift()
	}
	
	override func viewIsAppearing(_ animated: Bool) {
		super.viewIsAppearing(animated)
		// iOS ignores a keyboard height constraint added before the view is in its window.
		// The full request (with the constrained nudge view iOS needs) goes in before the first
		// frame, so the keyboard comes up at full height; viewDidAppear asks again in case.
		requestHeightAgain()
	}
	
	override func viewWillDisappear(_ animated: Bool) {
		super.viewWillDisappear(animated)
		saveKeyAim()
	}
	
	override func viewDidAppear(_ animated: Bool) {
		super.viewDidAppear(animated)
		// iOS first shows the keyboard at its default height and sometimes grants the
		// requested one only on a later layout pass: ask again once shown, and once more after.
		requestHeightAgain()
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.requestHeightAgain() }
		// Light or dark may have changed while the keyboard was away: pick the theme for now.
		applyAppearance()
		// The next turn of the main loop: the first frame is committed by then, and glide's
		// decoder (built in the background) starts as soon as possible.
		DispatchQueue.main.async { [weak self] in self?.afterRender() }
	}
	
	private var heightNudge: UIView?
	/// Height re-requests while iOS keeps the keyboard full-screen (`viewDidLayoutSubviews`).
	private var heightRetryPending = false
	private var heightRetries = 0
	/// When the keyboard last appeared, and whether it has been at its own height since. Until it
	/// has (for at most a second, so a height iOS never grants can't keep it hidden), a layout
	/// too short stays invisible too.
	private var appearedAt = Date.distantPast
	private var reachedHeight = false
	
	private func requestHeightAgain() {
		heightConstraint?.isActive = false
		updateHeight()
		sizingView.invalidateIntrinsicContentSize()
		heightConstraint?.isActive = true
		// iOS grants the height once the keyboard's view holds a subview laid out by
		// constraints to it (found via the tools-page notice): add an invisible one.
		heightNudge?.removeFromSuperview()
		let nudge = UIView()
		nudge.isUserInteractionEnabled = false
		nudge.translatesAutoresizingMaskIntoConstraints = false
		view.addSubview(nudge)
		NSLayoutConstraint.activate([
			nudge.topAnchor.constraint(equalTo: view.topAnchor),
			nudge.centerXAnchor.constraint(equalTo: view.centerXAnchor),
			nudge.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor),
			nudge.heightAnchor.constraint(equalToConstant: 0),
		])
		heightNudge = nudge
		view.setNeedsLayout()
		view.layoutIfNeeded()
		debugLog("height request -> \(Int(view.bounds.height))")
	}
	
	/// Reads the app's settings: on appear, and live when the app posts a change.
	private func reloadSettings() {
		theme = KeyboardTheme.current(dark: appearsDark)
		let oldBarFont = KeyboardFonts.bar
		KeyboardFonts.keys = KeyFontChoice.load(.keys)
		KeyboardFonts.bar = KeyFontChoice.load(.bar)
		doubleSpacePeriod = SharedSettings.doubleSpacePeriod
		toolsKeySide = SharedSettings.toolsKeySide
		slots = SharedSettings.suggestionCount
		KeyboardLayout.leftPanelWidth = SharedSettings.sidePanelWidth(right: false)
		KeyboardLayout.rightPanelWidth = SharedSettings.sidePanelWidth(right: true)
		devRow = SharedSettings.devRow
		autoPair = SharedSettings.autoPair
		terminalMode = SharedSettings.terminalMode
		backspaceSwipeDeletesForward = SharedSettings.backspaceSwipeDeletesForward
		altMenuDelay = SharedSettings.altMenuDelay
		noticeDuration = SharedSettings.noticeDuration
		portraitHeight = CGFloat(SharedSettings.portraitHeight)
		sidePanelsInPortrait = SharedSettings.sidePanelsInPortrait
		topToolRow = SharedSettings.topToolRow
		topRowFlipped = SharedSettings.topRowFlipped
		topRowGap = CGFloat(SharedSettings.topRowGap)
		noticeTop = CGFloat(SharedSettings.noticeTop)
		if noticeLabel.superview != nil { noticeLabel.frame.origin.y = noticeTop }
		// The test notice stays up while its switch is on; off, it goes.
		if SharedSettings.noticeTest != noticeTestShown {
			noticeTestShown = SharedSettings.noticeTest
			if noticeTestShown { showNotice("Lorem ipsum dolor sit amet, consectetur", untilReleased: true) } else { hideNotice() }
		}
		sidePanels = wantsSidePanels
		skinTone = SharedSettings.skinTone
		dictionaryLanguage = SharedSettings.dictionaryLanguage
		emojiPage.skinTone = skinTone
		EmojiWords.custom = SharedSettings.customEmoji
		debugLogging = SharedSettings.debugLogging
		debugTapDots = SharedSettings.debugTapDots
		updateStallTimer()
		rebuildKeys()
		if waitingForRender {
			// The bar fills in `afterRender`.
		} else if shownSuggestions.isEmpty {
			// Code mode turned off in the app: words again, not a blank bar.
			if devRow { showSuggestions([]) } else { showStartPredictionsIfAtWordStart() }
		} else if KeyboardFonts.bar != oldBarFont {
			redrawBar?()
		}
		applyAppearance()
		updateHeight()
		view.setNeedsLayout()
		view.layoutIfNeeded()
	}
	
	/// Learned data, key and glide aim, vocabulary and the word models: everything typing
	/// learns from or ranks with, but nothing the keys need to show. On appear it runs in
	/// `afterRender`; live changes from the app load it at once.
	/// Until the first load, nothing learned is written (`canLearn`), so the empty copies
	/// can't overwrite what's saved.
	private func loadLearning() {
		// Also live, so edits in the app's Learned data field aren't overwritten by old copies.
		learnedPairs = SharedSettings.learnedPairs
		learnedWords = SharedSettings.learnedWords
		// Glide's decoder first (built in the background), with the glide aim it aims at.
		aimLayout = currentAimLayout
		glideAimEnabled = SharedSettings.glideAimEnabled
		glideAim = SharedSettings.keyAim(aimLayout, .glide)
		glideAimChangesSinceSave = 0
		pendingGlide = nil
		loadVocabulary()
		missedWords = SharedSettings.missedWords
		blockedWords = Set(SharedSettings.blockedWords)
		keyAim = SharedSettings.keyAim(aimLayout)
		aimChangesSinceSave = 0
		learningLoaded = true
		rebuildDecoderForAim()
		loadPredictor()
		// Suggestions shown before now had no learned words: show them again with them.
		if lastPick == nil, activeTouches.isEmpty {
			if !currentWord.isEmpty { showTypingSuggestions() } else if devRow { showSuggestions([]) } else { showStartPredictionsIfAtWordStart() }
		}
	}
	
	private var learningLoaded = false
	/// Learned data may be written: Full Access, and the saved copy has been read.
	private var canLearn: Bool { hasFullAccess && learningLoaded }
	
	private func observeSettingChanges() {
		let observer = Unmanaged.passUnretained(self).toOpaque()
		let callback: CFNotificationCallback = { _, observer, name, _, _ in
			guard let observer else { return }
			let controller = Unmanaged<KeyboardViewController>.fromOpaque(observer).takeUnretainedValue()
			let pageRequest = name?.rawValue as String? == SharedSettings.pageRequestNotification
			Task { @MainActor in
				// Give the app's write a moment to reach the shared store before reading it.
				try? await Task.sleep(for: .milliseconds(120))
				if pageRequest {
					controller.showRequestedPage()
				} else {
					controller.reloadSettings()
					controller.loadLearning()
				}
			}
		}
		for name in [SharedSettings.changedNotification, SharedSettings.pageRequestNotification] {
			CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), observer, callback,
																			name as CFString, nil, .deliverImmediately)
		}
	}
	
	/// The app's field asked for a page: emoji for an emoji field, letters for a word field.
	private func showRequestedPage() {
		let target: KeyboardLayer = SharedSettings.requestedPage == "emoji" ? .emoji : .letters
		debugLog("page request \(target)")
		emojiSearch = nil
		if layer != target { switchLayer(target) }
	}
	
	deinit {
		CFNotificationCenterRemoveEveryObserver(CFNotificationCenterGetDarwinNotifyCenter(),
																						Unmanaged.passUnretained(self).toOpaque())
	}
	
	override func viewWillLayoutSubviews() {
		if showsGlobe != needsInputModeSwitchKey || sidePanels != wantsSidePanels {
			showsGlobe = needsInputModeSwitchKey
			sidePanels = wantsSidePanels
			rebuildKeys()
		}
		updateHeight()
		super.viewWillLayoutSubviews()
	}
	
	private func updateHeight() {
		let compact = view.window?.windowScene?.traitCollection.verticalSizeClass == .compact
		|| traitCollection.verticalSizeClass == .compact
		// The top tool row adds a row's height, so the other keys keep their size. Its gap adds
		// exactly `topRowGap` points on top (see `topRowGapDesign`).
		let height = compact
			? Self.landscapeHeight * (rowsTop + KeyboardLayout.keysAreaHeight) / (keysTop + KeyboardLayout.keysAreaHeight)
			: portraitHeight * (rowsTop - topRowGapDesign + KeyboardLayout.keysAreaHeight) / (keysTop + KeyboardLayout.keysAreaHeight)
				+ (topToolRow ? topRowGap : 0)
		if heightConstraint?.constant != height { heightConstraint?.constant = height }
		sizingView.preferredHeight = height
		// The host sizes the keyboard from this, not from our constraints, on current iOS.
		if preferredContentSize.height != height { preferredContentSize = CGSize(width: 0, height: height) }
	}
	
	private var loggedHeight: CGFloat = 0
	private var loggedShape = ""
	
	override func viewDidLayoutSubviews() {
		super.viewDidLayoutSubviews()
		if view.bounds.height != loggedHeight {
			loggedHeight = view.bounds.height
			debugLog("height now \(Int(loggedHeight)) layer=\(layer)")
		}
		// On first showing, iOS lays the keyboard out full-screen (956 pt on this phone) for up
		// to 0.4 s before the requested height: keys scaled to that showed huge and stretched.
		// Stay invisible until the height is the keyboard's own.
		let tooTall = view.bounds.height > max(preferredContentSize.height, Self.landscapeHeight) * 1.5
		// After that, iOS sometimes shows its default 224 pt for about 0.2 s: the keyboard popped
		// down and back up (seen when an app reloads it on a light/dark switch).
		let tooShort = view.bounds.height < preferredContentSize.height * 0.9
		if !tooTall, !tooShort { reachedHeight = true }
		let settling = !reachedHeight && Date().timeIntervalSince(appearedAt) < 1
		view.alpha = tooTall || (tooShort && settling) ? 0 : 1
		// Sometimes iOS kept it full-screen for seconds: keep asking for the height until granted.
		if tooTall, view.window != nil, !heightRetryPending, heightRetries < 20 {
			heightRetryPending = true
			heightRetries += 1
			DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
				guard let self else { return }
				heightRetryPending = false
				// Granted meanwhile: nothing to ask.
				guard view.bounds.height > max(preferredContentSize.height, Self.landscapeHeight) * 1.5 else { return }
				debugLog("height retry \(heightRetries) at \(Int(view.bounds.height))")
				requestHeightAgain()
				view.setNeedsLayout()
			}
		} else if !tooTall {
			heightRetries = 0
		}
		// TEMP: is the view taller than the container iOS gives it? Touches outside it are lost.
		let containerHeight = view.superview?.bounds.height ?? -1
		let windowHeight = view.window?.bounds.height ?? -1
		let frameInWindow = view.window.map { view.convert(view.bounds, to: $0) } ?? .zero
		let shape = "view=\(Int(view.bounds.height)) container=\(Int(containerHeight)) window=\(Int(windowHeight)) top=\(Int(frameInWindow.minY))"
		if shape != loggedShape {
			loggedShape = shape
			debugLog(shape)
		}
		let scale = designScale
		// The bar's touch area runs down to the key area; its capsules stay small,
		// which keeps a visible gap above the top key row.
		// The bar starts right of the tools button.
		let barX = keys.filter { $0.frame.midY >= barTop && $0.frame.midY <= barTop + keysTop }.map { viewRect($0.frame).maxX + 4 }.max() ?? 8
		suggestionBar.frame = CGRect(x: barX, y: barTop * scale.y, width: view.bounds.width - 8 - barX,
																 height: keysTop * scale.y)
		// The surface also covers the bar: bar taps are handled here like key taps
		// (see handleBarTouch), not by the buttons themselves.
		touchSurface.frame = view.bounds
		emojiPage.frame = view.bounds
		let emojiOffset = rowsTop - KeyboardLayout.keysTop
		emojiPage.gridFrame = viewRect(KeyboardLayout.emojiGridFrame.offsetBy(dx: 0, dy: emojiOffset))
		emojiPage.categoryFrame = viewRect(KeyboardLayout.emojiCategoryFrame.offsetBy(dx: 0, dy: emojiOffset))
		colorPage.frame = view.bounds
		colorPage.controlsFrame = viewRect(KeyboardLayout.emojiGridFrame.offsetBy(dx: 0, dy: emojiOffset))
		let radius = 9 * min(scale.x, scale.y) * 3
		for (index, key) in keys.enumerated() {
			keyViews[index].frame = viewRect(key.frame)
			keyViews[index].setCornerRadius(radius)
		}
	}
	
	// TEMP: tap debugging, when Debug logging is on in the app. Appends to Library/debug.log
	// in the App Group container and keeps only the last two minutes.
	private var debugLogging = false
	private var debugTapDots = true
	private var lastLogTrim: CFTimeInterval = 0
	
	private func debugLog(_ message: String) {
		guard debugLogging, let url = SharedSettings.debugLogURL else { return }
		let now = CACurrentMediaTime()
		guard let data = "\(String(format: "%.3f", now)) \(message)\n".data(using: .utf8) else { return }
		if let handle = try? FileHandle(forWritingTo: url) {
			handle.seekToEndOfFile(); handle.write(data); try? handle.close()
		} else {
			try? data.write(to: url)
		}
		if now - lastLogTrim > 30 {
			lastLogTrim = now
			let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
			// Lines start with a CACurrentMediaTime stamp; anything else is from an old format.
			let kept = text.split(separator: "\n").filter { line in
				line.split(separator: " ", maxSplits: 1).first.flatMap { Double($0) }.map { now - $0 < 120 } ?? false
			}
			try? (kept.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
		}
	}
	
	/// Cursor moved (by tapping in the text, arrows or the space-bar trackpad): offer
	/// suggestions for the word that now ends at the caret.
	override func selectionDidChange(_ textInput: UITextInput?) {
		super.selectionDidChange(textInput)
		debugLog("selectionDidChange")
		// The caret left the glided or picked word (a tap in the text): typing on starts fresh.
		if let pick = lastPick, beforeInput?.hasSuffix(pick.word) != true {
			lastPick = nil
		}
		showSuggestionsForWordAtCaret()
		// On the color page, selecting a color ("#9370db", "hsl(…)", "oklch(…)") loads it.
		if layer == .color, let selected = textDocumentProxy.selectedText { colorPage.load(from: selected) }
	}
	
	private func showSuggestionsForWordAtCaret() {
		// Not while a finger is down (e.g. mid space-bar drag): on release or a tap in the text.
		guard activeTouches.isEmpty else { return }
		let next = textDocumentProxy.documentContextAfterInput?.first
		guard next.map({ !($0.isLetter || $0.isNumber) }) ?? true, !currentWord.isEmpty else { return }
		lastPick = nil
		if !showRememberedBar() { showTypingSuggestions() }
	}
	
	/// After the keyboard moved the caret (space-bar drag, arrows, word moves): the word that
	/// ends there, next-word predictions between words, or nothing inside a word.
	private func showBarAfterCursorMove() {
		guard activeTouches.isEmpty else { return }
		lastPick = nil
		updateAutoShift()
		let next = textDocumentProxy.documentContextAfterInput?.first
		if currentWord.isEmpty {
			showPredictions()
		} else if next.map({ $0.isLetter || $0.isNumber }) == true {
			showSuggestions([])
		} else if !showRememberedBar() {
			showTypingSuggestions()
		}
	}
	
	override func textDidChange(_ textInput: UITextInput?) {
		debugLog("textDidChange")
		// The app has just changed the document's contents, the document context has been updated.
		updateFieldKind()
		fieldAppearanceStale = false
		applyAppearance()
		if (beforeInput ?? "").isEmpty,
			 (textDocumentProxy.documentContextAfterInput ?? "").isEmpty {
			// The field was emptied (a chat's Send): start fresh, like a new field.
			lastPick = nil
			pendingCorrection = nil
			rejectedGlide = nil
			wordBars = []
		}
		updateAutoShift()
		showStartPredictionsIfAtWordStart()
	}
	
	/// At the start of the field or after a space/new line, offer first-word predictions.
	private func showStartPredictionsIfAtWordStart() {
		guard activeTouches.isEmpty, lastPick == nil, currentWord.isEmpty else { return }
		let last = beforeInput?.last
		guard last == nil || last!.isWhitespace else { return }
		showPredictions()
	}
	
	// MARK: - Keys
	
	/// Points per design px.
	private var designScale: CGPoint {
		CGPoint(x: view.bounds.width / (designMaxX - designMinX),
						y: view.bounds.height / (rowsTop + KeyboardLayout.keysAreaHeight))
	}
	
	/// Landscape always has them (portrait phones are at most 440 pt wide); portrait if turned on.
	private var wantsSidePanels: Bool { view.bounds.width > 600 || sidePanelsInPortrait }
	
	/// Which tap aim the keys on screen use.
	private var currentAimLayout: KeyAim.Layout {
		view.bounds.width > 600 ? .landscape : sidePanels ? .sidePanels : .portrait
	}
	
	/// Saves the old layout's aim and loads the new one's after a rotation or panel toggle.
	private func switchAimLayoutIfNeeded() {
		let layout = currentAimLayout
		guard layout != aimLayout else { return }
		saveKeyAim()
		pendingAim = []
		pendingGlide = nil
		aimLayout = layout
		keyAim = SharedSettings.keyAim(layout)
		glideAim = SharedSettings.keyAim(layout, .glide)
		rebuildDecoderForAim()
		debugLog("key aim layout \(layout)")
	}
	
	private func saveKeyAim() {
		guard canLearn else { return }
		if aimChangesSinceSave > 0 {
			aimChangesSinceSave = 0
			SharedSettings.setKeyAim(keyAim, for: aimLayout)
		}
		if glideAimChangesSinceSave > 0 {
			glideAimChangesSinceSave = 0
			SharedSettings.setKeyAim(glideAim, for: aimLayout, .glide)
		}
	}
	
	/// The design-space span across the view's width; wider when the side panels show.
	private var designMinX: CGFloat { sidePanels ? -KeyboardLayout.leftPanelWidth : 0 }
	private var designMaxX: CGFloat { KeyboardLayout.designSize.width + (sidePanels ? KeyboardLayout.rightPanelWidth : 0) }
	
	/// Converts a design-space rectangle to view points.
	private func viewRect(_ rect: CGRect) -> CGRect {
		let scale = designScale
		return CGRect(x: (rect.minX - designMinX) * scale.x, y: rect.minY * scale.y,
									width: rect.width * scale.x, height: rect.height * scale.y)
	}
	
	/// Top of the key rows in design space. iOS fixes the keyboard's height, so the key-size
	/// setting moves this instead: bigger keys, slimmer suggestion bar (at least 75 px).
	private var keysTop: CGFloat {
		let limits = KeyboardTheme.keySizeLimits
		let size = CGFloat(min(max(theme.keySize ?? 1, limits.lowerBound), limits.upperBound))
		return max(75, KeyboardLayout.designSize.height / size - KeyboardLayout.keysAreaHeight)
	}
	
	/// Top of the four main key rows: below the top tool row when it shows.
	private var rowsTop: CGFloat { keysTop + (topToolRow ? KeyboardLayout.rowPitch : 0) + topRowGapDesign }

	/// The top tool row's gap in design units. The portrait height grows by `topRowGap` points
	/// on top of the rows, so the design scale stays what it was and the gap draws as that many points.
	private var topRowGapDesign: CGFloat {
		topToolRow ? topRowGap * (keysTop + KeyboardLayout.keysAreaHeight) / portraitHeight : 0
	}

	/// Top of the suggestion bar's band in design space: 0, or below the tool row when flipped.
	private var barTop: CGFloat {
		topToolRow && topRowFlipped ? KeyboardLayout.rowPitch + topRowGapDesign : 0
	}

	private func rebuildKeys() {
		switchAimLayoutIfNeeded()
		keys = KeyboardLayout.keys(for: layer, showsGlobe: showsGlobe, field: fieldKind,
															 sidePanels: sidePanels, toolsKeySide: toolsKeySide, terminalMode: terminalMode,
															 top: keysTop, topRow: topToolRow, topRowFlipped: topRowFlipped, topRowGap: topRowGapDesign)
		while keyViews.count < keys.count {
			let keyView = KeyView()
			glassContainer.contentView.insertSubview(keyView, belowSubview: touchSurface)
			keyViews.append(keyView)
		}
		for (index, keyView) in keyViews.enumerated() {
			keyView.isHidden = index >= keys.count
		}
		let showsEmoji = layer == .emoji
		if showsEmoji && emojiPage.isHidden {
			emojiPage.skinTone = skinTone
			emojiPage.recents = showsSymbols ? SharedSettings.recentSymbols : SharedSettings.recentEmoji
			emojiPage.showStart()
		}
		emojiPage.isHidden = !showsEmoji
		if layer == .color && colorPage.isHidden {
			// A selected color ("#9370db", "hsl(…)", "oklch(…)") opens in the picker.
			if let selected = textDocumentProxy.selectedText { colorPage.load(from: selected) }
		}
		colorPage.isHidden = layer != .color
		applyAppearance()
		view.setNeedsLayout()
	}
	
	/// Types an emoji from the emoji page and puts it first in recents.
	private func typeEmoji(_ emoji: String) {
		debugLog("emoji page \(emoji)")
		history.begin(.other)
		history.insert(emoji)
		lastPick = nil
		pendingCorrection = nil
		if showsSymbols {
			let recents = Array(([emoji] + SharedSettings.recentSymbols.filter { $0 != emoji }).prefix(40))
			if hasFullAccess { SharedSettings.recentSymbols = recents }
		} else {
			let recents = Array(([emoji] + SharedSettings.recentEmoji.filter { $0 != emoji }).prefix(40))
			if hasFullAccess { SharedSettings.recentEmoji = recents }
		}
		showPredictions()
	}
	
	/// The emoji page shows symbols instead of emoji (or back), with their own recents and bar.
	private var showsSymbols = false
	
	private func showSymbols(_ symbols: Bool) {
		showsSymbols = symbols
		emojiPage.categories = symbols ? SymbolCatalog.categories : EmojiCatalog.categories
		emojiPage.recents = symbols ? SharedSettings.recentSymbols : SharedSettings.recentEmoji
		emojiPage.showStart()
		if layer == .emoji && emojiSearch == nil { showSuggestions([]) }
	}
	
	/// Set while a light/dark change reloads the settings, so that reload can't start another.
	private var switchingTheme = false
	
	/// Set when the system turns light or dark, cleared at the field's next text change. A field
	/// such as Aloha Browser's address bar asks for a dark keyboard in dark mode and keeps asking until its
	/// next text change, so after a switch to light (from Control Center) the keyboard stayed dark,
	/// white text and all, until then. Meanwhile the system decides.
	private var fieldAppearanceStale = false
	
	/// The field asks for a dark keyboard (and has asked since the last light/dark switch).
	private var fieldAsksDark: Bool {
		!fieldAppearanceStale && textDocumentProxy.keyboardAppearance == .dark
	}
	
	/// Dark keyboard: the field asks for one, or the system is in dark mode.
	private var appearsDark: Bool {
		fieldAsksDark || traitCollection.userInterfaceStyle == .dark
	}
	
	private func applyAppearance() {
		let dark = fieldAsksDark
		// On the view, not the controller: an override on the controller hid the system's own
		// light/dark from `traitCollection`, so once a dark field had set it, going light never
		// reached the trait-change handler and the light theme never came back.
		view.overrideUserInterfaceStyle = dark ? .dark : .unspecified
		let appearance = "dark=\(appearsDark) field=\(dark ? "dark" : "default") system=\(traitCollection.userInterfaceStyle == .dark ? "dark" : "light") theme=\(theme.name ?? "-")"
		if appearance != loggedAppearance { loggedAppearance = appearance; debugLog("appearance \(appearance)") }
		// Switching themes by appearance: a light/dark change brings the other theme.
		if SharedSettings.autoTheme, !switchingTheme, KeyboardTheme.current(dark: appearsDark) != theme {
			switchingTheme = true
			defer { switchingTheme = false }
			return reloadSettings()
		}
		
		let labelColor = theme.label.map(UIColor.init(rgba:)) ?? .label
		emojiPage.labelColor = barTextColor
		colorPage.labelColor = barTextColor
		for (index, key) in keys.enumerated() {
			keyViews[index].configure(style: theme.glass, tint: theme.keyColor(key.kind).map(UIColor.init(rgba:)),
																flatColor: flatColor(key.kind), labelColor: labelColor,
																border: theme.border(key.kind).map(UIColor.init(rgba:)),
																borderWidth: theme.borderWidth(key.kind))
			setContent(of: keyViews[index], for: key.action)
			keyViews[index].setHint(layer == .letters ? key.hint : nil)
		}
		// Light ↔ dark: redraw the bar, so its words, dividers and chevrons all take the new color.
		if barTextColor != barColorShown {
			barColorShown = barTextColor
			redrawBar?()
		}
		// The theme's popup color makes both popups solid; without one they keep their own looks.
		let popup = theme.popup.map(UIColor.init(rgba:))
		keyPopup.configure(style: popup == nil ? theme.glass : .flat, tint: theme.letterKey.map(UIColor.init(rgba:)),
											 flatColor: popup ?? flatColor(.letter), labelColor: labelColor)
		alternatesView.setBackground(popup, labelColor: popup == nil ? .label : labelColor)
		glideTrail.color = theme.trail.map(UIColor.init(rgba:))
		?? theme.specialKey.map { UIColor(rgba: KeyboardTheme.RGBA(red: $0.red, green: $0.green, blue: $0.blue, alpha: 1)) }
		?? view.tintColor
		glideTrail.width = theme.trailWidth ?? KeyboardTheme.defaultTrailWidth
	}
	
	/// Solid key color for the flat style: the user's tint at full opacity, or classic gray/white.
	/// Solid key color for the flat style: the user's color (its own opacity from the picker),
	/// or classic gray/white.
	private func flatColor(_ kind: KeyboardTheme.KeyKind) -> UIColor {
		if let tint = theme.keyColor(kind) {
			return UIColor(rgba: tint)
		}
		let special = kind == .special
		return UIColor { traits in
			let dark = traits.userInterfaceStyle == .dark
			return UIColor(white: special ? (dark ? 0.27 : 0.68) : (dark ? 0.42 : 1), alpha: 1)
		}
	}
	
	/// Shows the enlarged-letter popup above the character key at `index`, or hides it.
	private func updatePopup(for index: Int?) {
		guard let index, keys.indices.contains(index), case .character(let character) = keys[index].action else {
			keyPopup.isHidden = true
			return
		}
		let keyRect = viewRect(keys[index].frame)
		let text = character == "\t" ? "⇥" : textStyle.apply(shift == .off ? character : character.uppercased())
		keyPopup.show(text, above: keyRect, in: view.bounds)
	}
	
	private func setContent(of keyView: KeyView, for action: KeyAction) {
		switch action {
		case .character("\t"):
			keyView.show(text: "⇥", size: 22)
		case .character(let character):
			keyView.show(text: textStyle.apply(shift == .off ? character : character.uppercased()), size: 22)
		case .shift:
			keyView.show(symbol: ["shift", "shift.fill", "capslock.fill"][shift == .off ? 0 : shift == .on ? 1 : 2])
		case .backspace:
			keyView.show(symbol: "delete.left")
		case .space where layer == .numpad:
			// Small and among digits there, so it says what it is: ␣.
			keyView.show(symbol: "space")
		case .space:
			keyView.show(text: "", size: 16)
		case .globe:
			keyView.show(symbol: "globe")
		case .nextKeyboard:
			keyView.show(symbol: "face.smiling")
		case .layer(.tools) where layer == .tools:
			// On the tools page the tools key goes back.
			keyView.show(text: textStyle.apply("ABC"), size: 17)
		case .layer(.tools):
			let icon = theme.toolsIcon ?? KeyboardTheme.defaultToolsIcon
			if icon.count > 1, UIImage(systemName: icon) != nil {
				keyView.show(symbol: icon)
			} else {
				// ⚧ sits low in its line and looked below center, so it alone is raised; letters,
				// emoji and most symbols already look centered.
				keyView.show(text: icon, size: 24, raise: icon.hasPrefix("\u{26A7}") ? 2.5 : 0)
			}
		case .layer(let target):
			keyView.show(text: textStyle.apply(target == .letters ? "ABC" : target == .numbers ? "123" : "#+="), size: 17)
		case .tool(let tool):
			switch tool {
			case .left: keyView.show(symbol: "arrow.left")
			case .right: keyView.show(symbol: "arrow.right")
			case .up: keyView.show(symbol: "arrow.up")
			case .down: keyView.show(symbol: "arrow.down")
			case .lineStart: keyView.show(symbol: "arrow.left.to.line")
			case .lineEnd: keyView.show(symbol: "arrow.right.to.line")
			case .wordStart: keyView.show(symbol: "chevron.backward.2")
			case .wordEnd: keyView.show(symbol: "chevron.forward.2")
			case .deleteForward: keyView.show(symbol: "delete.right")
			case .copy: keyView.show(text: "⧉", size: 24)
			case .cut: keyView.show(text: "✂\u{FE0E}", size: 24)
			case .paste: keyView.show(symbol: "clipboard")
			case .format: keyView.show(text: "✎", size: 24)
			case .undo: keyView.show(symbol: "arrow.uturn.backward")
			case .redo: keyView.show(symbol: "arrow.uturn.forward")
			case .openApp: keyView.show(symbol: "gearshape")
			case .dismiss: keyView.show(symbol: "keyboard.chevron.compact.down")
			case .devKeys:
				keyView.show(symbol: devRow ? "curlybraces.square.fill" : "curlybraces.square")
				showToggle(devRow, on: keyView)
			case .autoPair:
				keyView.show(symbol: "parentheses")
				showToggle(autoPair, on: keyView)
			case .sidePanels:
				keyView.show(symbol: "rectangle.split.3x1")
				showToggle(sidePanelsInPortrait, on: keyView)
			case .colorPicker: keyView.show(symbol: "eyedropper")
			case .terminal:
				keyView.show(symbol: "apple.terminal")
				showToggle(terminalMode, on: keyView)
			case .escape: keyView.show(text: "esc", size: 17)
			case .control:
				keyView.show(text: "ctrl", size: 17)
				showToggle(controlArmed, on: keyView)
			case .textStyle:
				keyView.show(text: textStyle == .regular ? "𝙰𝓑𝑪" : textStyle.apply("Aa"), size: 18, stacked: true)
				showToggle(textStyle != .regular, on: keyView)
			}
		case .returnKey:
			if let title = returnTitle {
				keyView.show(text: title, size: 17)
			} else {
				keyView.show(symbol: "return.left")
			}
		}
	}
	
	private var returnTitle: String? {
		switch textDocumentProxy.returnKeyType ?? .default {
		case .go: "Go"
		case .google, .yahoo, .search: "Search"
		case .join: "Join"
		case .next: "Next"
		case .route: "Route"
		case .send: "Send"
		case .done: "Done"
		case .emergencyCall: "Call"
		case .continue: "Continue"
		default: nil
		}
	}
	
	/// Text drawn on the keyboard's backdrop rather than on keys (suggestions, emoji page bar):
	/// the system label color, so it stays readable in light mode whatever the key label color.
	/// The system's label color for the light or dark the theme follows (`appearsDark`). Resolved
	/// here, not left dynamic: after a dark → light switch the bar's buttons kept dynamic `.label`
	/// white while the theme went light (seen 2026-12-06).
	private var barTextColor: UIColor { UIColor.label.resolvedColor(with: appearanceTraits) }
	private var barColorShown: UIColor?
	/// The last appearance logged: logged only when it changes (it ran several times a keystroke).
	private var loggedAppearance = ""
	private var appearanceTraits: UITraitCollection { UITraitCollection(userInterfaceStyle: appearsDark ? .dark : .light) }
	
	/// A toggle key's icon: full label color when on, faded when off. (Not the glide color:
	/// keys can be that color too, which hid the icon.)
	private func showToggle(_ isOn: Bool, on keyView: KeyView) {
		let color = theme.label.map(UIColor.init(rgba:)) ?? .label
		keyView.icon.tintColor = isOn ? color : color.withAlphaComponent(0.35)
	}
	
	private func refreshLabels() {
		for (index, key) in keys.enumerated() {
			setContent(of: keyViews[index], for: key.action)
			keyViews[index].setHint(layer == .letters ? key.hint : nil)
		}
	}
	
	// MARK: - Touches
	
	private func handle(_ phase: TouchSurface.Phase, _ touches: Set<UITouch>, _ event: UIEvent?) {
		for touch in touches {
			let id = ObjectIdentifier(touch)
			if handleBarTouch(phase, touch, id) { continue }
			let point = designPoint(touch)
			switch phase {
			case .began:
				touchBegan(id, at: point)
			case .moved:
				touchMoved(id, to: point)
			case .ended:
				touchMoved(id, to: point)
				touchEnded(id, at: point)
			case .cancelled:
				if let active = activeTouches.removeValue(forKey: id) { finish(active) }
			}
			if let key = activeTouches[id]?.key ?? keyIndex(at: point),
				 keys.indices.contains(key), keys[key].action == .globe, let event {
				handleInputModeList(from: touchSurface, with: event)
			}
		}
	}
	
	/// Touches that began on the suggestion bar, and the bar button under each.
	private var barTouches: [ObjectIdentifier: UIButton?] = [:]
	/// When each bar touch began, so a held code key ("(") can flip auto-close.
	private var barTouchStarts: [ObjectIdentifier: TimeInterval] = [:]
	/// Holding a suggestion 0.5 s offers to remove it, like Gboard.
	private var barHolds: [ObjectIdentifier: DispatchWorkItem] = [:]
	/// Bar touches that started on the scrolling emoji results: the row and the last x.
	/// Slides along a scrolling bar row: where the finger was and when, how far it went, and its
	/// speed (points per second, smoothed) so the row can coast on after release.
	private var barDrags: [ObjectIdentifier: (row: EmojiResultsRow, lastX: CGFloat, moved: CGFloat,
																					 time: TimeInterval, velocity: CGFloat)] = [:]
	
	/// Bar taps go through the touch surface like key taps (experiment: the bar's own buttons
	/// sometimes got no touches). A touch that starts on the bar presses the button under it
	/// when it ends. Returns true when the touch belongs to the bar.
	private func handleBarTouch(_ phase: TouchSurface.Phase, _ touch: UITouch, _ id: ObjectIdentifier) -> Bool {
		if phase == .began {
			let point = touch.location(in: view)
			// Left of the bar is the tools button, a key.
			guard point.y >= suggestionBar.frame.minY, point.y < suggestionBar.frame.maxY,
						point.x >= suggestionBar.frame.minX else { return false }
			let button = barButton(at: point)
			barTouches[id] = button
			barTouchStarts[id] = touch.timestamp
			var ancestor = button?.superview
			while let view = ancestor, !(view is EmojiResultsRow) { ancestor = view.superview }
			if let row = ancestor as? EmojiResultsRow {
				row.stopCoasting()
				barDrags[id] = (row, point.x, 0, touch.timestamp, 0)
			}
			debugLog("bar down \(button?.configuration?.title ?? "-")")
			if let title = button?.configuration?.title, let name = EmojiCatalog.name(of: title) { showNotice(name, untilReleased: true) }
			if let word = (button as? SuggestionButton)?.removableWord {
				let hold = DispatchWorkItem { [weak self] in
					guard let self, barTouches[id] != nil, (barDrags[id]?.moved ?? 0) < 10 else { return }
					// The release no longer picks the word.
					barTouches[id] = .some(nil)
					showRemoveSuggestion(word)
				}
				barHolds[id] = hold
				DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: hold)
			}
			return true
		}
		guard let button = barTouches[id] else { return false }
		// Sliding along the emoji results scrolls them; a slide is not a tap.
		let x = touch.location(in: view).x
		if var drag = barDrags[id] {
			drag.row.scroll(by: drag.lastX - x)
			drag.moved += abs(x - drag.lastX)
			let elapsed = touch.timestamp - drag.time
			if elapsed > 0.001 {
				drag.velocity = drag.velocity * 0.3 + (drag.lastX - x) / CGFloat(elapsed) * 0.7
				drag.time = touch.timestamp
			}
			drag.lastX = x
			barDrags[id] = drag
		}
		switch phase {
		case .ended, .cancelled:
			hideNotice()
		default:
			break
		}
		switch phase {
		case .ended:
			barTouches[id] = nil
			barHolds.removeValue(forKey: id)?.cancel()
			defer { barTouchStarts[id] = nil }
			let drag = barDrags.removeValue(forKey: id)
			if touch.location(in: view).y < 0 {
				// Slid up off the keyboard: the suggestion is not picked.
				debugLog("bar up above keyboard: cancelled")
			} else if (drag?.moved ?? 0) < 10 {
				// A code key opener held 0.35 s types with auto-close flipped.
				let held = touch.timestamp - (barTouchStarts[id] ?? touch.timestamp) >= 0.35
				let title = button?.configuration?.title ?? ""
				flipPairing = held && devRow && title.count == 1 && KeyboardLayout.pairOpeners.contains(Character(title))
				button?.sendActions(for: .touchUpInside)
				flipPairing = false
			} else if let drag, touch.timestamp - drag.time < 0.08 {
				// Released while moving: the row coasts on and slows, like a scroll view.
				drag.row.coast(velocity: drag.velocity)
			}
		case .cancelled:
			barTouches[id] = nil
			barHolds.removeValue(forKey: id)?.cancel()
			barTouchStarts[id] = nil
			barDrags[id] = nil
		default:
			break
		}
		return true
	}
	
	private func barButton(at point: CGPoint) -> UIButton? {
		var found: UIButton?
		func walk(_ candidate: UIView) {
			// Scrolled-away results sit outside their clipping row: skip them.
			if candidate.clipsToBounds, !candidate.convert(candidate.bounds, to: view).contains(point) { return }
			if let button = candidate as? UIButton,
				 button.convert(button.bounds, to: view).contains(point) { found = button }
			candidate.subviews.forEach(walk)
		}
		walk(suggestionBar)
		return found
	}
	
	private func designPoint(_ touch: UITouch) -> CGPoint {
		let point = touch.location(in: view)
		let scale = designScale
		return CGPoint(x: point.x / scale.x + designMinX, y: point.y / scale.y)
	}
	
	/// The key under `point`, or the nearest one so gaps between keys still hit.
	private func keyIndex(at point: CGPoint) -> Int? {
		keys.indices.min { distance(point, keys[$0].frame) < distance(point, keys[$1].frame) }
	}
	
	private func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
		hypot(max(rect.minX - point.x, 0, point.x - rect.maxX), max(rect.minY - point.y, 0, point.y - rect.maxY))
	}
	
	private func touchBegan(_ id: ObjectIdentifier, at point: CGPoint) {
		guard !keys.isEmpty else { return }
		// A second finger commits the pending tap, so fast two-thumb typing keeps its order.
		for (otherID, other) in activeTouches where other.mode == .tap {
			if case .character = keys[other.key].action {
				activeTouches[otherID] = nil
				finish(other)
				perform(keys[other.key].action)
			}
		}
		// The letter the tap model picks, so the popup shows what a release here types.
		guard let index = resolveTap(at: point) else { return }
		var active = ActiveTouch(key: index, path: [point])
		keyViews[index].isPressed = true
		updatePopup(for: index)
		let action = keys[index].action
		switch action {
		case .backspace, .tool(.left), .tool(.right), .tool(.up), .tool(.down), .tool(.deleteForward),
				 .tool(.wordStart), .tool(.wordEnd):
			// Repeats while held. Word moves go slower: each reads the text the last one moved over.
			let step = { [weak self] in
				if action == .backspace { self?.deleteBackward() } else { self?.perform(action) }
			}
			let interval = action == .tool(.wordStart) || action == .tool(.wordEnd) ? 160 : 80
			// With slide-right-to-delete-forward on, ⌫ waits for release (or the repeat), so a
			// slide right deletes nothing backward first.
			let deferred = action == .backspace && backspaceSwipeDeletesForward
			if !deferred { step() }
			active.task = Task { [weak self] in
				try? await Task.sleep(for: .milliseconds(450))
				if !Task.isCancelled { self?.activeTouches[id]?.repeated = true }
				while !Task.isCancelled {
					step()
					try? await Task.sleep(for: .milliseconds(interval))
				}
			}
		case .space:
			active.task = Task { [weak self] in
				try? await Task.sleep(for: .milliseconds(400))
				guard !Task.isCancelled else { return }
				self?.startCursor(id)
			}
		case .layer(var target):
			// The tools button also leads back from the tools page, to where it was opened.
			if target == .tools && layer == .tools { target = layerBeforeTools }
			// Switch on press, so the finger can slide onto a key, type it and come back.
			keyViews[index].isPressed = false
			updatePopup(for: nil)
			active.mode = .layerSlide(returnTo: layer)
			switchLayer(target)
			active.key = keyIndex(at: point) ?? 0
			if target == .symbols {
				// Holding #+= goes one page further, to the tools.
				active.task = Task { [weak self] in
					try? await Task.sleep(for: .milliseconds(450))
					guard !Task.isCancelled, let self, let held = activeTouches[id],
								let start = held.path.first, let now = held.path.last,
								hypot(now.x - start.x, now.y - start.y) < 30 else { return }
					switchLayer(.tools)
					UIImpactFeedbackGenerator(style: .light).impactOccurred()
				}
			}
		case .tool(.escape) where terminalMode:
			// Holding Esc leaves terminal mode.
			active.task = Task { [weak self] in
				try? await Task.sleep(for: .milliseconds(450))
				guard !Task.isCancelled, let self, activeTouches[id] != nil else { return }
				activeTouches[id]?.mode = .consumed
				keyViews[index].isPressed = false
				UIImpactFeedbackGenerator(style: .light).impactOccurred()
				run(.terminal)
			}
		default:
			// Keys with a hold menu open it after the alt menu delay.
			if let menu = holdMenu(index) {
				let delay = altMenuDelay
				active.task = Task {
					try? await Task.sleep(for: .milliseconds(delay))
					guard !Task.isCancelled else { return }
					menu(id)
				}
			}
		}
		activeTouches[id] = active
	}
	
	private func touchMoved(_ id: ObjectIdentifier, to point: CGPoint) {
		guard var active = activeTouches[id] else { return }
		active.path.append(point)
		let start = active.path[0]
		switch active.mode {
		case .tap:
			let moved = hypot(point.x - start.x, point.y - start.y)
			switch keys[active.key].action {
			case .character(let character)
				where layer == .letters && moved > Self.glideThreshold
				&& character.first.map { $0.isASCII && $0.isLetter } == true:
				active.mode = .glide
				active.task?.cancel()
				keyViews[active.key].isPressed = false
				updatePopup(for: nil)
				glideTrail.begin(active.path.map(viewPoint))
			case .character:
				// The popup and highlight follow the finger, showing the key a release types.
				if let index = resolveTap(at: point), index != active.key, case .character = keys[index].action {
					keyViews[active.key].isPressed = false
					keyViews[index].isPressed = true
					updatePopup(for: index)
					active.key = index
				}
			case .space where moved > 30:
				activeTouches[id] = active
				startCursor(id)
				return
			case .backspace where backspaceSwipeDeletesForward && !active.repeated && point.x - start.x > 60:
				// Slid right: delete forward instead, repeating while held.
				active.task?.cancel()
				active.mode = .consumed
				let step = { [weak self] in self?.perform(.tool(.deleteForward)) }
				step()
				UIImpactFeedbackGenerator(style: .light).impactOccurred()
				active.task = Task {
					try? await Task.sleep(for: .milliseconds(450))
					while !Task.isCancelled {
						step()
						try? await Task.sleep(for: .milliseconds(80))
					}
				}
			default:
				break
			}
		case .cursor:
			moveCursor(&active, to: point)
		case .layerSlide(let previous):
			// Developer mode: a swipe right along the bar from the tools button brings up the
			// code keys in the bar instead of the tools page.
			if devRow, layer == .tools, previous != .tools, point.y >= barTop, point.y < barTop + keysTop, point.x - start.x > 80,
				 start.x < KeyboardLayout.toolsButtonFrame(top: keysTop, sidePanels: sidePanels).maxX {
				if keyViews.indices.contains(active.key) { keyViews[active.key].isPressed = false }
				updatePopup(for: nil)
				switchLayer(previous)
				lastPick = nil
				showSuggestions([])
				UIImpactFeedbackGenerator(style: .light).impactOccurred()
				active.mode = .consumed
				break
			}
			// Highlight the key the finger is over.
			if let index = keyIndex(at: point), index != active.key {
				if keyViews.indices.contains(active.key) { keyViews[active.key].isPressed = false }
				switch keys[index].action {
				case .character, .tool: keyViews[index].isPressed = true
				default: break
				}
				updatePopup(for: index)
				active.key = index
				// Resting on a key with a hold menu opens it, like the stock keyboard's popups, on
				// any page. Only after a real slide, so a small wobble keeps holding #+= for the
				// tools page.
				if hypot(point.x - start.x, point.y - start.y) > 45 {
					active.task?.cancel()
					active.task = nil
					if let menu = holdMenu(index) {
						let delay = altMenuDelay
						active.task = Task {
							try? await Task.sleep(for: .milliseconds(delay))
							guard !Task.isCancelled else { return }
							menu(id)
						}
					}
				}
			}
		case .alternates:
			if hypot(point.x - alternatesOrigin.x, point.y - alternatesOrigin.y) > 30 {
				alternatesView.select(nearest: point)
			}
		case .glide:
			glideTrail.add(viewPoint(point))
		case .consumed:
			break
		}
		activeTouches[id] = active
	}
	
	private func touchEnded(_ id: ObjectIdentifier, at point: CGPoint) {
		guard let active = activeTouches.removeValue(forKey: id) else { debugLog("end: unknown touch"); return }
		debugLog("end mode=\(active.mode) key=\(active.key) moved=\(Int(hypot(point.x - active.path[0].x, point.y - active.path[0].y)))")
		logTopStripCovers()
		finish(active)
		// Released above the keyboard (slid up off it): cancel, like the stock keyboard. Taps,
		// held popups and page slides type nothing; glides still count.
		if point.y < 0, active.mode != .glide {
			debugLog("end above keyboard: cancelled")
			return
		}
		// ":R" keys from the tools layout go back to the letters once they've done their job.
		let returnsToLetters = keys.indices.contains(active.key) && keys[active.key].returnsToLetters
		// A key that opened another page (emoji:R) has done its job by going there.
		let pageBefore = layer
		defer {
			if returnsToLetters, layer != .letters, layer == pageBefore, active.mode == .tap || active.mode == .alternates {
				switchLayer(.letters)
			}
		}
		switch active.mode {
		case .tap:
			let action = keys[active.key].action
			switch action {
			case .character:
				// Characters use the key at release, like the stock keyboard, resolved by the tap model.
				if let index = resolveTap(at: point), case .character = keys[index].action {
					recordAim(index, tap: point)
					perform(keys[index].action)
				} else {
					perform(action)
				}
			case .backspace:
				// Deferred ⌫ (slide-right setting): a tap deletes on release.
				if backspaceSwipeDeletesForward && !active.repeated { deleteBackward() }
				// Some apps apply deletes a moment later: check shift and the bar once they have.
				DispatchQueue.main.async { [weak self] in
					guard let self, activeTouches.isEmpty else { return }
					updateAutoShift()
					if lastPick == nil { showSuggestionsAfterDelete() }
				}
			case .tool(.left), .tool(.right), .tool(.up), .tool(.down), .tool(.wordStart), .tool(.wordEnd):
				// Done moving the caret (on press and while held): the bar follows it, once the
				// app has caught up with the move.
				if !terminalMode {
					DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.showBarAfterCursorMove() }
				}
			case .globe, .layer, .tool(.deleteForward):
				break
			default:
				perform(action)
			}
		case .layerSlide(let previous):
			// Released on a character or a tool after a real slide: use it and return. A tap (the
			// finger stayed within a third of a key) or a release elsewhere stays on the new layer.
			// (The path always has 2+ points by now: release adds one, so it can't tell a tap.)
			let slid = active.path.contains { hypot($0.x - active.path[0].x, $0.y - active.path[0].y) > 45 }
			if slid, let index = keyIndex(at: point) {
				switch keys[index].action {
				case .character, .tool:
					perform(keys[index].action)
					if layer != previous { switchLayer(previous) }
				default:
					break
				}
			}
		case .alternates where keys.indices.contains(active.key) && keys[active.key].action == .tool(.sidePanels):
			// The panel menu: toggle the picked one.
			switch alternatesView.selected.map(Self.panelMenuChoice) {
			case "Side": perform(.tool(.sidePanels))
			case "Top":
				topToolRow.toggle()
				if hasFullAccess { SharedSettings.topToolRow = topToolRow; SharedSettings.postKeyboardChange() }
				updateHeight()
				rebuildKeys()
				view.setNeedsLayout()
			default: break
			}
			if let previous = active.alternatesReturn, layer != previous { switchLayer(previous) }
			alternatesView.isHidden = true
		case .alternates:
			if let character = alternatesView.selected {
				// A held opener, picked as itself, types with auto-close flipped.
				let own = keys.indices.contains(active.key) && keys[active.key].action == .character(character)
				flipPairing = own && character.count == 1 && KeyboardLayout.pairOpeners.contains(Character(character))
				perform(.character(character))
				flipPairing = false
				if let previous = active.alternatesReturn, layer != previous { switchLayer(previous) }
			}
			alternatesView.isHidden = true
		case .glide:
			// Match off the main thread so taps right after a glide are not held up.
			guard let decoder else { debugLog("glide dropped: no decoder"); break }
			// The decoder knows the letter keys at their default height: shift the path to match
			// (key size and the top tool row move them).
			let offset = rowsTop - KeyboardLayout.keysTop
			let path = active.path.map { CGPoint(x: $0.x, y: $0.y - offset) }
			let personal = learnedWordsLowercased, missed = missedWords, limit = max(4, slots + 1)
			rejectedGlide = nil
			debugLog("glide end")
			Task { [weak self] in
				let words = await Task.detached(priority: .userInitiated) {
					decoder.decode(path, personal: personal, missed: missed, limit: limit)
				}.value
				self?.debugLog("glide decoded \(words.first ?? "-")")
				self?.commitGlide(words, path: path)
			}
		case .consumed:
			// A hold menu opened from a page slide (the style picker) goes back to that page.
			if let previous = active.alternatesReturn, layer != previous { switchLayer(previous) }
		case .cursor:
			break
		}
	}
	
	private func finish(_ active: ActiveTouch) {
		active.task?.cancel()
		if keyViews.indices.contains(active.key) {
			keyViews[active.key].isPressed = false
		}
		if active.mode == .alternates { alternatesView.isHidden = true }
		if active.mode == .glide { glideTrail.end() }
		if active.mode == .cursor {
			restoreLabelsIfIdle()
			showBarAfterCursorMove()
		}
		if !activeTouches.values.contains(where: { $0.mode == .tap }) { updatePopup(for: nil) }
	}
	
	/// Converts a design-space point to view points.
	private func viewPoint(_ point: CGPoint) -> CGPoint {
		let scale = designScale
		return CGPoint(x: (point.x - designMinX) * scale.x, y: point.y * scale.y)
	}
	
	/// The side panels key's hold menu: Side (the side panels) and Top (the top tool row), each
	/// with a check while on. Released on one, it toggles that one.
	private func showPanelMenu(_ id: ObjectIdentifier) {
		guard var active = activeTouches[id] else { return }
		switch active.mode {
		case .tap: break
		case .layerSlide(let previous): active.alternatesReturn = previous
		default: return
		}
		let key = keys[active.key]
		let options = [("Side", sidePanelsInPortrait), ("Top", topToolRow)].map { $0.1 ? "\($0.0) ✓" : $0.0 }
		let cell = CGSize(width: 220, height: 138), margin = AlternatesView.padding
		let width = cell.width * 2
		let origin = CGPoint(x: min(max(designMinX + margin, key.frame.midX - width / 2), designMaxX - margin - width),
												 y: max(margin, key.frame.minY - cell.height - 12))
		let frames = (0..<2).map { CGRect(x: origin.x + CGFloat($0) * cell.width, y: origin.y, width: cell.width, height: cell.height) }
		keyViews[active.key].isPressed = false
		updatePopup(for: nil)
		active.mode = .alternates
		activeTouches[id] = active
		alternatesView.show(options, frames: frames, toView: viewRect,
												accent: UIColor(rgba: theme.accent ?? KeyboardTheme.defaultAccent))
		alternatesOrigin = active.path.last ?? .zero
		alternatesView.select(nearest: alternatesOrigin)
		UIImpactFeedbackGenerator(style: .light).impactOccurred()
	}
	
	/// "Side ✓" → "Side".
	private static func panelMenuChoice(_ option: String) -> String {
		String(option.prefix { $0 != " " })
	}
	
	/// Opens the hold popup above the held key, in two rows.
	/// The menu a key opens when held, or rested on during a page slide: a character's
	/// alternates, the side panels key's Side/Top, the text style key's styles. Nil for keys
	/// without one.
	private func holdMenu(_ index: Int) -> ((ObjectIdentifier) -> Void)? {
		switch keys[index].action {
		case .tool(.sidePanels): { [weak self] in self?.showPanelMenu($0) }
		case .tool(.textStyle): { [weak self] in self?.openStylePicker($0) }
		case .character where !keys[index].alternates.isEmpty: { [weak self] in self?.showAlternates($0) }
		default: nil
		}
	}
	
	/// The text style key's hold menu: the styles fill the bar. From a page slide, letting go
	/// goes back to the page the slide started on.
	private func openStylePicker(_ id: ObjectIdentifier) {
		guard var active = activeTouches[id] else { return }
		if case .layerSlide(let previous) = active.mode { active.alternatesReturn = previous }
		active.mode = .consumed
		activeTouches[id] = active
		keyViews[active.key].isPressed = false
		updatePopup(for: nil)
		UIImpactFeedbackGenerator(style: .light).impactOccurred()
		showStylePicker()
	}
	
	private func showAlternates(_ id: ObjectIdentifier) {
		guard var active = activeTouches[id] else { return }
		switch active.mode {
		case .tap: break
		case .layerSlide(let previous): active.alternatesReturn = previous
		default: return
		}
		let key = keys[active.key]
		// One row like the stock keyboard (cells narrow to fit up to 12 accents); longer
		// options (".com") or more than 12 use two rows.
		let long = key.alternates.contains { $0.count > 1 }
		let rows = key.alternates.count > 12 || long ? 2 : 1
		let columns = (key.alternates.count + rows - 1) / rows
		// Cells about a key wide and tall, like the stock keyboard's long-press pad.
		let cell = CGSize(width: long ? 200 : min(126, 1258 / CGFloat(columns)), height: 138)
		let width = cell.width * CGFloat(columns)
		// Keys on the right half run leftward, so the plain letter stays over the key
		// (n: ŋ ṉ ň ņ ń ñ n), as on the stock keyboard.
		let mirrored = rows == 1 && key.frame.midX > KeyboardLayout.designSize.width / 2
		func column(_ index: Int) -> Int { mirrored ? columns - 1 - index % columns : index % columns }
		// The default option sits right above the finger: a held letter's digit or plain letter, "?" on ".".
		var defaultIndex = key.defaultAlternate
		let margin = AlternatesView.padding
		if rows == 2 && !long {
			// Two rows of characters (the "." key's punctuation, also in the side panels and tools
			// page): the popup runs away from the nearer edge, its corner right above the key. Left
			// of center that's the bottom row's first (";"), right of it the last ("?"). In the top
			// row there's no room for two rows above, so the top row's corner is picked ("&" or "@").
			let onRight = key.frame.midX > KeyboardLayout.designSize.width / 2
			let fitsAbove = key.frame.minY - cell.height * 2 - 12 >= margin
			defaultIndex = min((fitsAbove ? columns : 0) + (onRight ? columns - 1 : 0), key.alternates.count - 1)
		}
		let anchorX = defaultIndex.map { key.frame.midX - (CGFloat(column($0)) + 0.5) * cell.width }
		?? key.frame.midX - width / 2
		// iOS clips a keyboard at its top edge (tested 2026-11-14), so popups stay inside it.
		// The pad's margin (AlternatesView.padding) must fit inside the keyboard too, side panels included.
		let origin = CGPoint(x: min(max(designMinX + margin, anchorX), designMaxX - margin - width),
												 y: max(margin, key.frame.minY - cell.height * CGFloat(rows) - 12))
		let options = key.alternates.map { shift == .off || $0.count > 1 ? $0 : $0.uppercased() }
		var frames: [CGRect] = []
		for index in key.alternates.indices {
			frames.append(CGRect(x: origin.x + CGFloat(column(index)) * cell.width,
													 y: origin.y + CGFloat(index / columns) * cell.height,
													 width: cell.width, height: cell.height))
		}
		keyViews[active.key].isPressed = false
		updatePopup(for: nil)
		active.mode = .alternates
		activeTouches[id] = active
		alternatesView.show(options, frames: frames, toView: viewRect,
												accent: UIColor(rgba: theme.accent ?? KeyboardTheme.defaultAccent))
		alternatesOrigin = active.path.last ?? .zero
		if let defaultIndex {
			// Gboard style: the default is picked unless the finger moves.
			alternatesView.select(index: defaultIndex)
		} else {
			alternatesView.select(nearest: alternatesOrigin)
		}
		UIImpactFeedbackGenerator(style: .light).impactOccurred()
	}
	
	// MARK: - Actions
	
	private func perform(_ action: KeyAction) {
		debugLog("key \(action)")
		if emojiSearch != nil, typeIntoEmojiSearch(action) { return }
		switch action {
		case .character(let character):
			history.begin(character.first.map { $0.isLetter || $0.isNumber } == true ? .letters : .other)
		case .space: history.begin(.letters)  // a word and its space undo together
		case .returnKey: history.begin(.other)
		default: break
		}
		// A glide or pick already learned its pair; a space after it must not count it twice.
		let justPicked = lastPick != nil
		// A pick ending in "(" or "." (code) continues the token: no automatic space after it.
		let pickEndsWord = lastPick?.word.last.map { $0.isLetter || $0.isNumber } ?? false
		let correction = pendingCorrection
		pendingCorrection = nil
		switch action {
		case .space:
			learnAim(autocorrected: correction.map { currentWord == $0.typed } ?? false)
		case .returnKey:
			learnAim(autocorrected: false)
		case .character(let character) where character.first.map { !$0.isLetter && $0 != "'" } ?? false:
			learnAim(autocorrected: false)
		default:
			break
		}
		if let picked = lastPick?.word {
			// Typing on after a glide or pick keeps that word: count it as used.
			switch action {
			case .character, .space, .returnKey: learnWord(picked)
			default: break
			}
		}
		// Shift and page switches don't change text, so a pending pick (and its space) survives them.
		switch action {
		case .backspace, .shift, .layer: break
		default: lastPick = nil; showSuggestions([])
		}
		switch action {
		case .character("\t") where indentSelection():
			return
		case .character(let character) where controlArmed:
			// Ctrl + a letter (or @ [ \ ] ^ _) is its control character: c → 0x03, [ → ESC.
			controlArmed = false
			refreshLabels()
			if let scalar = character.uppercased().unicodeScalars.first, character.unicodeScalars.count == 1,
				 (0x40...0x5F).contains(scalar.value), let control = Unicode.Scalar(scalar.value & 0x1F) {
				textDocumentProxy.insertText(String(Character(control)))
			} else {
				perform(.character(character))
			}
		case .character(let character):
			if ".,?!;:".contains(character), !justPicked { applyTextReplacement() }
			// After a glide or picked suggestion, a new word gets its space; punctuation attaches.
			if justPicked, pickEndsWord, character.first.map({ $0.isLetter || $0.isNumber }) == true,
				 beforeInput?.last?.isWhitespace != true {
				history.insert(" ")
			}
			if !(autoPair != flipPairing && insertPaired(character)) {
				history.insert(shift == .off ? character : character.uppercased())
			}
			if shift == .on { shift = .off; refreshLabels() }
			if layer != .letters && character == "'" { switchLayer(.letters) }
			showTypingSuggestions()
		case .space:
			let now = Date()
			defer { lastSpaceTap = now; history.endGroup() }
			let before = beforeInput ?? ""
			if doubleSpacePeriod, !terminalMode, now.timeIntervalSince(lastSpaceTap) < 0.4, before.hasSuffix(" "),
				 let previous = before.dropLast().last, previous.isLetter || previous.isNumber || ")]}\"\u{201D}".contains(previous) {
				// Double space ends the sentence, like the stock keyboard, also after a closing
				// bracket or quote: "(see above)  " → "(see above). ".
				history.deleteBackward()
				history.insert(". ")
				lastSpaceTap = .distantPast
				updateAutoShift()
				showPredictions()
				return
			}
			// A word picked or confirmed from the bar stays as it is: no replacement.
			if !justPicked { applyTextReplacement(symbols: true) }
			if let correction, currentWord == correction.typed {
				for _ in correction.typed { history.deleteBackward() }
				history.insert(correction.fix)
				// Backspacing back to the fix offers the word as typed again.
				rememberBar(correction.fix, options: ["\"\(correction.typed)\"", correction.fix])
			}
			let finished = currentWord
			if !finished.isEmpty && !justPicked {
				learnPair(ending: finished)
				if let rejected = rejectedGlide {
					learnCorrection(from: rejected, to: finished)
				} else {
					learnWord(finished)
				}
			}
			rejectedGlide = nil
			history.insert(" ")
			// Space leaves the 123 pages. The tools page keeps it (space:R in the layout leaves),
			// and so does the color page, whose bottom row is for placing colors.
			if layer != .letters, layer != .color, layer != .tools { switchLayer(.letters) }
			showPredictions()
		case .returnKey:
			if !justPicked { applyTextReplacement(symbols: true) }
			history.insert("\n")
			wordBars = []
			showPredictions()
		case .shift:
			let now = Date()
			switch shift {
			// A quick second tap after an auto-shift (field or sentence start) turned it off locks it.
			case .off: shift = now.timeIntervalSince(lastShiftTap) < 0.3 ? .locked : .on
			case .on: shift = now.timeIntervalSince(lastShiftTap) < 0.3 ? .locked : .off
			case .locked: shift = .off
			}
			lastShiftTap = now
			refreshLabels()
			redrawBar?()
			return
		case .layer(let target):
			switchLayer(target)
			return
		case .tool(let tool):
			run(tool)
		case .nextKeyboard:
			switchLayer(.emoji)
			return
		case .backspace, .globe:
			return
		}
		updateAutoShift()
	}
	
	/// Switches the text style from the tool. Selected text is restyled too (plain letters
	/// first, so styles convert into each other), as one undo step. Keyboards can't reselect,
	/// so the caret ends after it; apps may give only the selection's first line.
	private func pickTextStyle(_ style: TextStyle) {
		textStyle = style
		showNotice(style.name)
		guard let selected = textDocumentProxy.selectedText, !selected.isEmpty else { return }
		history.begin(.other)
		history.insert(TextStyle.plain(selected))  // history.style applies the new style
		history.endGroup()
		debugLog("restyled \(selected.count) characters as \(style.name)")
	}
	
	/// Letters, digits, apostrophes and underscores make up a word for the word-move tools.
	private static func isWordCharacter(_ character: Character) -> Bool {
		character.isLetter || character.isNumber || character == "'" || character == "_"
	}
	
	/// An arrow as the sequence a hardware arrow sends (ESC [ A…D). ESC goes first on its own and
	/// the rest on the next run-loop turn: Blink took the ESC of a single insert and dropped "[A",
	/// and inserts in the same instant behaved the same. The gap stays as short as it can: zsh in
	/// vi mode often waits only 10 ms (KEYTIMEOUT=1) before it reads a lone ESC as "command mode".
	private func sendArrow(_ letter: Character) {
		textDocumentProxy.insertText("\u{1B}")
		DispatchQueue.main.async { [weak self] in
			self?.textDocumentProxy.insertText("[" + String(letter))
		}
	}
	
	private func run(_ tool: Tool) {
		let proxy = textDocumentProxy
		if [.left, .right, .up, .down, .escape].contains(tool) {
			debugLog("tool \(tool) terminalMode=\(terminalMode) app=\(proxy.documentIdentifier) before=\((proxy.documentContextBeforeInput ?? "").suffix(12).debugDescription)")
		}
		if [.cut, .paste, .format].contains(tool) { history.begin(.other) }
		switch tool {
		// Terminal mode: arrows as the ANSI sequences a hardware keyboard's arrows send.
		case .left where terminalMode: sendArrow("D")
		case .right where terminalMode: sendArrow("C")
		case .up where terminalMode: sendArrow("A")
		case .down where terminalMode: sendArrow("B")
		case .left: stepCharacter(forward: false)
		case .right: stepCharacter(forward: true)
		case .up: stepLine(down: false)
		case .down: stepLine(down: true)
		case .escape: proxy.insertText("\u{1B}")
		case .control:
			controlArmed.toggle()
			refreshLabels()
			// Armed from the tools page, go to the letters for the key it modifies.
			if controlArmed && layer == .tools { switchLayer(.letters) }
		case .terminal:
			terminalMode.toggle()
			if hasFullAccess { SharedSettings.terminalMode = terminalMode; SharedSettings.postKeyboardChange() }
			rebuildKeys()
			showNotice(terminalMode ? "Terminal mode on: arrows send escape codes" : "Terminal mode off")
		case .lineStart:
			let before = proxy.documentContextBeforeInput ?? ""
			proxy.adjustTextPosition(byCharacterOffset: -before.split(separator: "\n", omittingEmptySubsequences: false).last!.utf16.count)
		case .lineEnd:
			let after = proxy.documentContextAfterInput ?? ""
			proxy.adjustTextPosition(byCharacterOffset: after.prefix { $0 != "\n" }.utf16.count)
		case .wordStart:
			// Like Option-← on a Mac: back over spaces and punctuation, then the word.
			let before = String((proxy.documentContextBeforeInput ?? "").reversed())
			let gap = before.prefix { !Self.isWordCharacter($0) }
			let word = before.dropFirst(gap.count).prefix(while: Self.isWordCharacter)
			// Apps often give only the current line: at its start, step back over the line break.
			proxy.adjustTextPosition(byCharacterOffset: -max(gap.utf16.count + word.utf16.count, 1))
		case .wordEnd:
			// Like Option-→: over spaces and punctuation, then to the word's end.
			let after = proxy.documentContextAfterInput ?? ""
			let gap = after.prefix { !Self.isWordCharacter($0) }
			let word = after.dropFirst(gap.count).prefix(while: Self.isWordCharacter)
			// At a line's end (apps often give only the current line), step over the line break.
			proxy.adjustTextPosition(byCharacterOffset: max(gap.utf16.count + word.utf16.count, 1))
		case .deleteForward:
			history.begin(.other)
			history.deleteForward()
		case .copy, .cut:
			guard hasFullAccess else { return showNotice("Turn on Allow Full Access to copy") }
			guard let selection = proxy.selectedText, !selection.isEmpty else { return showNotice("Select text first") }
			UIPasteboard.general.string = selection
			if tool == .cut { history.deleteBackward() }
		case .paste:
			guard hasFullAccess else { return showNotice("Turn on Allow Full Access to paste") }
			guard let text = UIPasteboard.general.string else { return showNotice("Clipboard has no text") }
			history.insert(text)
		case .format:
			formatSelectionOrClipboard()
		case .undo, .redo:
			guard tool == .undo ? history.undo() : history.redo() else {
				return showNotice(tool == .undo ? "Nothing to undo" : "Nothing to redo")
			}
			lastPick = nil
			pendingCorrection = nil
			showSuggestionsForWordAtCaret()
		case .openApp:
			if !openContainerApp() { showNotice("Couldn't open the app") }
		case .dismiss:
			dismissKeyboard()
		case .devKeys:
			devRow.toggle()
			autoPair = SharedSettings.autoPair(afterDevMode: devRow, current: autoPair)
			if hasFullAccess {
				SharedSettings.devRow = devRow
				SharedSettings.autoPair = autoPair
				SharedSettings.postKeyboardChange()
			}
			loadVocabulary()
			refreshLabels()
			// Code mode shows its keys; leaving it brings back the words for where the caret is.
			if devRow || !currentWord.isEmpty {
				lastPick = nil
				currentWord.isEmpty ? showSuggestions([]) : showTypingSuggestions()
			} else {
				showPredictions()
			}
		case .colorPicker:
			switchLayer(.color)
		case .textStyle:
			// Tap: Regular to Writer, any other style back to Regular. Hold for every style.
			pickTextStyle(textStyle == .regular ? .writer : .regular)
		case .sidePanels:
			sidePanelsInPortrait.toggle()
			if hasFullAccess { SharedSettings.sidePanelsInPortrait = sidePanelsInPortrait; SharedSettings.postKeyboardChange() }
			sidePanels = wantsSidePanels
			rebuildKeys()
		case .autoPair:
			autoPair.toggle()
			if hasFullAccess { SharedSettings.autoPair = autoPair; SharedSettings.postKeyboardChange() }
			refreshLabels()
			showNotice(autoPair ? "Auto-close brackets and quotes on" : "Auto-close brackets and quotes off")
		}
	}
	
	/// Opens the container app. Keyboards have no public API for this; like Gboard, it asks the
	/// host application found in the responder chain. A future iOS may stop allowing it.
	private func openContainerApp() -> Bool {
		guard let url = URL(string: "transkeyboard://") else { return false }
		var responder: UIResponder? = self
		while let current = responder {
			if let application = current as? UIApplication {
				application.open(url, options: [:], completionHandler: nil)
				return true
			}
			responder = current.next
		}
		return false
	}
	
	/// Runs the format script on the selected text, or on the clipboard and pastes the result.
	private func formatSelectionOrClipboard() {
		let selection = textDocumentProxy.selectedText.flatMap { $0.isEmpty ? nil : $0 }
		guard selection != nil || hasFullAccess else { return showNotice("Select text, or allow Full Access for clipboard") }
		guard let input = selection ?? UIPasteboard.general.string else { return showNotice("Clipboard has no text") }
		let file = FormatScript.readFile()
		debugLog("format script: \(file == nil ? "saved copy" : "file")")
		let script = file ?? SharedSettings.formatScript
		?? Bundle(for: Self.self).url(forResource: "format", withExtension: "js")
			.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "return $text"
		switch ScriptRunner.run(script, on: input) {
		case .success(let output):
			history.insert(output)
		case .failure(.script(let message)):
			showNotice("Script error: \(message)")
		case .failure(.notText):
			showNotice("Script must return text")
		}
	}
	
	private func deleteBackward() {
		if let query = emojiSearch {
			if let glide = emojiSearchGlide, query.hasSuffix(glide) {
				emojiSearch = String(query.dropLast(glide.count))
			} else if !query.isEmpty {
				emojiSearch?.removeLast()
			}
			emojiSearchGlide = nil
			showSuggestions([])
			return
		}
		history.begin(.backspace)
		if !pendingAim.isEmpty { pendingAim.removeLast() }
		pendingGlide = nil
		if let pick = lastPick, beforeInput?.hasSuffix(pick.word) == true {
			// Backspace right after a glide or pick removes the whole word, like the stock keyboard.
			for _ in pick.word { history.deleteBackward() }
			if !pick.options.isEmpty { rejectedGlide = pick.word }  // a glide result was wrong
			lastPick = nil
			showSuggestionsAfterDelete()
		} else {
			if autoPair, let before = beforeInput?.last,
				 let after = textDocumentProxy.documentContextAfterInput?.first,
				 Self.pairs[String(before)] == String(after) {
				// Backspace inside an empty pair removes both halves.
				history.move(by: 1)
				history.deleteBackward()
			}
			history.deleteBackward()
			showSuggestionsAfterDelete()
		}
		updateAutoShift()
	}
	
	/// The word being typed gets its suggestions; with none left (the word or the whole field
	/// deleted), the bar offers the next word, or first words at a sentence start.
	private func showSuggestionsAfterDelete() {
		if currentWord.isEmpty { showPredictions() } else if !showRememberedBar() { showTypingSuggestions() }
	}
	
	private func rememberBar(_ word: String, options: [String]) {
		guard options.count > 1 else { return }
		wordBars.removeAll { $0.word == word }
		wordBars.append((word, options))
		if wordBars.count > 20 { wordBars.removeFirst() }
	}
	
	/// Shows the bar a glided, picked or autocorrected word had, when that word ends at the
	/// caret. Tapping another option swaps the word. False when the word has none.
	private func showRememberedBar() -> Bool {
		let word = currentWord
		guard !word.isEmpty, let bar = wordBars.last(where: { $0.word == word }) else { return false }
		pendingCorrection = nil
		showSuggestions(bar.options, selected: word, emoji: emoji(for: word))
		return true
	}
	
	private static let pairs = ["(": ")", "[": "]", "{": "}", "\"": "\"", "`": "`", "'": "'"]
	
	/// Auto-pairing: an opener types its partner with the cursor between; a closer that is
	/// already next is stepped over. Returns false when the character needs a normal insert.
	private func insertPaired(_ character: String) -> Bool {
		let proxy = textDocumentProxy
		if let close = Self.pairs[character], let selection = proxy.selectedText, !selection.isEmpty {
			// Selected text gets wrapped: select foo, tap ( → (foo).
			history.insert(character + selection + close)
			return true
		}
		if character == "=>" {
			// An arrow follows its parameters: step out of "(|)" first, so ( => { gives "()=>{}".
			if proxy.documentContextAfterInput?.first == ")" { history.move(by: 1) }
			return false
		}
		if Self.pairs.values.contains(character), proxy.documentContextAfterInput?.first.map(String.init) == character {
			history.move(by: 1)
			return true
		}
		guard let close = Self.pairs[character] else { return false }
		// An apostrophe inside a word ("don't") is not a quote.
		if character == "'", let previous = proxy.documentContextBeforeInput?.last, previous.isLetter || previous.isNumber {
			return false
		}
		history.insert(character + close)
		history.move(by: -1)
		return true
	}
	
	/// A new kind of field: URL and email keys, and the number page for number fields.
	private func updateFieldKind() {
		let type = textDocumentProxy.keyboardType ?? .default
		guard type != fieldKeyboardType else { return }
		fieldKeyboardType = type
		switch type {
		case .URL, .webSearch: fieldKind = .url
		case .emailAddress: fieldKind = .email
		case .twitter: fieldKind = .social
		default: fieldKind = .text
		}
		switch type {
		case .numberPad, .decimalPad, .phonePad, .asciiCapableNumberPad, .numbersAndPunctuation:
			layer = .numpad
		default:
			layer = .letters
		}
		debugLog("field type \(type.rawValue) kind=\(fieldKind)")
		rebuildKeys()
	}
	
	private func switchLayer(_ target: KeyboardLayer) {
		let previous = layer
		if target == .tools && previous != .tools { layerBeforeTools = previous }
		layer = target
		if target == .emoji { loadEmojiPageIfNeeded() }
		rebuildKeys()
		if target == .emoji || previous == .emoji || target == .color || previous == .color {
			// The emoji page's bar is its search field and the color page's its color formats;
			// leaving them brings suggestions back.
			showSuggestions([])
			if target != .emoji && target != .color { showStartPredictionsIfAtWordStart() }
			return
		}
		// Keyboards cannot open Settings, so the tools page says where the switch is.
		if target == .tools && !hasFullAccess {
			showNotice("Allow Full Access: ⚙︎ › Open Settings › Keyboards")
		} else if target != .tools && suggestionBar.arrangedSubviews.first is UILabel {
			showSuggestions([])
		} else if [.letters, .numbers, .symbols].contains(target), [.letters, .numbers, .symbols].contains(previous),
							(target == .letters) != (previous == .letters), lastPick == nil, !currentToken.isEmpty {
			// Only the 123 pages offer emoticon emoji: switching pages brings that page's suggestions.
			showTypingSuggestions()
		}
	}
	
	private func updateAutoShift() {
		guard shift != .locked, layer == .letters else { return }
		let before = beforeInput ?? ""
		let capitalize: Bool
		switch textDocumentProxy.autocapitalizationType ?? .sentences {
		case .none:
			capitalize = false
		case .allCharacters:
			capitalize = true
		case .words:
			capitalize = before.last.map(\.isWhitespace) ?? true
		default:
			let trimmed = before.trimmingCharacters(in: .whitespaces)
			capitalize = trimmed.isEmpty || trimmed.hasSuffix("\n")
			|| (before.last?.isWhitespace == true && ".!?".contains(trimmed.last!))
		}
		let newShift: ShiftState = capitalize ? .on : .off
		if newShift != shift {
			shift = newShift
			refreshLabels()
		}
	}
	
	// MARK: - Vocabulary
	
	/// Loads custom words and the user's text replacements, then (re)builds the glide decoder
	/// when the extra vocabulary changed.
	private func loadVocabulary() {
		let words = SharedSettings.customWords
		customWords = Set(words.map { $0.lowercased() })
		updateSpellings(words + learnedSpellings)
		// Glide must not wait on the lexicon: iOS sometimes never answers (seen in chat apps).
		if decoder == nil {
			let frequent = learnedWords.filter { $0.value >= 3 }.map(\.key).sorted()
			buildDecoder(extraWords: words + frequent + (devRow ? CodeWords.all : []))
		}
		requestSupplementaryLexicon { [weak self] lexicon in
			self?.debugLog("lexicon \(lexicon.entries.count)")
			guard let self else { return }
			textReplacements = lexicon.entries
				.filter { $0.userInput != $0.documentText }
				.map { ($0.userInput, $0.documentText) }
			// Entries whose input equals their text are contact names (Full Access only):
			// treat them like custom words.
			let names = lexicon.entries.filter { $0.userInput == $0.documentText }.map(\.documentText)
			customWords.formUnion(names.map { $0.lowercased() })
			// A name that is also a word ("Will", "May") keeps the word lowercase.
			let language = checkerLanguage
			let nameSpellings = names.filter { name in
				let lower = name.lowercased()
				return self.textChecker.rangeOfMisspelledWord(in: lower, range: NSRange(location: 0, length: lower.utf16.count),
																								 startingAt: 0, wrap: false, language: language).location != NSNotFound
			}
			updateSpellings(words + learnedSpellings + nameSpellings)
			let phrases = textReplacements.flatMap { $0.phrase.split(separator: " ").map(String.init) }
			// Letters-only shortcuts ("dqs") can be glided too; commitGlide expands them.
			let shortcuts = textReplacements.map(\.shortcut).filter { $0.allSatisfy { $0.isASCII && $0.isLetter } }
			let frequent = learnedWords.filter { $0.value >= 3 }.map(\.key).sorted()
			buildDecoder(extraWords: words + names + phrases + shortcuts + frequent + (devRow ? CodeWords.all : []))
		}
	}
	
	/// Learned words with their own spelling. All-caps ones learned before caps lock was
	/// ignored ("THE") would otherwise turn every later "the" into capitals.
	private var learnedSpellings: [String] {
		learnedWords.keys.filter { $0.contains(where: \.isLowercase) }
	}
	
	private func updateSpellings(_ words: [String]) {
		spellings = Self.calendarNames
		for word in words where word != word.lowercased() { spellings[word.lowercased()] = word }
	}
	
	/// A suggestion in the case it should show in: all caps with caps lock on, else the word's
	/// own spelling (a name keeps its capital), with a capital first letter when `capitalized`.
	private func styled(_ word: String, capitalized: Bool) -> String {
		if shift == .locked { return word.isWebAddress ? word : word.uppercased() }
		let spelled = Self.pronounCased(spellings[word.lowercased()] ?? word)
		return capitalized ? spelled.capitalizedFirst : spelled
	}
	
	/// Weekdays and the months that aren't also ordinary words: always Title Case.
	private static let calendarNames: [String: String] = Dictionary(uniqueKeysWithValues:
		["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday",
		 "January", "February", "April", "June", "July", "September", "October", "November", "December"]
			.map { ($0.lowercased(), $0) })
	
	/// Months that are also ordinary words. Lowercase by default; Title Case after a word that
	/// usually comes before a month ("in May", "since March"). The other case is always offered.
	private static let wordMonths: Set<String> = ["may", "march", "august"]
	private static let beforeMonth: Set<String> = [
		"in", "of", "early", "late", "mid", "since", "until", "till", "last", "next", "this", "every",
		"from", "through", "during", "before", "after", "around", "each", "by",
	]
	
	/// `word` as a month when it is one of `wordMonths` and the word before it (`previous`, or
	/// a number) points to a date.
	private static func monthCased(_ word: String, after previous: String?) -> String {
		guard wordMonths.contains(word.lowercased()), word == word.lowercased(), let previous else { return word }
		let lower = previous.lowercased()
		return beforeMonth.contains(lower) || lower.allSatisfy(\.isNumber) || lower.hasSuffix("th")
			&& lower.dropLast(2).allSatisfy(\.isNumber) ? word.capitalizedFirst : word
	}
	
	/// The other case of a month that is also a word ("may" ↔ "May"), to offer beside it.
	private static func monthAlternate(_ word: String) -> String? {
		guard wordMonths.contains(word.lowercased()) else { return nil }
		return word.first?.isUppercase == true ? word.lowercased() : word.capitalizedFirst
	}
	
	/// "i'm", "i'll", "i'd", "i've" with the pronoun capitalized, like the stock keyboard.
	/// Learned lowercase copies ("i'm" typed before it was fixed) must not undo that.
	private static func pronounCased(_ word: String) -> String {
		word.hasPrefix("i'") || word.hasPrefix("i\u{2019}") ? word.capitalizedFirst : word
	}
	
	private func loadPredictor() {
		guard predictor == nil, let url = Bundle(for: Self.self).url(forResource: "bigrams", withExtension: "txt") else { return }
		Task { [weak self] in
			let predictor = await Task.detached(priority: .utility) { NextWordPredictor(url: url) }.value
			self?.predictor = predictor
			self?.showStartPredictionsIfAtWordStart()
		}
		if let words = Bundle(for: Self.self).url(forResource: "words", withExtension: "txt") {
			Task { [weak self] in
				let model = await Task.detached(priority: .utility) { PrefixModel(url: words) }.value
				self?.prefixModel = model
			}
			Task { [weak self] in
				let (contractions, plainWords) = await Task.detached(priority: .utility) {
					var map: [String: String] = [:]
					var plain: Set<String> = []
					let text = (try? String(contentsOf: words, encoding: .utf8)) ?? ""
					for line in text.split(separator: "\n") where !line.hasPrefix("#") {
						guard let word = line.split(separator: "\t").first else { continue }
						if word.contains("'") {
							map[word.lowercased().replacingOccurrences(of: "'", with: "")] = String(word)
						} else {
							plain.insert(word.lowercased())
						}
					}
					return (map, plain.intersection(map.keys))
				}.value
				self?.contractions = contractions
				self?.contractionKeysThatAreWords = plainWords
			}
		}
	}
	
	/// The English picked in the app (Australian by default).
	private var dictionaryLanguage = "en_AU"
	
	private var checkerLanguage: String {
		// UITextChecker raises (and kills the keyboard) for codes it lacks.
		let available = UITextChecker.availableLanguages
		return available.contains(dictionaryLanguage) ? dictionaryLanguage
		: available.contains("en_US") ? "en_US" : available.first { $0.hasPrefix("en") } ?? "en"
	}
	
	private func isMisspelled(_ word: String) -> Bool {
		!customWords.contains(word.lowercased()) && (learnedWordsLowercased[word.lowercased()] ?? 0) < 3
		&& checkerMisspells(word)
		// "jobbin'" is "jobbing" with the g dropped: spelled as meant.
		&& !(word.hasSuffix("in'") && droppedG(word) == word)
	}

	private func checkerMisspells(_ word: String) -> Bool {
		textChecker.rangeOfMisspelledWord(in: word, range: NSRange(location: 0, length: word.utf16.count),
																			startingAt: 0, wrap: false, language: checkerLanguage).location != NSNotFound
	}

	/// The g-dropped form ("jobbin'") of an unknown word ending in "in" or "in'" whose "-ing"
	/// form is a word ("jobbing"), else nil. Real words ending in "in" (satin, cousin) get none.
	private func droppedG(_ word: String) -> String? {
		var stem = word
		if stem.hasSuffix("'") { stem.removeLast() }
		guard stem.count >= 4, stem.lowercased().hasSuffix("in"), checkerMisspells(stem),
					!checkerMisspells(stem + "g") else { return nil }
		return stem + "'"
	}
	
	/// The contraction for `word`, keeping a typed capital ("Dont" → "Don't").
	private func contraction(for word: String) -> String? {
		guard let match = contractions[word.lowercased()] else { return nil }
		return word.first?.isUppercase == true ? match.capitalizedFirst : match
	}
	
	/// Whether the word at the caret (or the next one) starts a sentence or paragraph.
	private var atSentenceStart: Bool {
		let before = (beforeInput ?? "").dropLast(currentWord.count)
		if before.last?.isNewline == true { return true }
		let trimmed = before.trimmingCharacters(in: .whitespaces)
		return trimmed.isEmpty || ".!?".contains(trimmed.last!)
	}
	
	/// Words before the caret, oldest first (letters and apostrophes only).
	private var wordsBeforeCaret: [String] {
		(beforeInput ?? "")
			.split { !($0.isLetter || $0 == "'") }
			.map(String.init)
	}
	
	/// Counts one use of `word`, keeping the store small. Needs Full Access to save. Stored
	/// lowercase, except words with a capital after the first letter (addEventListener, iPhone).
	/// A word in all capitals was typed with caps lock, so it is stored lowercase too.
	private func learnWord(_ word: String, uses: Int = 1) {
		guard canLearn, word.count > 1 else { return }
		let mixedCase = word.contains(where: \.isLowercase) && word.dropFirst().contains(where: \.isUppercase)
		let key = mixedCase ? word : word.lowercased()
		learnedWords[key, default: 0] += uses
		if let misses = missedWords[key.lowercased()] {
			missedWords[key.lowercased()] = misses > 1 ? misses - 1 : nil
			SharedSettings.missedWords = missedWords
		}
		if learnedWords.count > 5000 {
			learnedWords = Dictionary(uniqueKeysWithValues: learnedWords.sorted { $0.value > $1.value }.prefix(4000).map { ($0.key, $0.value) })
		}
		SharedSettings.learnedWords = learnedWords
	}
	
	/// The user replaced glide's `wrong` result with `right`: teach both.
	private func learnCorrection(from wrong: String, to right: String) {
		guard canLearn, wrong.caseInsensitiveCompare(right) != .orderedSame else { return }
		learnWord(right, uses: 3)
		missedWords[wrong.lowercased(), default: 0] += 1
		SharedSettings.missedWords = missedWords
	}
	
	/// The letter key a tap meant: distance to each key's learned target, weighed against how
	/// likely each letter is next in the current word. Other keys use plain geometry.
	private func resolveTap(at point: CGPoint) -> Int? {
		guard let nearest = keyIndex(at: point) else { return nil }
		guard layer == .letters, let prefixModel, case .character(let tapped) = keys[nearest].action,
					tapped.first?.isLetter == true else { return nearest }
		let prefix = lastPick != nil ? "" : String(currentWord.lowercased().filter { $0.isASCII && $0.isLetter })
		// Asked on every finger move too, so the odds for this prefix are kept.
		let probabilities: [Character: Double]
		if let cached = letterOdds, cached.prefix == prefix {
			probabilities = cached.odds
		} else {
			probabilities = prefixModel.nextLetterProbabilities(after: prefix, learned: learnedWordsLowercased)
			letterOdds = (prefix, probabilities)
		}
		var best = nearest
		var bestScore = Double.infinity
		for (index, key) in keys.enumerated() {
			guard case .character(let character) = key.action, let letter = character.first, letter.isLetter else { continue }
			let aim = keyAim.offset(for: character)
			// A key tapped loosely gets a wider target rather than a moved one.
			let scale = keyAim.scale(for: character)
			let dx = (point.x - key.frame.midX - aim.x) / (Self.tapSigma.width * scale.width)
			let dy = (point.y - key.frame.midY - aim.y) / (Self.tapSigma.height * scale.height)
			let distance = Double(dx * dx + dy * dy)
			guard distance < 9 else { continue }
			// Unknown words keep working: an unlikely letter costs at most ln(100).
			let likelihood = probabilities.isEmpty ? 1 : max(probabilities[letter] ?? 0, 0.01)
			// The log term keeps a wide target from winning taps just for being wide.
			let score = distance / 2 + Double(log(scale.width * scale.height)) - Self.letterWeight * log(likelihood)
			if score < bestScore { bestScore = score; best = index }
		}
		return best
	}
	
	/// Keeps a letter tap until its word is finished: only words the user keeps teach the aim.
	/// Learning from every tap let mistaken taps (fixed with backspace or autocorrect) pull
	/// targets toward the wrong keys, and the drift fed itself.
	private func recordAim(_ index: Int, tap point: CGPoint) {
		guard layer == .letters, case .character(let character) = keys[index].action,
					character.first?.isLetter == true else { return }
		let frame = keys[index].frame
		pendingAim.append((character.lowercased(), CGPoint(x: point.x - frame.midX, y: point.y - frame.midY)))
	}
	
	/// A word ended: its taps move their keys' targets if they spell the word as it stands
	/// (backspaced taps were dropped; a pick, glide or caret move makes them not match).
	private func learnAim(autocorrected: Bool) {
		learnGlideAim()
		defer { pendingAim = [] }
		let word = String(currentWord.lowercased().filter(\.isLetter))
		guard canLearn, !autocorrected, !pendingAim.isEmpty, pendingAim.map(\.letter).joined() == word else { return }
		for tap in pendingAim { keyAim.learn(tap.letter, tapOffset: tap.offset, spread: Self.tapSigma) }
		aimChangesSinceSave += pendingAim.count
		if aimChangesSinceSave >= 20 { saveKeyAim() }
	}
	
	/// The letter keys' centers in the default layout, the space glide paths are in.
	private static let letterCenters: [Character: CGPoint] = {
		var centers: [Character: CGPoint] = [:]
		for key in KeyboardLayout.keys(for: .letters, showsGlobe: false) {
			if case .character(let character) = key.action, let letter = character.first {
				centers[letter] = CGPoint(x: key.frame.midX, y: key.frame.midY)
			}
		}
		return centers
	}()
	
	/// A glided word was kept (the next word or a space, return or punctuation follows it): where
	/// its path passed each letter moves that letter's glide point a little. A word picked from
	/// the glide's options teaches too: the path was meant for it. Backspace drops the glide.
	private func learnGlideAim() {
		guard let glide = pendingGlide else { return }
		pendingGlide = nil
		let word = currentWord.lowercased()
		guard glideAimEnabled, canLearn, glide.options.contains(word) else { return }
		let points = GlideDecoder.letterPoints(of: word, path: glide.path, centers: Self.letterCenters)
		for (letter, point) in points {
			let center = Self.letterCenters[letter]!
			glideAim.learnOffset(String(letter), CGPoint(x: point.x - center.x, y: point.y - center.y))
		}
		glideAimChangesSinceSave += points.count
		if glideAimChangesSinceSave >= 40 {
			saveKeyAim()
			rebuildDecoderForAim()
		}
	}
	
	/// Rebuilds the decoder when its key points changed (glide aim learned, loaded or turned off).
	private func rebuildDecoderForAim() {
		guard let words = decoderExtraWords else { return }
		buildDecoder(extraWords: words)
	}
	
	/// Records the pair "<word before> <finished>" so predictions learn the user's phrasing.
	/// Saving to the App Group needs Full Access.
	private func learnPair(ending finished: String) {
		let words = wordsBeforeCaret
		guard canLearn, words.count >= 2, words.last == finished else { return }
		let before = beforeInput ?? ""
		// Do not pair across a sentence end.
		let previousEnd = before.dropLast(finished.count).trimmingCharacters(in: .whitespaces).last
		guard previousEnd.map({ !".!?\n".contains($0) }) ?? false else { return }
		NextWordPredictor.learn(words[words.count - 2], finished, into: &learnedPairs)
		SharedSettings.learnedPairs = learnedPairs
	}
	
	/// Shows next-word suggestions for the caret position (after a space).
	/// Shows next-word suggestions after `word`, or after the text before the caret.
	private func showPredictions(after word: String? = nil) {
		// Code mode shows its keys rather than English next words.
		if devRow { showSuggestions([]); return }
		if word == nil, showEmailEndings() { return }
		guard let predictor else { return }
		let before = (beforeInput ?? "").trimmingCharacters(in: .whitespaces)
		let sentenceStart = word == nil && (before.isEmpty || ".!?\n".contains(before.last!))
		let previous = sentenceStart ? nil : word ?? wordsBeforeCaret.last
		let words = predictor.predict(after: previous, learned: learnedPairs, limit: slots + blockedWords.count)
			.filter { !blockedWords.contains($0.lowercased()) }.prefix(slots)
			.map { styled($0, capitalized: shift != .off) }
		// The previous word's emoji stay up after its space; none once one follows the word.
		showSuggestions(words, emoji: before.last?.isLetter == true ? emoji(for: previous) : [])
		barShowsPredictions = true
		redrawBar = { [weak self] in self?.showPredictions(after: word) }
	}
	
	private func buildDecoder(extraWords: [String]) {
		var centers = Self.letterCenters
		if glideAimEnabled {
			for (letter, center) in centers {
				let offset = glideAim.offset(for: String(letter))
				centers[letter] = CGPoint(x: center.x + offset.x, y: center.y + offset.y)
			}
		}
		guard extraWords != decoderExtraWords || centers != decoderCenters,
					let url = Bundle(for: Self.self).url(forResource: "words", withExtension: "txt") else { return }
		decoderExtraWords = extraWords
		decoderCenters = centers
		Task { [weak self] in
			let decoder = await Task.detached(priority: .userInitiated) {
				GlideDecoder(centers: centers, pitch: KeyboardLayout.pitch, wordsURL: url, extraWords: extraWords)
			}.value
			// An older build finishing late must not replace a newer one.
			guard let self, decoderExtraWords == extraWords, decoderCenters == centers else { return }
			self.decoder = decoder
		}
	}
	
	/// Replaces a text-replacement shortcut right before the caret with its phrase.
	/// Called before a space, return or punctuation is inserted, like the stock keyboard.
	/// Returns what replaced the word, if anything: the host's text can lag behind for a moment.
	/// `symbols` also replaces a shortcut with symbols in it ("->"), back to the last space: on
	/// space, return and glides, not on punctuation that may be part of the shortcut. Never in
	/// developer mode, where such shortcuts are only suggested.
	@discardableResult
	private func applyTextReplacement(symbols: Bool = false) -> String? {
		// Terminal mode: never rewrite typed text. Its backspaces reach the shell, and what the
		// keyboard sees (the app's input buffer) isn't the command line.
		guard !terminalMode else { return nil }
		let word = currentWord
		debugLog("replace word=\(word) before=\((beforeInput ?? "").suffix(12))")
		let token = currentToken
		if symbols, !devRow, token != word,
			 let match = textReplacements.first(where: { $0.shortcut.caseInsensitiveCompare(token) == .orderedSame }) {
			for _ in token { history.deleteBackward() }
			insertPhrase(match.phrase)
			return match.phrase
		}
		if word == "i", !devRow || iIsProse {
			// The pronoun is always capitalized, like the stock keyboard.
			history.deleteBackward()
			history.insert("I")
			return "I"
		}
		if !devRow, word == word.lowercased(), let name = Self.calendarNames[word] {
			// "monday" → "Monday" on space, like the stock keyboard.
			for _ in word { history.deleteBackward() }
			history.insert(name)
			return name
		}
		if !devRow, let fixed = contraction(for: word), !contractionKeysThatAreWords.contains(word.lowercased()) {
			// "im" → "I'm" on space, but real words like "ill" or "cant" stay as typed.
			for _ in word { history.deleteBackward() }
			history.insert(fixed)
			return fixed
		}
		guard !word.isEmpty,
					let match = textReplacements.first(where: { $0.shortcut.caseInsensitiveCompare(word) == .orderedSame })
						else { return nil }
		for _ in word { history.deleteBackward() }
		insertPhrase(match.phrase)
		return match.phrase
	}
	
	/// Inserts a text replacement's phrase. With auto-close on, openers it ends with get their
	/// closers after the cursor: "document.querySelector('" → "document.querySelector('|')".
	/// A phrase starting with punctuation ("xv" → "‽!‽!!") attaches to the word before it,
	/// dropping the space between, as typed punctuation does after a pick.
	private func insertPhrase(_ phrase: String) {
		let before = beforeInput ?? ""
		if phrase.first?.isPunctuation == true, before.last == " ",
			 before.dropLast().last.map({ !$0.isWhitespace }) == true {
			history.deleteBackward()
		}
		history.insert(phrase)
		guard autoPair else { return }
		var closers = ""
		for character in phrase.reversed() {
			guard let close = Self.pairs[String(character)] else { break }
			closers += close
		}
		if !closers.isEmpty {
			history.insert(closers)
			history.move(by: -closers.count)
		}
	}
	
	/// In code mode a lone "i" is usually a variable. It reads as the pronoun only right
	/// after a word that isn't a declaration ("swipe i" yes; "let i", "; i" no).
	private var iIsProse: Bool {
		let before = (beforeInput ?? "").dropLast()  // drop the "i"
		guard before.last == " " else { return before.isEmpty }
		let previous = before.dropLast().reversed().prefix { $0.isLetter || $0 == "'" }
		return !previous.isEmpty && !["let", "const", "var"].contains(String(previous.reversed()))
	}
	
	/// Letters and apostrophes right before the caret.
	private var currentWord: String {
		let before = beforeInput ?? ""
		return String(before.reversed().prefix { $0.isLetter || $0.isNumber || $0 == "'" }.reversed())
	}
	
	/// Letters, digits and symbols back to the last space: how a shortcut like "->" is typed.
	private var currentToken: String {
		let before = beforeInput ?? ""
		return String(before.reversed().prefix { !$0.isWhitespace }.reversed())
	}
	
	/// Text replacement phrases in the bar, and the typed text each one replaces.
	private var shownReplacements: [String: String] = [:]
	
	/// Text replacements for what is being typed: shortcuts starting with the word or the
	/// token (symbols included), exact matches first, then shorter shortcuts.
	private func replacementMatches() -> [(typed: String, phrase: String, exact: Bool)] {
		let word = currentWord
		var matches: [(typed: String, phrase: String, exact: Bool, length: Int)] = []
		for typed in Set([word, currentToken]) where typed.count >= 2 {
			for entry in textReplacements where entry.shortcut.lowercased().hasPrefix(typed.lowercased()) {
				matches.append((typed, entry.phrase, entry.shortcut.count == typed.count, entry.shortcut.count))
			}
		}
		matches.sort { ($0.exact ? 0 : 1, $0.length) < ($1.exact ? 0 : 1, $1.length) }
		var seen: Set<String> = []
		return matches.filter { seen.insert($0.phrase).inserted }.map { ($0.typed, $0.phrase, $0.exact) }
	}
	
	/// Shows suggestions for the word being typed, always as "typed" | middle | other.
	/// The middle is picked (bold) when space will apply it: a misspelling's fix, or the
	/// phrase of a text replacement whose shortcut is the word. Emoji phrases of other
	/// matching shortcuts ("hu" → 🫂, "huf" → 🥵) all show in the emoji slot.
	private func showTypingSuggestions() {
		pendingCorrection = nil
		shownReplacements = [:]
		if showEmailEndings() { return }
		let word = currentWord
		let replacements = lastPick == nil ? replacementMatches() : []
		// The 123 pages offer emoji for an emoticon or number at the caret (";)" → 😉, "100" → 💯).
		let emoticon = lastPick == nil && !devRow && (layer == .numbers || layer == .symbols)
		? EmojiWords.emoticon(endingAt: currentToken) : nil
		// No word or shortcut at the caret (after punctuation or a symbol): offer the next word instead.
		guard !word.isEmpty || !replacements.isEmpty || emoticon != nil else { return showPredictions() }
		var others = word.isEmpty ? [] : typingSuggestions()
		var picked: String?
		if devRow {
			// Code mode: code words first, no autocorrect.
			if !word.isEmpty { others = CodeWords.matching(word) + others }
		} else if terminalMode {
			// Terminal mode: suggestions only, no autocorrect.
		} else if let fix = others.first(where: { !$0.contains("-") && !$0.contains(" ") }), word.count >= 2,
							contraction(for: word) == nil, isMisspelled(word) {
			pendingCorrection = (word, fix)
			picked = fix
		}
		var phrases: [String] = []
		var replacementEmoji: [String] = []
		var replacementPicked = false
		for match in replacements {
			shownReplacements[match.phrase] = match.typed
			// Space applies an exact shortcut: a symbol one only outside developer mode.
			if !replacementPicked, !terminalMode, match.exact, match.typed == word || !devRow {
				replacementPicked = true
				pendingCorrection = nil  // space applies the replacement itself
				picked = match.phrase
				phrases.insert(match.phrase, at: 0)
			} else if match.phrase.isEmoji {
				replacementEmoji.append(match.phrase)
			} else {
				phrases.append(match.phrase)
			}
		}
		others = phrases + others
		var unique: [String] = []
		for candidate in others where candidate != word && !unique.contains(candidate) { unique.append(candidate) }
		// The shortcuts' emoji, then the word's (or its fix's), take the last slot.
		var emoji = replacementEmoji
		if let emoticon, !emoji.contains(emoticon.emoji) {
			shownReplacements[emoticon.emoji] = emoticon.typed
			emoji.insert(emoticon.emoji, at: 0)
		}
		for candidate in self.emoji(for: word) + (word.isEmpty ? [] : self.emoji(for: picked))
					where !emoji.contains(candidate) && candidate != picked {
			emoji.append(candidate)
		}
		emoji = Array(emoji.prefix(Self.maxBarEmoji))
		// Nothing found: the bar still shows the word as typed, so it never looks stuck.
		if unique.isEmpty && emoji.isEmpty && word.isEmpty { return showSuggestions([]) }
		// A typed symbol shortcut has no "typed" slot: there is no word to keep.
		let typed = word.isEmpty ? [] : ["\"\(word)\""]
		// Nothing picked: space keeps the word as typed, so its quoted slot is the bold one.
		showSuggestions(typed + unique.prefix((emoji.isEmpty ? slots : slots - 1) - typed.count),
										selected: picked ?? typed.first, emoji: emoji)
	}
	
	/// Domain endings offered while an address's domain is typed ("a@g." or "a@g.co").
	private static let emailEndings = [".com", ".net", ".org", ".edu", ".cat"]
	
	/// In an email address's domain, after a dot ("A@g.", "A@g.co"): offers the endings starting with
	/// what follows the dot instead of words; a tap replaces the dot and that text. Returns false elsewhere.
	private func showEmailEndings() -> Bool {
		let token = currentToken
		guard !devRow, let match = token.range(of: #"[^@\s]+@[\w-]+(\.[\w-]+)*\.\w*$"#, options: .regularExpression),
					match.upperBound == token.endIndex, let dot = token.lastIndex(of: ".") else { return false }
		let typed = String(token[dot...])
		let endings = Self.emailEndings.filter { $0.hasPrefix(typed.lowercased()) && $0 != typed.lowercased() }
		shownReplacements = Dictionary(uniqueKeysWithValues: endings.map { ($0, typed) })
		pendingCorrection = nil
		showSuggestions(endings, all: true)
		return true
	}
	
	/// Emoji for a word, in the chosen skin tone: yours and the hand-picked ones, then ones whose
	/// names have the word. None in code mode.
	private func emoji(for word: String?) -> [String] {
		guard !devRow, let word else { return [] }
		var result = EmojiWords.emoji(for: word, tone: skinTone)
		for emoji in EmojiCatalog.emoji(namedBy: word.lowercased()) where result.count < Self.maxBarEmoji {
			let text = emoji.toned(skinTone)
			if !result.contains(text) { result.append(text) }
		}
		return Array(result.prefix(Self.maxBarEmoji))
	}
	
	/// Spelling guesses for a misspelled word, completions otherwise. Custom words count as spelled right.
	private func typingSuggestions() -> [String] {
		let word = currentWord
		guard word.count >= 2, lastPick == nil else { return [] }
		let language = checkerLanguage
		let range = NSRange(location: 0, length: word.utf16.count)
		let custom = customWords.filter { $0.hasPrefix(word.lowercased()) && $0 != word.lowercased() }.sorted()
		let misspelled = isMisspelled(word)
		let completions = textChecker.completions(forPartialWordRange: range, in: word, language: language) ?? []
		// A longer unknown word may be a word being typed ("epilep"): its completions come
		// before spelling guesses ("pileup"). Shorter ones are likelier typos ("helo" → hello).
		let checker = misspelled
		? (word.count >= 5 ? Array(completions.prefix(2)) : [])
			+ (textChecker.guesses(forWordRange: range, in: word, language: language) ?? [])
		: completions
		var result: [String] = devRow ? [] : Self.monthAlternate(word).map { [$0] } ?? []
		// Dropped g: "jobbin" offers "jobbin'" first (and autocorrects to it); a typed "-ing"
		// word offers its "-in'" form next to it.
		var gForms: [String] = []
		if !devRow {
			if let dropped = droppedG(word) {
				gForms = [dropped]
			} else if word.count >= 5, word.lowercased().hasSuffix("ing"), !misspelled {
				gForms = [String(word.dropLast()) + "'"]
			}
		}
		// Split guesses ("job-bin", "job bin") go last: offered, never the first pick.
		let isSplit = { (candidate: String) in candidate.contains("-") || candidate.contains(" ") }
		let ordered = checker.filter { !isSplit($0) } + checker.filter(isSplit)
		for candidate in gForms + (contraction(for: word).map { [$0] } ?? []) + custom + ordered
					where !result.contains(candidate) && candidate != word && !blockedWords.contains(candidate.lowercased()) {
			result.append(styled(candidate, capitalized: word.first?.isUppercase == true))
		}
		return Array(result.prefix(slots))
	}
	
	// MARK: - Glide typing
	
	/// Whether a glided or predicted word needs a space after `last`: only after a word, or
	/// after sentence punctuation in prose. Symbols ("#", "@", "(", quotes) and, in code mode,
	/// "." attach the word ("#main", "document.querySelector(").
	private func needsSpace(after last: Character?) -> Bool {
		guard let last else { return false }
		if last.isLetter || last.isNumber { return true }
		return !devRow && ".,?!;:)]}”’".contains(last)
	}
	
	private func commitGlide(_ words: [String], path: [CGPoint]) {
		debugLog("commit start")
		defer { debugLog("commit end") }
		guard let best = words.first else { return }
		// The glide before this one was kept.
		if emojiSearch == nil { learnGlideAim() }
		if let query = emojiSearch {
			// Glided words go into the emoji search, a space apart.
			let separator = query.isEmpty || query.hasSuffix(" ") ? "" : " "
			emojiSearch = query + separator + best.lowercased()
			emojiSearchGlide = separator + best.lowercased()
			showSuggestions([])
			return
		}
		history.begin(.other)
		// A glide ends the tapped word before it like space does: "i" → "I", "im" → "I'm".
		var replaced: String?
		if lastPick == nil, !currentToken.isEmpty { replaced = applyTextReplacement(symbols: true) }
		// Judge the space by what was just typed: right after a replacement the host may still
		// report the old text ("xv" when "‽!‽!!" is in).
		if needsSpace(after: replaced?.last ?? beforeInput?.last) {
			history.insert(" ")
			// That space can start a sentence ("odd?" + glide): capitalize like the space key.
			// Only from off, so a shift the user pressed stays.
			if shift == .off { updateAutoShift() }
		}
		if let match = textReplacements.first(where: { $0.shortcut.caseInsensitiveCompare(best) == .orderedSame }) {
			// A glided text replacement shortcut types its phrase.
			insertPhrase(match.phrase)
			lastPick = Pick(word: match.phrase, options: [])
			showSuggestions([])
			updateAutoShift()
			return
		}
		let glideShift = shift
		// The word before the glide, digits included ("5 may"), for a month's case.
		let previousWord = (beforeInput ?? "").split(whereSeparator: \.isWhitespace).last
			.map { String($0.filter { $0.isLetter || $0.isNumber }) }
		let word = devRow ? cased(best, shift: glideShift)
			: Self.monthCased(cased(best, shift: glideShift), after: previousWord)
		history.insert(word)
		if autoPair, word.hasSuffix("(") {
			history.insert(")")
			history.move(by: -1)
		}
		learnPair(ending: word)
		if shift == .on { shift = .off; refreshLabels() }
		var options: [String] = []
		for candidate in words.map({ $0 == best ? word : cased($0, shift: glideShift) })
					where !options.contains(where: { $0.caseInsensitiveCompare(candidate) == .orderedSame }) {
			options.append(candidate)
		}
		options = Array(options.prefix(slots))
		if !devRow, let other = Self.monthAlternate(word) {
			// "may" and "May" both: the other case goes beside the pick.
			options.removeAll { $0 == other }
			options.insert(other, at: min(1, options.count))
			options = Array(options.prefix(slots))
		}
		lastPick = Pick(word: word, options: options)
		pendingGlide = (path, options.map { $0.lowercased() })
		rememberBar(word, options: options)
		showSuggestions(options, selected: word, emoji: emoji(for: word))
		updateAutoShift()
	}
	
	/// A glided word in the case `shift` asks for, keeping the word's own spelling otherwise.
	private func cased(_ word: String, shift: ShiftState) -> String {
		let spelled = Self.pronounCased(spellings[word.lowercased()] ?? word)
		switch shift {
		case .off: return spelled
		case .on: return spelled.capitalizedFirst
		case .locked: return word.isWebAddress ? word : word.uppercased()
		}
	}
	
	/// Shows up to 3 words. A `selected` word goes in the middle in bold, like the stock
	/// keyboard's current pick. `emoji` share the last slot, leaving two for words.
	/// `all` shows every word instead, each in an equal share of the bar (email endings).
	private func showSuggestions(_ words: [String], selected: String? = nil, emoji: [String] = [], all: Bool = false) {
		let emoji = EmojiWords.genderOrdered(emoji)
		clearBar()
		barShowsPredictions = false
		redrawBar = { [weak self] in self?.showSuggestions(words, selected: selected, emoji: emoji, all: all) }
		// The emoji page has a search field instead of suggestions; searching shows results.
		if layer == .emoji { return showEmojiSearchField() }
		if layer == .color { return showColorFormats() }
		if let emojiSearch { return showEmojiSearch(emojiSearch) }
		if words.isEmpty && devRow {
			showDevKeys()
			return
		}
		var ordered = all ? words : Array(words.prefix(emoji.isEmpty ? slots : slots - 1))
		// The typed word in quotes keeps the case it was typed in ("SigMAH" stays so under caps lock).
		func typed(_ word: String) -> Bool { word.count > 2 && word.hasPrefix("\"") && word.hasSuffix("\"") }
		if shift == .locked {
			// Caps lock: every suggestion in capitals, as it would be typed.
			ordered = ordered.map { $0.isWebAddress || typed($0) ? $0 : $0.uppercased() }
		} else if !devRow && atSentenceStart
								&& (shift != .off || currentWord.first?.isUppercase == true || lastPick?.word.first?.isUppercase == true) {
			// The first word of a sentence or paragraph is offered capitalized, unless shift was
			// turned off there (then the words stay lowercase).
			ordered = ordered.map { typed($0) ? $0 : $0.capitalizedFirst }
		}
		// Casing can make two options the same ("may", "May" at a sentence start).
		ordered = ordered.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
		// Fewer words than slots share the bar (3 words in a 5-slot bar get a third each); the
		// pick goes in the middle.
		let middle = (ordered.count - 1) / 2
		// The pick by its exact spelling first, so "May" and "may" side by side stay apart.
		let selectedIndex = selected.flatMap { selected in
			ordered.firstIndex(of: selected) ?? ordered.firstIndex { $0.caseInsensitiveCompare(selected) == .orderedSame }
		}
		// The typed word in quotes, bold when space keeps it, stays first like always.
		let keepsPlace = selectedIndex.map { typed(ordered[$0]) } ?? false
		if let selectedIndex, !keepsPlace {
			let pick = ordered.remove(at: selectedIndex)
			ordered.insert(pick, at: min(middle, ordered.count))
		}
		let selectedWord = selectedIndex.map { keepsPlace ? ordered[$0] : ordered[min(middle, ordered.count - 1)] }
		shownSuggestions = ordered + emoji
		shownWords = ordered
		let color = barTextColor
		for word in ordered {
			let isSelected = word == selectedWord
			var configuration = UIButton.Configuration.plain()
			// Long ones (emails, links) take two centered lines, breaking before "@" when that fits.
			// The cutoff shrinks with narrower slots (14 letters at 3 slots, 8 at 5).
			let long = word.count > 42 / max(slots, 3)
			configuration.title = textStyle.apply(word).replacingOccurrences(of: "@", with: "\u{200B}@")
			configuration.titleAlignment = .center
			configuration.titleLineBreakMode = .byWordWrapping
			configuration.baseForegroundColor = color
			// Text centers between the bar's top line and the keys (equal insets: the font's line box
			// puts capitals and baseline evenly; a lift made it look high, more so with taller bars).
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 1, bottom: 6, trailing: 1)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = KeyboardFonts.bar.font(ofSize: long ? 13 : 17, weight: isSelected ? .bold : .regular)
				return attributes
			}
			let button = SuggestionButton(configuration: configuration)
			// The word as typed ("word" in quotes) and code keys can't be removed.
			if !devRow && !word.hasPrefix("\"") && shownReplacements[word] == nil { button.removableWord = word }
			button.titleLabel?.numberOfLines = 2
			button.titleLabel?.textAlignment = .center
			button.addAction(UIAction { [weak self] _ in self?.debugLog("down \(word)") }, for: .touchDown)
			button.addAction(UIAction { [weak self] _ in self?.debugLog("cancel \(word)") }, for: .touchCancel)
			button.addAction(UIAction { [weak self] action in
				self?.pulse(action.sender as? UIView)
				self?.acceptSuggestion(word)
			}, for: .touchUpInside)
			// The button fills the slot, so the whole strip is tappable. The selected word is
			// bold on the clear bar, with no key-colored capsule.
			let slot = UIView()
			button.translatesAutoresizingMaskIntoConstraints = false
			slot.addSubview(button)
			NSLayoutConstraint.activate([
				button.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
				button.trailingAnchor.constraint(equalTo: slot.trailingAnchor),
				button.topAnchor.constraint(equalTo: slot.topAnchor),
				button.bottomAnchor.constraint(equalTo: slot.bottomAnchor),
			])
			button.contentVerticalAlignment = .center
			suggestionBar.addArrangedSubview(slot)
		}
		if !emoji.isEmpty {
			// Emoji alone keep to the last slot.
			if ordered.isEmpty { for _ in 0..<(slots - 1) { suggestionBar.addArrangedSubview(placeholderSlot()) } }
			// Slots stay equal unless the emoji don't fit in one (5 slots, 3 emoji): then the
			// emoji slot widens to fit them and the words share the rest.
			let wordSlots = suggestionBar.arrangedSubviews
			let emojiRow = emojiSlot(emoji, color: color)
			suggestionBar.distribution = .fill
			suggestionBar.addArrangedSubview(emojiRow)
			var constraints = wordSlots.dropFirst().map { $0.widthAnchor.constraint(equalTo: wordSlots[0].widthAnchor) }
			// Past 3 the emoji scroll inside the slot, which then shows three and a bit of the fourth.
			let minimum = emoji.count > 3 ? 3.5 * Self.scrollingEmojiWidth : CGFloat(emoji.count) * Self.emojiCellWidth
			constraints.append(emojiRow.widthAnchor.constraint(greaterThanOrEqualToConstant: minimum))
			if let first = wordSlots.first {
				let equal = emojiRow.widthAnchor.constraint(equalTo: first.widthAnchor)
				equal.priority = .defaultHigh
				constraints.append(equal)
			}
			NSLayoutConstraint.activate(constraints)
		}
		addDividers(to: suggestionBar, color: color)
	}
	
	/// Narrowest cell a 24 pt emoji fits in uncut.
	private static let emojiCellWidth: CGFloat = 32
	/// Each emoji's cell in a scrolling row (4+ emoji). Same as `emojiCellWidth`: narrower
	/// cells (28, 30) clipped the emoji on the phone.
	private static let scrollingEmojiWidth: CGFloat = emojiCellWidth
	/// Most emoji the bar offers for a word; past 3 they scroll in their slot.
	private static let maxBarEmoji = 24
	
	/// Empties the bar and puts back equal slots (an emoji slot can make it uneven).
	private func clearBar() {
		suggestionBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
		suggestionBar.distribution = .fillEqually
	}
	
	/// Emoji side by side in one slot, like the stock keyboard. More than three scroll sideways
	/// (slide along them), with a small chevron at the screen's edge while more are hidden.
	private func emojiSlot(_ emoji: [String], color: UIColor) -> UIView {
		let row = UIStackView()
		row.distribution = .fillEqually
		var buttons: [UIButton] = []
		for character in emoji {
			var configuration = UIButton.Configuration.plain()
			configuration.title = character
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = .systemFont(ofSize: 24)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.contentVerticalAlignment = .center
			button.addAction(UIAction { [weak self] action in
				self?.pulse(action.sender as? UIView)
				self?.acceptEmoji(character)
			}, for: .touchUpInside)
			buttons.append(button)
			if emoji.count > 3 { continue }
			// Wrapped like a word slot, so the tap pulse and dividers work the same.
			let cell = UIView()
			button.translatesAutoresizingMaskIntoConstraints = false
			cell.addSubview(button)
			NSLayoutConstraint.activate([
				button.leadingAnchor.constraint(equalTo: cell.leadingAnchor),
				button.trailingAnchor.constraint(equalTo: cell.trailingAnchor),
				button.topAnchor.constraint(equalTo: cell.topAnchor),
				button.bottomAnchor.constraint(equalTo: cell.bottomAnchor),
			])
			row.addArrangedSubview(cell)
		}
		guard emoji.count > 3 else {
			addDividers(to: row, color: color)
			return row
		}
		let slot = UIView()
		let scrolling = EmojiResultsRow(buttons: buttons, itemWidth: Self.scrollingEmojiWidth)
		let more = UIImageView(image: UIImage(systemName: "chevron.right",
			withConfiguration: UIImage.SymbolConfiguration(pointSize: 8, weight: .semibold)))
		more.tintColor = color.withAlphaComponent(0.4)
		more.isUserInteractionEnabled = false
		scrolling.onEdges = { [weak more] _, right in more?.isHidden = !right }
		for subview in [scrolling, more] as [UIView] {
			subview.translatesAutoresizingMaskIntoConstraints = false
			slot.addSubview(subview)
		}
		NSLayoutConstraint.activate([
			scrolling.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
			// The row (and its fade) runs on to the screen's edge, 8 pt past the bar, under the chevron.
			scrolling.trailingAnchor.constraint(equalTo: slot.trailingAnchor, constant: 8),
			scrolling.topAnchor.constraint(equalTo: slot.topAnchor),
			scrolling.bottomAnchor.constraint(equalTo: slot.bottomAnchor),
			// Almost at the screen's edge (the bar ends 8 pt short of it; the slot isn't in the
			// view tree yet, so a constraint to the screen would crash), level with the emoji,
			// which sit at center.
			more.trailingAnchor.constraint(equalTo: slot.trailingAnchor, constant: 7),
			more.centerYAnchor.constraint(equalTo: slot.centerYAnchor),
		])
		return slot
	}
	
	/// Hairline dividers between slots, the pick's too; none next to empty slots.
	private func addDividers(to stack: UIStackView, color: UIColor) {
		let slots = stack.arrangedSubviews
		for index in slots.indices.dropFirst() where slots[index - 1].tag != Self.placeholderSlotTag && slots[index].tag != Self.placeholderSlotTag {
			let divider = FadedLine(vertical: true)
			divider.backgroundColor = color.withAlphaComponent(0.2)
			divider.isUserInteractionEnabled = false
			divider.translatesAutoresizingMaskIntoConstraints = false
			slots[index].addSubview(divider)
			NSLayoutConstraint.activate([
				divider.centerXAnchor.constraint(equalTo: slots[index].leadingAnchor, constant: -stack.spacing / 2),
				divider.centerYAnchor.constraint(equalTo: slots[index].centerYAnchor),
				divider.widthAnchor.constraint(equalToConstant: 1 / max(traitCollection.displayScale, 1)),
				divider.heightAnchor.constraint(equalToConstant: 28),
			])
		}
	}
	
	/// The color page's bar: the picked color as hex, hsl() and oklch(); a tap types it
	/// (replacing a selected color).
	private func showColorFormats() {
		shownSuggestions = []
		let color = barTextColor
		for text in colorPage.formats {
			var configuration = UIButton.Configuration.plain()
			configuration.title = text
			configuration.baseForegroundColor = color
			configuration.titleLineBreakMode = .byTruncatingTail
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 2, bottom: 6, trailing: 2)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = .monospacedSystemFont(ofSize: 13, weight: .semibold)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.titleLabel?.adjustsFontSizeToFitWidth = true
			button.titleLabel?.minimumScaleFactor = 0.6
			button.addAction(UIAction { [weak self] action in
				self?.pulse(action.sender as? UIView)
				self?.typeColorFormat(text)
			}, for: .touchUpInside)
			let slot = UIView()
			button.translatesAutoresizingMaskIntoConstraints = false
			slot.addSubview(button)
			NSLayoutConstraint.activate([
				button.leadingAnchor.constraint(equalTo: slot.leadingAnchor),
				button.trailingAnchor.constraint(equalTo: slot.trailingAnchor),
				button.topAnchor.constraint(equalTo: slot.topAnchor),
				button.bottomAnchor.constraint(equalTo: slot.bottomAnchor),
			])
			suggestionBar.addArrangedSubview(slot)
		}
		addDividers(to: suggestionBar, color: color)
	}
	
	/// Types a color format and copies it. Into a field holding only hex digits (Apple's color picker's
	/// "sRGB Hex Color #" field, which refuses "#"), hex goes in bare and in the field's case.
	private func typeColorFormat(_ format: String) {
		var text = format
		let field = (textDocumentProxy.documentContextBeforeInput ?? "") + (textDocumentProxy.selectedText ?? "")
			+ (textDocumentProxy.documentContextAfterInput ?? "")
		if text.hasPrefix("#"), !field.isEmpty, field.allSatisfy(\.isHexDigit) {
			text.removeFirst()
			if field.contains(where: \.isUppercase), !field.contains(where: \.isLowercase) { text = text.uppercased() }
		}
		debugLog("color type \(text) field=\(field.prefix(12))")
		history.begin(.other)
		// A hex color ending at the caret (no selection) is replaced: "#" plus 3–8 hex digits, or
		// the bare digits when the whole field is hex (Apple's picker field).
		let before = textDocumentProxy.documentContextBeforeInput ?? ""
		let selected = textDocumentProxy.selectedText ?? ""
		let run = before.range(of: "#[0-9a-fA-F]{3,8}$", options: .regularExpression)
			?? (field.allSatisfy(\.isHexDigit) ? before.range(of: "[0-9a-fA-F]+$", options: .regularExpression) : nil)
		if selected.isEmpty, let run {
			for _ in 0..<before[run].count { history.deleteBackward() }
		}
		history.insert(text)
		history.endGroup()
		// Copied too, with its "#", for a field that refuses typed text: its own Paste still works.
		if hasFullAccess { UIPasteboard.general.string = format }
	}
	
	// MARK: Emoji search
	
	/// The emoji page's bar: a field that starts a search. On the symbols page, a search
	/// button and the categories by name, sliding, to jump to.
	private func showEmojiSearchField() {
		shownSuggestions = []
		if showsSymbols { return showSymbolsBar() }
		var configuration = UIButton.Configuration.plain()
		configuration.title = "Search Emoji"
		configuration.image = UIImage(systemName: "magnifyingglass")
		configuration.imagePadding = 6
		configuration.baseForegroundColor = barTextColor.withAlphaComponent(0.6)
		configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
		let button = UIButton(configuration: configuration)
		button.addAction(UIAction { [weak self] _ in self?.startEmojiSearch() }, for: .touchUpInside)
		suggestionBar.addArrangedSubview(button)
	}
	
	private func showSymbolsBar() {
		let color = barTextColor
		var searchConfiguration = UIButton.Configuration.plain()
		searchConfiguration.image = UIImage(systemName: "magnifyingglass")
		searchConfiguration.baseForegroundColor = color.withAlphaComponent(0.7)
		searchConfiguration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
		let search = UIButton(configuration: searchConfiguration)
		search.addAction(UIAction { [weak self] _ in self?.startEmojiSearch() }, for: .touchUpInside)
		let names = SymbolCatalog.categories.enumerated().map { index, category in
			var configuration = UIButton.Configuration.plain()
			configuration.title = category.name
			configuration.baseForegroundColor = color
			configuration.titleLineBreakMode = .byClipping
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = KeyboardFonts.bar.font(ofSize: 14)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.addAction(UIAction { [weak self] _ in self?.emojiPage.scroll(toCategory: index) }, for: .touchUpInside)
			return button
		}
		let row = UIStackView(arrangedSubviews: [search, EmojiResultsRow(buttons: names, itemWidth: nil, spacing: 16)])
		row.spacing = 4
		search.widthAnchor.constraint(equalToConstant: 40).isActive = true
		suggestionBar.addArrangedSubview(row)
	}
	
	/// While searching: ✕, the search text, and the first results to tap.
	private func showEmojiSearch(_ query: String) {
		let color = barTextColor
		let results = EmojiCatalog.search(query, tone: skinTone, in: showsSymbols ? SymbolCatalog.categories : nil)
		shownSuggestions = results
		func button(_ configure: (inout UIButton.Configuration) -> Void, action: @escaping () -> Void) -> UIButton {
			var configuration = UIButton.Configuration.plain()
			configuration.baseForegroundColor = color
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
			configure(&configuration)
			let button = UIButton(configuration: configuration)
			button.addAction(UIAction { _ in action() }, for: .touchUpInside)
			return button
		}
		let close = button({ $0.image = UIImage(systemName: "xmark.circle.fill") }) { [weak self] in self?.endEmojiSearch() }
		close.tintColor = color.withAlphaComponent(0.5)
		let field = button({ configuration in
			configuration.title = query.isEmpty ? (self.showsSymbols ? "Search Symbols" : "Search Emoji") : query
			configuration.titleLineBreakMode = .byTruncatingHead
			configuration.baseForegroundColor = query.isEmpty ? color.withAlphaComponent(0.5) : color
		}) {}
		field.contentHorizontalAlignment = .leading
		let found = EmojiResultsRow(buttons: Array(results.prefix(60)).map { emoji in
			button({ configuration in
				configuration.title = emoji
				configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
					var attributes = attributes
					attributes.font = .systemFont(ofSize: 24)
					return attributes
				}
			}) { [weak self] in self?.typeEmoji(emoji) }
		}, itemWidth: Self.emojiCellWidth)
		found.offset = emojiResultsScroll.query == query ? emojiResultsScroll.offset : 0
		found.onScroll = { [weak self] in self?.emojiResultsScroll = (query, $0) }
		let row = UIStackView(arrangedSubviews: [close, field, found])
		row.spacing = 4
		close.widthAnchor.constraint(equalToConstant: 32).isActive = true
		field.widthAnchor.constraint(equalTo: row.widthAnchor, multiplier: 0.3).isActive = true
		suggestionBar.addArrangedSubview(row)
	}
	
	/// Every style in the bar, each named in itself: slide to scroll, tap to type in it.
	private func showStylePicker() {
		clearBar()
		redrawBar = nil
		let color = barTextColor
		let current = textStyle
		let buttons = TextStyle.allCases.map { style in
			var configuration = UIButton.Configuration.plain()
			configuration.title = style.name
			configuration.baseForegroundColor = color
			configuration.titleLineBreakMode = .byClipping
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = .systemFont(ofSize: 16, weight: style == current ? .bold : .regular)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.addAction(UIAction { [weak self] _ in
				self?.pickTextStyle(style)
			}, for: .touchUpInside)
			return button
		}
		// Names at their own width, two characters' space apart.
		let row = EmojiResultsRow(buttons: buttons, itemWidth: nil, spacing: 18)
		row.startItem = TextStyle.allCases.firstIndex(of: current)
		suggestionBar.addArrangedSubview(row)
	}
	
	/// The letter keys now type the search, with results in the bar.
	private func startEmojiSearch() {
		emojiSearch = ""
		shift = .off
		switchLayer(.letters)
		showSuggestions([])
	}
	
	private func endEmojiSearch() {
		emojiSearch = nil
		switchLayer(SharedSettings.emojiSearchExitsToLetters ? .letters : .emoji)
		showSuggestions([])
	}
	
	/// Tab with text selected puts a tab at the start of every line the selection touches,
	/// like a code editor, as one undo step. Keyboards can't select text, so the caret ends
	/// after the last indented line rather than keeping the lines selected. False with no
	/// selection: tab is typed as usual.
	private func indentSelection() -> Bool {
		guard let selected = textDocumentProxy.selectedText, !selected.isEmpty else { return false }
		let before = textDocumentProxy.documentContextBeforeInput ?? ""
		// The first line's text before the selection: the tab goes in front of it.
		let linePrefix = before.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
		let lines = selected.components(separatedBy: "\n")
		// A selection ending right after a line break doesn't touch the next line.
		let lastTouched = lines.count > 1 && lines.last == "" ? lines.count - 2 : lines.count - 1
		let indented = lines.enumerated().map { index, line in
			index > 0 && index <= lastTouched ? "\t" + line : line
		}.joined(separator: "\n")
		history.begin(.other)
		// The selection's own text goes back unstyled, whatever text style is on.
		let style = history.style
		history.style = .regular
		history.insert(indented)
		history.move(by: -(indented.utf16.count + linePrefix.utf16.count))
		history.insert("\t")
		history.move(by: indented.utf16.count + linePrefix.utf16.count)
		history.style = style
		history.endGroup()
		debugLog("indent \(lastTouched + 1) lines")
		return true
	}
	
	/// Keys that edit the search rather than the text. Returns false for the rest (shift, 123).
	private func typeIntoEmojiSearch(_ action: KeyAction) -> Bool {
		emojiSearchGlide = nil
		switch action {
		case .character(let character): emojiSearch?.append(character.lowercased())
		case .space: emojiSearch?.append(" ")
		case .returnKey: endEmojiSearch(); return true
		case .nextKeyboard:
			emojiSearch = nil
			switchLayer(.emoji)
			return true
		default: return false
		}
		showSuggestions([])
		return true
	}
	
	/// Developer keys in the bar, when there is nothing to suggest.
	private func showDevKeys() {
		shownSuggestions = []
		let color = barTextColor
		let row = UIStackView()
		row.distribution = .fillEqually
		for key in KeyboardLayout.devKeys {
			var configuration = UIButton.Configuration.plain()
			configuration.title = key == "\t" ? "⇥" : key
			configuration.baseForegroundColor = color
			// Same text size as the suggestions, in narrow slots so all keys fit. Centered in the
			// bar, not at its top: taps aimed at glyphs on the top edge land in the app instead.
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = KeyboardFonts.bar.font(ofSize: 17)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.contentVerticalAlignment = .center
			button.addAction(UIAction { [weak self] _ in self?.debugLog("dev down \(key)") }, for: .touchDown)
			button.addAction(UIAction { [weak self] _ in self?.debugLog("dev cancel \(key)") }, for: .touchCancel)
			// Typed on any release, so a long press or a little drift still counts.
			button.addAction(UIAction { [weak self] _ in
				self?.debugLog("dev key \(key)")
				self?.perform(.character(key))
			}, for: [.touchUpInside, .touchUpOutside])
			row.addArrangedSubview(button)
		}
		suggestionBar.addArrangedSubview(row)
	}
	
	private static let placeholderSlotTag = 1
	
	private func placeholderSlot() -> UIView {
		let view = UIView()
		view.tag = Self.placeholderSlotTag
		view.isUserInteractionEnabled = false
		return view
	}
	
	/// Replaces the word before the caret, with no space after it. The bar stays up with
	/// the picked word highlighted, so tapping another option swaps it again.
	/// Tap feedback: the tapped word grows and fades while the bar fades in its new words.
	/// Notices ("Writer", "Nothing to undo", an emoji's name) in a capsule at the keyboard's very
	/// top, like iOS's "Copied" notice, so the bar keeps its suggestions. It lies over the bar on a
	/// translucent background color (the bar text's opposite), so it reads at any bar text size,
	/// dark or light, and touches pass through it.
	private lazy var noticeLabel: PaddedLabel = {
		let label = PaddedLabel()
		label.font = .systemFont(ofSize: 13, weight: .medium)
		label.layer.cornerCurve = .continuous
		label.clipsToBounds = true
		label.isUserInteractionEnabled = false
		label.alpha = 0
		return label
	}()

	/// Shows `text` for `noticeDuration`; with `untilReleased`, until `hideNotice()` (a bar emoji
	/// under the finger) and then for that long.
	private func showNotice(_ text: String, untilReleased: Bool = false) {
		if noticeLabel.superview == nil { view.addSubview(noticeLabel) }
		view.bringSubviewToFront(noticeLabel)
		noticeLabel.text = text
		noticeLabel.textColor = barTextColor
		noticeLabel.backgroundColor = theme.notice.map { UIColor(rgba: $0) }
			?? UIColor.systemBackground.resolvedColor(with: appearanceTraits).withAlphaComponent(0.85)
		let size = noticeLabel.sizeThatFits(CGSize(width: view.bounds.width - 16, height: 40))
		let width = min(size.width, view.bounds.width - 16)
		noticeLabel.frame = CGRect(x: (view.bounds.width - width) / 2, y: noticeTop, width: width, height: size.height)
		noticeLabel.layer.cornerRadius = size.height / 2
		noticeLabel.layer.removeAllAnimations()
		noticeLabel.alpha = 1
		if !untilReleased { hideNotice() }
	}

	/// Fades the notice out after `noticeDuration`.
	private func hideNotice() {
		guard noticeLabel.alpha > 0 else { return }
		UIView.animate(withDuration: 0.25, delay: Double(noticeDuration) / 1000) { self.noticeLabel.alpha = 0 }
	}

	/// Gboard's remove-suggestion dialog: covers the keyboard in the accent color and asks
	/// "Stop suggesting 'word'?" with Cancel and OK.
	private func showRemoveSuggestion(_ word: String) {
		let overlay = UIView(frame: view.bounds)
		overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		overlay.backgroundColor = UIColor(rgba: theme.accent ?? KeyboardTheme.defaultAccent).withAlphaComponent(0.97)
		let title = UILabel()
		title.text = "Stop suggesting '\(word)'?"
		title.font = .systemFont(ofSize: 21, weight: .semibold)
		let detail = UILabel()
		detail.text = "Delete it from blockedWords in the app to undo."
		detail.font = .systemFont(ofSize: 15)
		for label in [title, detail] {
			label.textColor = .white
			label.textAlignment = .center
			label.numberOfLines = 2
			label.adjustsFontSizeToFitWidth = true
			label.minimumScaleFactor = 0.6
		}
		func button(_ text: String, action: @escaping () -> Void) -> UIButton {
			var configuration = UIButton.Configuration.plain()
			configuration.title = text
			configuration.baseForegroundColor = .white
			configuration.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 24, bottom: 12, trailing: 24)
			configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
				var attributes = attributes
				attributes.font = .systemFont(ofSize: 16, weight: .semibold)
				return attributes
			}
			let button = UIButton(configuration: configuration)
			button.addAction(UIAction { [weak overlay] _ in
				overlay?.removeFromSuperview()
				action()
			}, for: .touchUpInside)
			return button
		}
		let buttons = UIStackView(arrangedSubviews: [button("CANCEL") {}, button("OK") { [weak self] in self?.removeSuggestion(word) }])
		buttons.distribution = .fillEqually
		let stack = UIStackView(arrangedSubviews: [title, detail, buttons])
		stack.axis = .vertical
		stack.spacing = 10
		stack.setCustomSpacing(36, after: detail)
		stack.translatesAutoresizingMaskIntoConstraints = false
		overlay.addSubview(stack)
		NSLayoutConstraint.activate([
			stack.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
			stack.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 24),
			stack.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -24),
		])
		view.addSubview(overlay)
		UIImpactFeedbackGenerator(style: .medium).impactOccurred()
	}
	
	/// Never suggests `word` again, and forgets it: learned and custom words, and pairs ending in it.
	private func removeSuggestion(_ word: String) {
		let lower = word.lowercased()
		guard learningLoaded else { return }
		debugLog("remove suggestion \(lower)")
		blockedWords.insert(lower)
		SharedSettings.blockedWords = blockedWords.sorted()
		learnedWords = learnedWords.filter { $0.key.lowercased() != lower }
		SharedSettings.learnedWords = learnedWords
		learnedPairs = learnedPairs.filter { $0.key.split(separator: " ").last?.lowercased() != lower }
		SharedSettings.learnedPairs = learnedPairs
		SharedSettings.customWords = SharedSettings.customWords.filter { $0.lowercased() != lower }
		customWords.remove(lower)
		currentWord.isEmpty ? showPredictions() : showTypingSuggestions()
	}
	
	private func pulse(_ button: UIView?) {
		guard let slot = button?.superview, let snapshot = slot.snapshotView(afterScreenUpdates: false) else { return }
		snapshot.frame = slot.convert(slot.bounds, to: view)
		snapshot.isUserInteractionEnabled = false
		view.addSubview(snapshot)
		suggestionBar.alpha = 0
		UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
			snapshot.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
			snapshot.alpha = 0
			self.suggestionBar.alpha = 1
		} completion: { _ in
			snapshot.removeFromSuperview()
		}
	}
	
	/// While its word is at the caret, an emoji replaces it ("idk" → 🤷‍♀️). After the word's
	/// space it goes in at the caret, so the word stays: "idk 🤷‍♀️ ".
	private func acceptEmoji(_ emoji: String) {
		let word = currentWord
		debugLog("accept emoji current=\(word)")
		pendingCorrection = nil
		history.begin(.other)
		if let typed = shownReplacements[emoji], beforeInput?.hasSuffix(typed) == true {
			// A text replacement's emoji takes its shortcut's place ("hu" → 🫂).
			for _ in typed { history.deleteBackward() }
			history.insert(emoji)
		} else if word.isEmpty {
			if needsSpace(after: beforeInput?.last) { history.insert(" ") }
			history.insert(emoji + " ")
		} else {
			for _ in word { history.deleteBackward() }
			history.insert(emoji)
		}
		lastPick = nil
		updateAutoShift()
		showPredictions()
	}
	
	private func acceptSuggestion(_ tapped: String) {
		debugLog("accept \(tapped) current=\(currentWord) predictions=\(barShowsPredictions) pick=\(lastPick?.word ?? "-")")
		// "typed" (straight quotes) keeps the word as typed and learns it, so it is not corrected again.
		let quotes = CharacterSet(charactersIn: "\"")
		let word = tapped.trimmingCharacters(in: quotes)
		if word != tapped { learnWord(word) }
		pendingCorrection = nil
		history.begin(.other)
		if barShowsPredictions {
			// A next-word prediction: add it as a new word, then predict the one after it.
			if needsSpace(after: beforeInput?.last) {
				history.insert(" ")
			}
			history.insert(word)
			learnPair(ending: word)
			lastPick = Pick(word: word, options: [])
			updateAutoShift()
			showPredictions(after: word)
			return
		}
		if let typed = shownReplacements.first(where: { $0.key.caseInsensitiveCompare(word) == .orderedSame })?.value,
			 typed != currentWord, beforeInput?.hasSuffix(typed) == true {
			// A symbol shortcut ("->") replaced by its phrase.
			for _ in typed { history.deleteBackward() }
			insertPhrase(word)
			lastPick = Pick(word: word, options: [])
			showSuggestions([])
			updateAutoShift()
			return
		}
		let previous = currentWord
		guard !previous.isEmpty else { return }
		if previous == word {
			// Tapping the word already in place confirms it: the bar moves on to the next word.
			lastPick = Pick(word: word, options: [])
			showPredictions(after: word)
			return
		}
		for _ in previous { history.deleteBackward() }
		if textReplacements.contains(where: { $0.phrase == word }) {
			// A text replacement's phrase, typed as is (closers added with auto-close).
			insertPhrase(word)
			lastPick = Pick(word: word, options: [])
			showSuggestions([])
			updateAutoShift()
			return
		}
		let replacement = previous.first?.isUppercase == true ? word.capitalizedFirst : word
		history.insert(replacement)
		if autoPair, replacement.hasSuffix("(") {
			// A completed call like "querySelector(" gets its ")" too, cursor inside.
			history.insert(")")
			history.move(by: -1)
		}
		if let glide = lastPick, !glide.options.isEmpty { learnCorrection(from: glide.word, to: replacement) }
		rememberBar(replacement, options: shownWords.map { $0 == tapped ? replacement : $0 })
		
		if devRow, replacement.last.map({ $0.isLetter || $0.isNumber }) == true {
			// Code mode has no next words: keep the options up with the new pick highlighted,
			// so tapping again swaps the word instead of typing a dev key.
			let options = shownSuggestions.map { $0 == word ? replacement : $0 }
			lastPick = Pick(word: replacement, options: options)
			showSuggestions(options, selected: replacement)
			return
		}
		// Any pick moves the bar on to the next word, like Gboard; no space is added.
		learnPair(ending: replacement)
		lastPick = Pick(word: replacement, options: [])
		updateAutoShift()
		showPredictions(after: replacement)
	}
	
	// MARK: - Space-bar cursor
	
	private func startCursor(_ id: ObjectIdentifier) {
		guard var active = activeTouches[id], active.mode == .tap else { return }
		active.task?.cancel()
		active.task = nil
		active.mode = .cursor
		active.cursorAnchor = active.path.last ?? .zero
		activeTouches[id] = active
		for keyView in keyViews { keyView.label.alpha = 0.25; keyView.icon.alpha = 0.25 }
		UIImpactFeedbackGenerator(style: .light).impactOccurred()
	}
	
	/// Moves the caret like a trackpad: sideways by characters, up and down by lines.
	/// Extensions only see the text, not its layout, so lines mean hard line breaks.
	private func moveCursor(_ active: inout ActiveTouch, to point: CGPoint) {
		while point.x - active.cursorAnchor.x >= Self.cursorColumnStep {
			active.cursorAnchor.x += Self.cursorColumnStep
			stepCharacter(forward: true)
		}
		while active.cursorAnchor.x - point.x >= Self.cursorColumnStep {
			active.cursorAnchor.x -= Self.cursorColumnStep
			stepCharacter(forward: false)
		}
		while point.y - active.cursorAnchor.y >= Self.cursorLineStep {
			active.cursorAnchor.y += Self.cursorLineStep
			stepLine(down: true)
		}
		while active.cursorAnchor.y - point.y >= Self.cursorLineStep {
			active.cursorAnchor.y -= Self.cursorLineStep
			stepLine(down: false)
		}
		// Holding at an edge keeps moving that way: space sits near the bottom, and lines
		// and words can be longer than the keyboard is wide.
		let edge: CursorEdge? =
		point.y >= rowsTop + KeyboardLayout.keysAreaHeight - Self.cursorEdgeZone ? .down
		: point.y <= keysTop + Self.cursorEdgeZone ? .up
		: point.x <= designMinX + 35 ? .left
		: point.x >= designMaxX - 35 ? .right
		: nil
		guard edge != active.cursorEdge else { return }
		active.cursorEdge = edge
		active.task?.cancel()
		active.task = edge.map { edge in
			Task { [weak self] in
				let interval: Duration = edge == .left || edge == .right ? .milliseconds(70) : .milliseconds(300)
				while !Task.isCancelled {
					try? await Task.sleep(for: interval)
					guard !Task.isCancelled, let self else { return }
					switch edge {
					case .up: stepLine(down: false)
					case .down: stepLine(down: true)
					case .left: stepCharacter(forward: false)
					case .right: stepCharacter(forward: true)
					}
				}
			}
		}
	}
	
	// Offsets are in UTF-16 units, so emoji move as one character.
	private func stepCharacter(forward: Bool) {
		let proxy = textDocumentProxy
		// Apps often give only the current paragraph, so at its edge the line break is not
		// visible; stepping 1 still crosses it (and does nothing at the document's ends).
		if forward {
			proxy.adjustTextPosition(byCharacterOffset: proxy.documentContextAfterInput?.first?.utf16.count ?? 1)
		} else {
			proxy.adjustTextPosition(byCharacterOffset: -(proxy.documentContextBeforeInput?.last?.utf16.count ?? 1))
		}
	}
	
	/// Keyboards see the text but not the app's layout, so a long line's wrapping is guessed:
	/// about this many characters per screen line, breaking after spaces like word wrap.
	private static let wrapWidth = 40
	
	/// Where each guessed screen line of `line` starts (character offsets; the first is 0).
	private static func wrapStarts(_ line: [Character]) -> [Int] {
		var starts = [0]
		var start = 0
		while line.count - start > wrapWidth {
			let window = line[start..<(start + wrapWidth)]
			let space = window.lastIndex(of: " ")
			start = space.map { $0 + 1 } ?? start + wrapWidth
			starts.append(start)
		}
		return starts
	}
	
	/// Moves the caret one screen line, keeping its column: within a wrapped line by the
	/// guessed wrapping, otherwise to the line above or below.
	private func stepLine(down: Bool) {
		let before = textDocumentProxy.documentContextBeforeInput ?? ""
		let after = textDocumentProxy.documentContextAfterInput ?? ""
		let head = Array(before.split(separator: "\n", omittingEmptySubsequences: false).last ?? "")
		let tail = Array(after.prefix { $0 != "\n" })
		let line = head + tail
		let caret = head.count
		let starts = Self.wrapStarts(line)
		let row = starts.lastIndex { $0 <= caret }!
		let column = caret - starts[row]
		let units = { (chars: ArraySlice<Character>) in String(chars).utf16.count }
		
		/// The offset in `line` for `column` on screen line `row`, staying on that row.
		func position(in line: [Character], row: Int, starts: [Int]) -> Int {
			let rowEnd = row + 1 < starts.count ? starts[row + 1] - 1 : line.count
			return min(starts[row] + column, rowEnd)
		}
		
		if down {
			if row + 1 < starts.count {
				let target = position(in: line, row: row + 1, starts: starts)
				textDocumentProxy.adjustTextPosition(byCharacterOffset: units(line[caret..<target]))
				return
			}
			guard after.count > tail.count else {
				// Apps often give only the current paragraph, hiding the line break: step past it,
				// then along the next line once the app shows it (nothing below: the step goes nowhere).
				let context = EditHistory.context(textDocumentProxy)
				textDocumentProxy.adjustTextPosition(byCharacterOffset: units(line[caret...]) + 1)
				EditHistory.whenContextChanges(from: context, proxy: { [unowned self] in textDocumentProxy }) { [weak self] in
					guard let self else { return }
					let next = Array((textDocumentProxy.documentContextAfterInput ?? "").prefix { $0 != "\n" })
					let target = position(in: next, row: 0, starts: Self.wrapStarts(next))
					if target > 0 { textDocumentProxy.adjustTextPosition(byCharacterOffset: units(next[..<target])) }
				}
				return
			}
			// First screen line of the next line.
			let next = Array(after.dropFirst(tail.count + 1).prefix { $0 != "\n" })
			let target = position(in: next, row: 0, starts: Self.wrapStarts(next))
			textDocumentProxy.adjustTextPosition(byCharacterOffset: units(line[caret...]) + 1 + units(next[..<target]))
		} else {
			if row > 0 {
				let target = position(in: line, row: row - 1, starts: starts)
				textDocumentProxy.adjustTextPosition(byCharacterOffset: -units(line[target..<caret]))
				return
			}
			guard before.count > head.count else { return }  // no line above
			// Last screen line of the previous line.
			let previous = Array(before.dropLast(head.count + 1).split(separator: "\n", omittingEmptySubsequences: false).last ?? "")
			let previousStarts = Self.wrapStarts(previous)
			let target = position(in: previous, row: previousStarts.count - 1, starts: previousStarts)
			textDocumentProxy.adjustTextPosition(byCharacterOffset: -(units(line[..<caret]) + 1 + units(previous[target...])))
		}
	}
	
	private func restoreLabelsIfIdle() {
		guard !activeTouches.values.contains(where: { $0.mode == .cursor }) else { return }
		for keyView in keyViews { keyView.label.alpha = 1; keyView.icon.alpha = 1 }
	}
}

// MARK: - Views

/// Sends every touch on the key area to the controller, so taps, glides
/// and the space-bar cursor share one tracker.
final class TouchSurface: UIView {
	enum Phase { case began, moved, ended, cancelled }
	var onTouches: ((Phase, Set<UITouch>, UIEvent?) -> Void)?
	
	override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { onTouches?(.began, touches, event) }
	override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { onTouches?(.moved, touches, event) }
	override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
		onTouches?(.ended, touches, event)
		super.touchesEnded(touches, with: event)
	}
	override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
		onTouches?(.cancelled, touches, event)
		super.touchesCancelled(touches, with: event)
	}
}

/// The keyboard's root view. A self-sizing input view gets its height from its intrinsic
/// content size; a plain height constraint loses to the system's encapsulated height.
final class SizingInputView: UIInputView {
	var preferredHeight: CGFloat = 271 {
		didSet { if preferredHeight != oldValue { invalidateIntrinsicContentSize() } }
	}
	
	override var intrinsicContentSize: CGSize {
		CGSize(width: UIView.noIntrinsicMetric, height: preferredHeight)
	}
	
	/// TEMP debug: every hit test iOS asks of the keyboard, before any gesture sees the touch.
	var onHitTest: ((CGPoint, UIEvent?) -> Void)?
	private var lastHitEvent: TimeInterval = -1
	
	override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
		if let event, event.timestamp != lastHitEvent {
			lastHitEvent = event.timestamp
			onHitTest?(point, event)
		}
		return super.hitTest(point, with: event)
	}
}

/// One key: glass, or a solid fill in the flat style. Touches are handled by `TouchSurface`,
/// so the key only draws.
final class KeyView: UIVisualEffectView {
	let label = UILabel()
	let icon = UIImageView()
	private let hintLabel = UILabel()
	private let fill = UIView()
	private let highlight = UIView()
	
	var isPressed = false {
		didSet { highlight.alpha = isPressed ? 1 : 0 }
	}
	
	init() {
		super.init(effect: UIGlassEffect())
		isUserInteractionEnabled = false
		highlight.backgroundColor = UIColor.label.withAlphaComponent(0.18)
		highlight.alpha = 0
		label.textAlignment = .center
		// Narrow keys (the side panels in portrait) shrink their text and icons to fit, centered.
		label.adjustsFontSizeToFitWidth = true
		label.minimumScaleFactor = 0.4
		icon.contentMode = .center
		for subview in [fill, highlight, label, icon] {
			subview.frame = contentView.bounds
			subview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
			contentView.addSubview(subview)
		}
		hintLabel.textAlignment = .right
		hintLabel.alpha = 0.55
		hintLabel.frame = contentView.bounds.insetBy(dx: 4, dy: 2)
		hintLabel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		hintLabel.numberOfLines = 1
		contentView.addSubview(hintLabel)
	}
	
	required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
	
	func configure(style: KeyboardTheme.GlassStyle, tint: UIColor?, flatColor: UIColor, labelColor: UIColor,
								 border: UIColor?, borderWidth: Double) {
		// A new glass effect makes the key redraw its glass; switching pages reconfigures every
		// key, and new effects on all of them held up drawing the 123 page. Only on a change.
		if glassStyle != style || glassTint != tint {
			effect = Self.effect(style, tint: tint)
			glassStyle = style
			glassTint = tint
		}
		fill.isHidden = style != .flat
		fill.backgroundColor = flatColor
		// Borders are a flat-style option; the fill only shows in flat, so it carries them.
		fill.layer.borderColor = border?.cgColor
		fill.layer.borderWidth = border == nil ? 0 : borderWidth
		label.textColor = labelColor
		icon.tintColor = labelColor
		hintLabel.textColor = labelColor
	}
	
	override func layoutSubviews() {
		super.layoutSubviews()
		let inner = contentView.bounds.insetBy(dx: 3, dy: 3)
		label.frame = inner.offsetBy(dx: 0, dy: -textRaise)
		icon.frame = inner
		let fits = (icon.image?.size).map { $0.width <= inner.width && $0.height <= inner.height } ?? true
		icon.contentMode = fits ? .center : .scaleAspectFit
		// Stacked text: one character per line when the row is too narrow for it.
		if let (text, size) = stackedText {
			let font = KeyboardFonts.keys.font(ofSize: size)
			if (text as NSString).size(withAttributes: [.font: font]).width > inner.width {
				let lines = text.map(String.init)
				label.text = lines.joined(separator: "\n")
				label.numberOfLines = 0
				label.font = KeyboardFonts.keys.font(ofSize: min(size, inner.height / (CGFloat(lines.count) * 1.25 * KeyboardFonts.keys.scale)))
			} else {
				label.text = text
				label.numberOfLines = 1
				label.font = font
			}
		}
	}
	
	/// The glass in use, so `configure` keeps it when unchanged.
	private var glassStyle: KeyboardTheme.GlassStyle?
	private var glassTint: UIColor?
	
	/// Text `show(text:size:stacked:)` may stack, laid out in `layoutSubviews`.
	private var stackedText: (String, CGFloat)?
	/// Points the text sits above center, for glyphs that look low (⚧).
	private var textRaise: CGFloat = 0
	
	/// Small top-right character, e.g. the digit a held top-row letter types.
	func setHint(_ hint: String?) {
		hintLabel.font = KeyboardFonts.keys.font(ofSize: 10, weight: .medium)
		hintLabel.text = hint
		hintLabel.sizeToFit()
		hintLabel.frame = CGRect(x: contentView.bounds.width - hintLabel.bounds.width - 5, y: 3,
														 width: hintLabel.bounds.width, height: hintLabel.bounds.height)
		hintLabel.autoresizingMask = [.flexibleLeftMargin, .flexibleBottomMargin]
	}
	
	/// Glass for the glass styles, none for flat.
	static func effect(_ style: KeyboardTheme.GlassStyle, tint: UIColor?) -> UIVisualEffect? {
		guard style != .flat else { return nil }
		let glass = UIGlassEffect(style: style == .clear ? .clear : .regular)
		glass.tintColor = tint
		return glass
	}
	
	func setCornerRadius(_ radius: CGFloat) {
		cornerConfiguration = .corners(radius: .fixed(radius))
		for view in [fill, highlight] {
			view.layer.cornerRadius = radius
			view.layer.cornerCurve = .continuous
		}
	}
	
	/// `stacked`: a key too narrow for the text shows it one character per line (𝙰 𝓑 𝑪).
	/// `raise`: points to lift the text above center.
	func show(text: String, size: CGFloat, stacked: Bool = false, raise: CGFloat = 0) {
		stackedText = stacked ? (text, size) : nil
		textRaise = raise
		label.text = text
		label.numberOfLines = 1
		label.font = KeyboardFonts.keys.font(ofSize: size)
		icon.image = nil
		// A reused key view keeps its frame, so lay out again for the new content.
		setNeedsLayout()
	}
	
	func show(symbol: String) {
		stackedText = nil
		textRaise = 0
		label.text = nil
		icon.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 19))
		// The icon's fit (centered or scaled down) depends on the image: lay out again, or a key
		// view reused on another page keeps the last image's fit.
		setNeedsLayout()
	}
}

/// Glass bubble with the pressed character, drawn above the key like the stock keyboard.
/// Keyboards cannot draw above their own bounds, so it is clamped inside the view.
final class KeyPopupView: UIVisualEffectView {
	private let label = UILabel()
	
	init() {
		super.init(effect: UIGlassEffect())
		isUserInteractionEnabled = false
		label.textAlignment = .center
		label.font = KeyboardFonts.keys.font(ofSize: 34)
		label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		contentView.addSubview(label)
		cornerConfiguration = .corners(radius: .fixed(12))
		contentView.layer.cornerRadius = 12
		contentView.layer.cornerCurve = .continuous
	}
	
	required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
	
	func configure(style: KeyboardTheme.GlassStyle, tint: UIColor?, flatColor: UIColor, labelColor: UIColor) {
		effect = KeyView.effect(style, tint: tint)
		contentView.backgroundColor = style == .flat ? flatColor : nil
		label.textColor = labelColor
	}
	
	func show(_ text: String, above key: CGRect, in bounds: CGRect) {
		let size = CGSize(width: key.width + 16, height: key.height * 1.15)
		var frame = CGRect(x: key.midX - size.width / 2, y: key.minY - size.height - 4,
											 width: size.width, height: size.height)
		frame.origin.x = min(max(frame.minX, 2), bounds.maxX - size.width - 2)
		frame.origin.y = max(frame.minY, 0)
		self.frame = frame
		label.frame = bounds.isEmpty ? .zero : self.bounds
		label.text = text
		isHidden = false
	}
}

/// Draws the glide path as a line whose tail thins and fades, like Gboard.
final class GlideTrailView: UIView {
	var color: UIColor = .systemBlue
	private static let lifetime: CFTimeInterval = 0.3
	var width: CGFloat = 7
	private var points: [(point: CGPoint, time: CFTimeInterval)] = []
	private var displayLink: CADisplayLink?
	private var isTracking = false
	
	override init(frame: CGRect) {
		super.init(frame: frame)
		isUserInteractionEnabled = false
		isOpaque = false
		backgroundColor = .clear
	}
	
	required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
	
	func begin(_ initial: [CGPoint]) {
		let now = CACurrentMediaTime()
		points = initial.map { ($0, now) }
		isTracking = true
		if displayLink == nil {
			let link = CADisplayLink(target: self, selector: #selector(tick))
			link.add(to: .main, forMode: .common)
			displayLink = link
		}
	}
	
	func add(_ point: CGPoint) {
		points.append((point, CACurrentMediaTime()))
	}
	
	/// Stops adding points; the rest fades out.
	func end() {
		isTracking = false
	}
	
	@objc private func tick() {
		let now = CACurrentMediaTime()
		// Keep the newest point while tracking so a still finger still shows a dot.
		// Read before removeAll: touching `points` inside its closure is an exclusivity violation.
		let newest = points.last?.time
		let keepNewest = isTracking
		points.removeAll { now - $0.time > Self.lifetime && !(keepNewest && $0.time == newest) }
		if points.isEmpty && !isTracking {
			displayLink?.invalidate()
			displayLink = nil
		}
		setNeedsDisplay()
	}
	
	override func draw(_ rect: CGRect) {
		guard points.count > 1, let context = UIGraphicsGetCurrentContext() else { return }
		let now = CACurrentMediaTime()
		context.setLineCap(.round)
		for i in 1..<points.count {
			let life = max(0, 1 - (now - points[i].time) / Self.lifetime)
			context.setStrokeColor(color.withAlphaComponent(0.85 * life).cgColor)
			context.setLineWidth(width * (0.3 + 0.7 * life))
			context.move(to: points[i - 1].point)
			context.addLine(to: points[i].point)
			context.strokePath()
		}
	}
}

/// The popup shown while a key with alternates is held. The finger picks a cell; release types it.
final class AlternatesView: UIVisualEffectView {
	/// Margin around the cells, in design px, like the stock keyboard's pad.
	static let padding: CGFloat = 12
	private var labels: [UILabel] = []
	private var designFrames: [CGRect] = []
	private var options: [String] = []
	private var accent: UIColor = .tintColor
	private var selectedIndex: Int?
	private var labelColor: UIColor = .label
	private let haptic = UIImpactFeedbackGenerator(style: .light)
	var selected: String? { selectedIndex.map { options[$0] } }
	
	init() {
		super.init(effect: UIBlurEffect(style: .systemChromeMaterial))
		isUserInteractionEnabled = false
		cornerConfiguration = .corners(radius: .fixed(18))
		clipsToBounds = true
	}
	
	required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
	
	/// A solid background from the theme, or the system material when `nil`.
	func setBackground(_ color: UIColor?, labelColor: UIColor) {
		effect = color == nil ? UIBlurEffect(style: .systemChromeMaterial) : nil
		contentView.backgroundColor = color
		self.labelColor = labelColor
	}
	
	/// `frames` are in design space; `toView` converts them to points. Labels use the system
	/// label color on the material, or the theme's label color on a theme popup color.
	func show(_ options: [String], frames: [CGRect], toView: (CGRect) -> CGRect, accent: UIColor) {
		self.options = options
		self.accent = accent
		selectedIndex = nil
		designFrames = frames
		labels.forEach { $0.removeFromSuperview() }
		let bounds = frames.reduce(frames[0]) { $0.union($1) }.insetBy(dx: -Self.padding, dy: -Self.padding)
		frame = toView(bounds)
		labels = zip(options, frames).map { option, cell in
			let label = UILabel()
			label.text = option
			label.textAlignment = .center
			label.font = KeyboardFonts.keys.font(ofSize: 26)
			label.textColor = labelColor
			let cellFrame = toView(cell)
			label.frame = cellFrame.offsetBy(dx: -frame.minX, dy: -frame.minY).insetBy(dx: 4, dy: 6)
			label.adjustsFontSizeToFitWidth = true
			label.layer.cornerRadius = 12
			label.layer.cornerCurve = .continuous
			label.clipsToBounds = true
			contentView.addSubview(label)
			return label
		}
		isHidden = false
	}
	
	func select(nearest point: CGPoint) {
		guard let index = designFrames.indices.min(by: {
			hypot(designFrames[$0].midX - point.x, designFrames[$0].midY - point.y)
			< hypot(designFrames[$1].midX - point.x, designFrames[$1].midY - point.y)
		}) else { return }
		select(index: index)
	}
	
	/// A tick for each new cell the finger reaches; the opening already gave one.
	func select(index: Int) {
		guard options.indices.contains(index), index != selectedIndex else { return }
		if selectedIndex != nil { haptic.impactOccurred() }
		selectedIndex = index
		for (i, label) in labels.enumerated() {
			label.backgroundColor = i == index ? accent : .clear
			label.textColor = i == index ? .white : labelColor
		}
	}
}

extension String {
	/// Only emoji, like a text replacement that types 🫂.
	var isEmoji: Bool {
		!isEmpty && allSatisfy { character in
			let scalars = character.unicodeScalars
			return scalars.contains { $0.properties.isEmojiPresentation }
			|| (scalars.count > 1 && scalars.first!.properties.isEmoji)
		}
	}
}

extension StringProtocol {
	/// Starts with http:// or https://, or is an email address ("name@host.tld"): these keep
	/// their own case at a sentence start or in caps lock.
	var isWebAddress: Bool {
		let lower = lowercased()
		if let at = lower.firstIndex(of: "@"), at != lower.startIndex, lower[at...].contains("."),
			 !lower.contains(where: \.isWhitespace) { return true }
		return lower.hasPrefix("http://") || lower.hasPrefix("https://")
	}
	
	/// The first letter uppercased, for sentence starts and a typed capital. Web addresses stay as they are.
	var capitalizedFirst: String {
		isWebAddress ? String(self) : prefix(1).uppercased() + dropFirst()
	}
}

private extension UIColor {
	convenience init(rgba: KeyboardTheme.RGBA) {
		self.init(red: rgba.red, green: rgba.green, blue: rgba.blue, alpha: rgba.alpha)
	}
}

/// Emoji search results in a sideways-scrolling row. The keyboard's touch surface drives it
/// (see handleBarTouch), and the edges fade where more results are hidden.
final class EmojiResultsRow: UIView {
	private let scrollView = UIScrollView()
	private let stack = UIStackView()
	private let fade = CAGradientLayer()
	/// Each item's width, or nil for items at their own width with `spacing` between (names).
	private let itemWidth: CGFloat?
	/// The item to start scrolled to, for items at their own width (whose places aren't known
	/// until layout).
	var startItem: Int?
	/// The scroll position: set before layout to start there; reported as it changes.
	var offset: CGFloat = 0
	var onScroll: ((CGFloat) -> Void)?
	/// Whether items are hidden past the left and right edges, after every layout and scroll.
	var onEdges: ((Bool, Bool) -> Void)?
	
	init(buttons: [UIButton], itemWidth: CGFloat? = 40, spacing: CGFloat = 0) {
		self.itemWidth = itemWidth
		super.init(frame: .zero)
		stack.spacing = spacing
		clipsToBounds = true
		scrollView.isScrollEnabled = false
		scrollView.clipsToBounds = true
		// iOS's soft edge blur covered the whole short row; our own fade shows what's hidden.
		for effect in [scrollView.topEdgeEffect, scrollView.bottomEdgeEffect, scrollView.leftEdgeEffect, scrollView.rightEdgeEffect] {
			effect.isHidden = true
		}
		stack.distribution = itemWidth == nil ? .fill : .fillEqually
		buttons.forEach(stack.addArrangedSubview)
		scrollView.addSubview(stack)
		addSubview(scrollView)
		fade.startPoint = CGPoint(x: 0, y: 0.5)
		fade.endPoint = CGPoint(x: 1, y: 0.5)
		layer.mask = fade
	}
	
	required init?(coder: NSCoder) { fatalError() }
	
	override func layoutSubviews() {
		super.layoutSubviews()
		scrollView.frame = bounds
		let width = itemWidth.map { CGFloat(stack.arrangedSubviews.count) * $0 }
		?? stack.systemLayoutSizeFitting(CGSize(width: UIView.layoutFittingCompressedSize.width, height: bounds.height)).width
		stack.frame = CGRect(x: 0, y: 0, width: width, height: bounds.height)
		scrollView.contentSize = stack.frame.size
		if let startItem, stack.arrangedSubviews.indices.contains(startItem), bounds.width > 0 {
			stack.layoutIfNeeded()
			// The item a little in from the left edge, so the one before it peeks in.
			offset = max(0, stack.arrangedSubviews[startItem].frame.minX - 24)
			self.startItem = nil
		}
		scrollView.contentOffset.x = offset
		scroll(by: 0)
	}
	
	private var coastLink: CADisplayLink?
	private var coastVelocity: CGFloat = 0
	
	/// Keeps scrolling at `velocity` (points per second), slowing like UIScrollView's normal
	/// deceleration, until it stops or hits an end.
	func coast(velocity: CGFloat) {
		stopCoasting()
		guard abs(velocity) > 60 else { return }
		coastVelocity = velocity
		let link = CADisplayLink(target: self, selector: #selector(coastStep))
		link.add(to: .main, forMode: .common)
		coastLink = link
	}
	
	func stopCoasting() {
		coastLink?.invalidate()
		coastLink = nil
	}
	
	@objc private func coastStep(_ link: CADisplayLink) {
		let dt = CGFloat(link.targetTimestamp - link.timestamp)
		let before = scrollView.contentOffset.x
		scroll(by: coastVelocity * dt)
		coastVelocity *= pow(0.998, dt * 1000)
		if abs(coastVelocity) < 20 || scrollView.contentOffset.x == before { stopCoasting() }
	}
	
	override func removeFromSuperview() {
		stopCoasting()
		super.removeFromSuperview()
	}
	
	override func willMove(toWindow newWindow: UIWindow?) {
		if newWindow == nil { stopCoasting() }
	}
	
	func scroll(by dx: CGFloat) {
		let maxX = max(0, scrollView.contentSize.width - bounds.width)
		scrollView.contentOffset.x = min(max(0, scrollView.contentOffset.x + dx), maxX)
		if scrollView.contentOffset.x != offset {
			offset = scrollView.contentOffset.x
			onScroll?(offset)
		}
		let left = scrollView.contentOffset.x > 0.5
		let right = scrollView.contentOffset.x < maxX - 0.5
		onEdges?(left, right)
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		fade.frame = bounds
		fade.colors = [left ? UIColor.clear : .black, UIColor.black, .black, right ? .clear : .black].map(\.cgColor)
		fade.locations = [0, 0.15, 0.82, 1]
		CATransaction.commit()
	}
}

/// A line that fades in at one end and out at the other (left to right, or top to bottom when
/// `vertical`): opacity 0, 80, 80, 80, 0% at evenly spaced stops.
final class FadedLine: UIView {
	private let fade = CAGradientLayer()

	init(vertical: Bool = false) {
		super.init(frame: .zero)
		fade.startPoint = vertical ? CGPoint(x: 0.5, y: 0) : CGPoint(x: 0, y: 0.5)
		fade.endPoint = vertical ? CGPoint(x: 0.5, y: 1) : CGPoint(x: 1, y: 0.5)
		let middle = UIColor.black.withAlphaComponent(0.8)
		fade.colors = [UIColor.clear, middle, middle, middle, .clear].map(\.cgColor)
		layer.mask = fade
	}

	required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

	override func layoutSubviews() {
		super.layoutSubviews()
		fade.frame = bounds
	}
}

/// A suggestion bar word; `removableWord` is set when holding it may remove it from suggestions.
final class SuggestionButton: UIButton {
	var removableWord: String?
}

/// The fonts in use (`KeyFontChoice`, set in `reloadSettings`), read by the key views and the bar.
enum KeyboardFonts {
	static var keys = KeyFontChoice.default
	static var bar = KeyFontChoice.default
}

/// A label with room around its text, for the emoji name capsule.
final class PaddedLabel: UILabel {
	private let insets = UIEdgeInsets(top: 2, left: 10, bottom: 3, right: 10)

	override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: insets)) }

	override func sizeThatFits(_ size: CGSize) -> CGSize {
		let fit = super.sizeThatFits(CGSize(width: size.width - insets.left - insets.right, height: size.height))
		return CGSize(width: fit.width + insets.left + insets.right, height: fit.height + insets.top + insets.bottom)
	}
}
