//
//  EmojiPage.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The keyboard's own emoji page, since keyboards can't open the Emoji keyboard:
//  a sideways-scrolling grid with recents, and category buttons along the bottom row.
//  The same page shows symbols (Greek, gender and planets, arrows, lines and boxes…) as text.
//

import UIKit

/// The emoji in emoji.txt (made by make-emoji-list.swift from Unicode's emoji-test.txt).
enum EmojiCatalog {
	struct Emoji {
		/// Without a skin tone; `tonable` ones take the chosen tone.
		let text: String
		let tonable: Bool
		/// Unicode's short name, for search ("woman shrugging").
		let name: String
		/// The words of Unicode's (CLDR) keywords for it, for search and suggestions
		/// (😂: laugh, lol, haha…).
		var keywords: [String] = []
		
		func toned(_ tone: Int) -> String { tonable ? EmojiWords.toned(text, tone) : text }
	}
	
	struct Category {
		let name: String
		/// SF Symbol for the category button.
		let symbol: String
		let emoji: [Emoji]
	}
	
	private static let symbols = [
		"Smileys & Emotion": "face.smiling", "People & Body": "hand.raised", "Animals & Nature": "pawprint",
		"Food & Drink": "fork.knife", "Travel & Places": "car", "Activities": "basketball",
		"Objects": "lightbulb", "Symbols": "heart", "Flags": "flag",
	]
	
	static let categories: [Category] = {
		guard let url = Bundle(for: EmojiPageView.self).url(forResource: "emoji", withExtension: "txt"),
					let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
		var categories: [Category] = []
		var name = ""
		var emoji: [Emoji] = []
		func close() {
			if !emoji.isEmpty { categories.append(Category(name: name, symbol: symbols[name] ?? "circle", emoji: emoji)) }
		}
		for line in text.split(separator: "\n") {
			if line.hasPrefix("# ") {
				close()
				name = String(line.dropFirst(2))
				emoji = []
				continue
			}
			// Emoji, name, then keywords ("a | b") if any.
			let parts = line.split(separator: "\t")
			guard parts.count >= 2 else { continue }
			let tonable = parts[0].hasSuffix("~")
			let keywords = parts.count > 2 ? parts[2].lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init) : []
			emoji.append(Emoji(text: String(tonable ? parts[0].dropLast() : parts[0]), tonable: tonable,
												 name: parts[1].lowercased(), keywords: Array(Set(keywords)).sorted()))
		}
		close()
		return categories
	}()
	
	/// Emoji named by a word: every emoji whose Unicode name or keywords have the word ("train"
	/// → 🚆 🚄 🚅, "laugh" → 😂), most fitting first: the name that is just the word, then names
	/// with it (shorter first), then keywords. The suggestion bar's fallback after the
	/// hand-picked words, like the stock keyboard's.
	static func emoji(namedBy word: String) -> [Emoji] { byNameWord[word] ?? [] }

	/// Unicode's name for an emoji, with its skin tone if it has one ("woman singer: medium-light
	/// skin tone"). Nil for text that isn't an emoji in the catalog.
	static func name(of text: String) -> String? {
		let tones = ["light", "medium-light", "medium", "medium-dark", "dark"]
		var tone: String?
		var plain = String.UnicodeScalarView()
		for scalar in text.unicodeScalars {
			if (0x1F3FB...0x1F3FF).contains(scalar.value) { tone = tones[Int(scalar.value - 0x1F3FB)]; continue }
			if scalar != "\u{FE0F}" { plain.append(scalar) }
		}
		guard let name = byText[String(plain)] else { return nil }
		return tone.map { "\(name): \($0) skin tone" } ?? name
	}

	/// Names by emoji text without variation selectors, so toned forms (which drop them) match.
	private static let byText: [String: String] = {
		var names: [String: String] = [:]
		for emoji in categories.flatMap(\.emoji) {
			names[String(String.UnicodeScalarView(emoji.text.unicodeScalars.filter { $0 != "\u{FE0F}" }))] = emoji.name
		}
		return names
	}()

	/// Words too common in names to pick an emoji ("face with tears of joy").
	private static let vagueNameWords: Set<String> = ["with", "and", "the", "face", "button", "sign", "symbol",
		"mark", "light", "medium", "dark", "skin", "tone", "person", "man", "woman", "flag", "black", "white",
		"small", "large", "big", "old", "new", "open", "closed", "two", "one", "three", "left", "right", "down", "up"]

	private static let byNameWord: [String: [Emoji]] = {
		// Tier 0: the name is the word; 1: the name has it; 2: only a keyword has it.
		var index: [String: [(emoji: Emoji, tier: Int, length: Int)]] = [:]
		for emoji in categories.flatMap(\.emoji) {
			let words = emoji.name.split { !$0.isLetter }.map(String.init)
			for word in Set(words + emoji.keywords) where word.count >= 3 && !vagueNameWords.contains(word) {
				let tier = words == [word] ? 0 : words.contains(word) ? 1 : 2
				index[word, default: []].append((emoji, tier, words.count))
			}
		}
		// Stable: ties keep the catalog's order, which puts the commonest first.
		return index.mapValues { list in
			list.enumerated().sorted { a, b in
				(a.element.tier, a.element.length, a.offset) < (b.element.tier, b.element.length, b.offset)
			}.map(\.element.emoji)
		}
	}()

	/// Emoji for a search: the suggestion words' emoji for the whole query first, then every
	/// emoji whose name or keywords have a word starting with each query word ("sh wo" finds
	/// 🤷‍♀️). After those come names that only contain a query word of 3+ letters inside a
	/// longer one, so "ball" also finds basketball and volleyball.
	/// `in` searches other categories (the symbols) by name only.
	static func search(_ query: String, tone: Int, in searched: [Category]? = nil) -> [String] {
		let words = query.lowercased().split(whereSeparator: \.isWhitespace)
		guard !words.isEmpty else { return [] }
		var results = searched == nil ? EmojiWords.emoji(for: query.trimmingCharacters(in: .whitespaces), tone: tone) : []
		var inside: [String] = []
		var seen = Set(results)
		for category in searched ?? categories {
			for emoji in category.emoji {
				let nameWords = emoji.name.split { !$0.isLetter && !$0.isNumber } + emoji.keywords.map { Substring($0) }
				var prefixOnly = true
				var matches = true
				for word in words {
					if nameWords.contains(where: { $0.hasPrefix(word) }) { continue }
					if word.count >= 3, nameWords.contains(where: { $0.contains(word) }) {
						prefixOnly = false
					} else {
						matches = false
						break
					}
				}
				guard matches else { continue }
				let text = emoji.toned(tone)
				guard seen.insert(text).inserted else { continue }
				if prefixOnly { results.append(text) } else { inside.append(text) }
			}
		}
		return results + inside
	}
}

/// Symbols for the symbols page: Unicode blocks, named by Unicode for search. Ones that also
/// have an emoji form get U+FE0E so they show as text (⚧︎ ♀︎ ♂︎, not ⚧️).
enum SymbolCatalog {
	private static let blocks: [(name: String, symbol: String, ranges: [ClosedRange<UInt32>])] = [
		("Gender & Planets", "moon.stars", [0x2640...0x2642, 0x26A2...0x26A9, 0x2609...0x2609, 0x263D...0x263F,
																				0x2643...0x2647, 0x2648...0x2653, 0x26B3...0x26BC, 0x2BD3...0x2BDA]),
		("Greek", "function", [0x0391...0x03A9, 0x03B1...0x03C9, 0x03D0...0x03D6, 0x03DA...0x03E1, 0x03F0...0x03F6]),
		("Arrows", "arrow.right", [0x2190...0x21FF, 0x27F0...0x27FF, 0x2900...0x297F, 0x2B00...0x2B11]),
		("Lines & Boxes", "square.grid.3x3", [0x2500...0x257F, 0x2580...0x259F]),
		("Shapes", "triangle", [0x25A0...0x25FF, 0x2B12...0x2B2F]),
		("Math", "plus.forwardslash.minus", [0x2200...0x22FF, 0x00B1...0x00B1, 0x00D7...0x00D7, 0x00F7...0x00F7]),
		("Punctuation", "textformat", [0x2010...0x205E, 0x00A1...0x00BF]),
		("Super & Subscripts", "textformat.superscript", [0x2070...0x209C, 0x00B2...0x00B3, 0x00B9...0x00B9]),
		("Currency", "dollarsign", [0x20A0...0x20C0]),
		("Letterlike", "textformat.alt", [0x2100...0x214F, 0x2150...0x218B]),
		("Technical", "command", [0x2300...0x23FF]),
		("Misc Symbols", "star", [0x2600...0x26FF]),
		("Dingbats", "scissors", [0x2700...0x27BF]),
		("Braille", "circle.grid.3x3", [0x2800...0x28FF]),
	]

	static let categories: [EmojiCatalog.Category] = blocks.map { block in
		var seen: Set<UInt32> = []
		var symbols: [EmojiCatalog.Emoji] = []
		for range in block.ranges {
			for value in range where seen.insert(value).inserted {
				guard let scalar = Unicode.Scalar(value), let name = scalar.properties.name,
							scalar.properties.generalCategory != .unassigned, !scalar.properties.isWhitespace else { continue }
				let text = String(Character(scalar)) + (scalar.properties.isEmoji ? "\u{FE0E}" : "")
				symbols.append(EmojiCatalog.Emoji(text: text, tonable: false, name: name.lowercased()))
			}
		}
		return EmojiCatalog.Category(name: block.name, symbol: block.symbol, emoji: symbols)
	}
}

final class EmojiPageView: UIView, UICollectionViewDataSource, UICollectionViewDelegate {
	/// Called with the emoji to type, already in the chosen skin tone.
	var onPick: ((String) -> Void)?
	var skinTone = 0 { didSet { if skinTone != oldValue { grid.reloadData() } } }
	/// Most recent first. Shown as the first section, behind the clock button.
	var recents: [String] = [] { didSet { if recents != oldValue { grid.reloadSections([0]) } } }
	var labelColor: UIColor = .label { didSet { updateCategoryButtons() } }
	/// What the page shows: the emoji, or the symbols. Recents belong to each. Empty until the
	/// keyboard sets it after its first render (reading emoji.txt would slow the launch).
	var categories: [EmojiCatalog.Category] = [] {
		didSet { makeCategoryButtons(); grid.reloadData() }
	}
	/// The strip's last button: emoji page ↔ symbols page.
	var onSwitch: (() -> Void)?
	/// The grid's frame, and the category buttons' strip (between ABC and ⌫), in this view.
	var gridFrame: CGRect = .zero { didSet { setNeedsLayout() } }
	var categoryFrame: CGRect = .zero { didSet { setNeedsLayout() } }

	private static let rows = 5
	private let layout = EmojiFlowLayout()
	private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
	private let categoryBar = UIStackView()
	/// Hairline between the search field and the grid, like the keyboard's top and bottom lines.
	private let separator = UIView()
	private var currentSection = 1

	override init(frame: CGRect) {
		super.init(frame: frame)
		grid.dataSource = self
		grid.delegate = self
		grid.showsHorizontalScrollIndicator = false
		// Never fully clear: iOS drops still taps where a keyboard draws nothing.
		grid.backgroundColor = UIColor.black.withAlphaComponent(0.01)
		grid.register(EmojiCell.self, forCellWithReuseIdentifier: "emoji")
		// No soft edge fades: the top one dimmed the first row of emoji.
		for effect in [grid.topEdgeEffect, grid.bottomEdgeEffect, grid.leftEdgeEffect, grid.rightEdgeEffect] {
			effect.isHidden = true
		}
		addSubview(grid)
		separator.backgroundColor = UIColor.label.withAlphaComponent(0.22)
		separator.isUserInteractionEnabled = false
		addSubview(separator)
		categoryBar.distribution = .fillEqually
		categoryBar.backgroundColor = UIColor.black.withAlphaComponent(0.01)
		addSubview(categoryBar)
		makeCategoryButtons()
	}
	
	private func makeCategoryButtons() {
		categoryBar.arrangedSubviews.forEach { $0.removeFromSuperview() }
		// The symbols' many blocks are named in the bar instead: the strip keeps recents only.
		let symbolsShown = categories.first?.name != EmojiCatalog.categories.first?.name
		let symbols = ["clock"] + (symbolsShown ? [] : categories.map(\.symbol))
		for (section, symbol) in symbols.enumerated() {
			let button = UIButton(type: .system)
			button.setImage(UIImage(systemName: symbol), for: .normal)
			button.addAction(UIAction { [weak self] _ in self?.scroll(to: section) }, for: .touchUpInside)
			categoryBar.addArrangedSubview(button)
		}
		let switchButton = UIButton(type: .system)
		switchButton.setImage(UIImage(systemName: symbolsShown ? "face.smiling" : "x.squareroot"), for: .normal)
		switchButton.addAction(UIAction { [weak self] _ in self?.onSwitch?() }, for: .touchUpInside)
		categoryBar.addArrangedSubview(switchButton)
		updateCategoryButtons()
	}

	required init?(coder: NSCoder) { fatalError() }

	/// Only the grid and the category strip take touches; the keys around them stay usable.
	override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
		gridFrame.contains(point) || categoryFrame.contains(point)
	}

	override func layoutSubviews() {
		super.layoutSubviews()
		let sizeChanged = grid.frame.size != gridFrame.size
		grid.frame = gridFrame
		categoryBar.frame = categoryFrame
		let pixel = 1 / max(traitCollection.displayScale, 1)
		separator.frame = CGRect(x: bounds.width * 0.1, y: gridFrame.minY - pixel, width: bounds.width * 0.8, height: pixel)
		if sizeChanged { layout.invalidateLayout() }
	}

	/// Shows the first category with emoji: recents if there are any.
	func showStart() {
		scroll(to: recents.isEmpty ? 1 : 0, animated: false)
	}

	/// Scrolls to a category (0 is the first after recents).
	func scroll(toCategory index: Int) { scroll(to: index + 1) }
	
	private func scroll(to section: Int, animated: Bool = true) {
		currentSection = section
		updateCategoryButtons()
		guard grid.numberOfItems(inSection: section) > 0 else { return }
		grid.layoutIfNeeded()
		if let x = grid.layoutAttributesForItem(at: IndexPath(item: 0, section: section))?.frame.minX {
			let maxX = max(0, grid.contentSize.width - grid.bounds.width)
			grid.setContentOffset(CGPoint(x: min(x, maxX), y: 0), animated: animated)
		}
	}

	private func updateCategoryButtons() {
		for (section, view) in categoryBar.arrangedSubviews.enumerated() {
			let isSwitch = section == categoryBar.arrangedSubviews.count - 1
			view.tintColor = labelColor.withAlphaComponent(section == currentSection || isSwitch ? 1 : 0.45)
		}
	}

	private func emoji(at indexPath: IndexPath) -> String {
		if indexPath.section == 0 { return recents[indexPath.item] }
		return categories[indexPath.section - 1].emoji[indexPath.item].toned(skinTone)
	}

	// MARK: Grid

	func numberOfSections(in collectionView: UICollectionView) -> Int { categories.count + 1 }

	func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
		section == 0 ? recents.count : categories[section - 1].emoji.count
	}

	func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
		let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: indexPath) as! EmojiCell
		cell.label.text = emoji(at: indexPath)
		return cell
	}

	private var itemSide: CGFloat { max(1, grid.bounds.height / CGFloat(Self.rows)) }

	func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
		onPick?(emoji(at: indexPath))
	}

	/// The category button follows the scroll: the section at the grid's left edge.
	func scrollViewDidScroll(_ scrollView: UIScrollView) {
		guard scrollView.isDragging || scrollView.isDecelerating else { return }
		let probe = CGPoint(x: scrollView.contentOffset.x + itemSide / 2, y: itemSide / 2)
		guard let section = grid.indexPathForItem(at: probe)?.section, section != currentSection else { return }
		currentSection = section
		updateCategoryButtons()
	}
}

/// Five rows filled top to bottom, then the next column, across every section: no gaps between groups.
final class EmojiFlowLayout: UICollectionViewLayout {
	private static let rows = 5
	private var attributes: [UICollectionViewLayoutAttributes] = []
	/// Index into `attributes` of each section's first item.
	private var sectionStart: [Int] = []
	private var side: CGFloat = 1
	private var contentWidth: CGFloat = 0

	override var collectionViewContentSize: CGSize {
		CGSize(width: contentWidth, height: collectionView?.bounds.height ?? 0)
	}

	override func prepare() {
		super.prepare()
		guard let collectionView else { return }
		side = max(1, collectionView.bounds.height / CGFloat(Self.rows))
		attributes = []
		sectionStart = []
		// Half a column between sections, so each group reads apart.
		let gap = side / 2
		var x: CGFloat = 0
		for section in 0..<collectionView.numberOfSections {
			sectionStart.append(attributes.count)
			let count = collectionView.numberOfItems(inSection: section)
			let sectionColumns = (count + Self.rows - 1) / Self.rows
			for item in 0..<count {
				let attribute = UICollectionViewLayoutAttributes(forCellWith: IndexPath(item: item, section: section))
				attribute.frame = CGRect(x: x + CGFloat(item / Self.rows) * side, y: CGFloat(item % Self.rows) * side,
																 width: side, height: side)
				attributes.append(attribute)
			}
			x += CGFloat(sectionColumns) * side + (count > 0 ? gap : 0)
		}
		contentWidth = x
	}

	override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
		guard indexPath.section < sectionStart.count else { return nil }
		let index = sectionStart[indexPath.section] + indexPath.item
		return index < attributes.count ? attributes[index] : nil
	}

	override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
		attributes.filter { $0.frame.intersects(rect) }
	}

	override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
		newBounds.height != collectionView?.bounds.height
	}
}

private final class EmojiCell: UICollectionViewCell {
	let label = UILabel()

	override init(frame: CGRect) {
		super.init(frame: frame)
		label.textAlignment = .center
		label.frame = contentView.bounds
		label.autoresizingMask = [.flexibleWidth, .flexibleHeight]
		contentView.addSubview(label)
	}

	required init?(coder: NSCoder) { fatalError() }

	override var isHighlighted: Bool {
		didSet { contentView.backgroundColor = isHighlighted ? UIColor.label.withAlphaComponent(0.15) : .clear }
	}

	override func layoutSubviews() {
		super.layoutSubviews()
		contentView.layer.cornerRadius = 8
		// Sized from the cell itself: cells made before the grid's final layout kept a stale size.
		let size = floor(min(bounds.width, bounds.height) * 0.72)
		if label.font.pointSize != size { label.font = .systemFont(ofSize: max(1, size)) }
	}
}
