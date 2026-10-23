//
//  EmojiPage.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  The keyboard's own emoji page, since keyboards can't open the Emoji keyboard:
//  a sideways-scrolling grid with recents, and category buttons along the bottom row.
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
			let parts = line.split(separator: "\t", maxSplits: 1)
			guard parts.count == 2 else { continue }
			let tonable = parts[0].hasSuffix("~")
			emoji.append(Emoji(text: String(tonable ? parts[0].dropLast() : parts[0]), tonable: tonable,
												 name: parts[1].lowercased()))
		}
		close()
		return categories
	}()
	
	/// Emoji for a search: the suggestion words' emoji for the whole query first, then every
	/// emoji whose name has a word starting with each query word ("sh wo" finds 🤷‍♀️).
	static func search(_ query: String, tone: Int) -> [String] {
		let words = query.lowercased().split(whereSeparator: \.isWhitespace)
		guard !words.isEmpty else { return [] }
		var results = EmojiWords.emoji(for: query.trimmingCharacters(in: .whitespaces), tone: tone)
		for category in categories {
			for emoji in category.emoji {
				let nameWords = emoji.name.split { !$0.isLetter && !$0.isNumber }
				guard words.allSatisfy({ word in nameWords.contains { $0.hasPrefix(word) } }) else { continue }
				let text = emoji.toned(tone)
				if !results.contains(text) { results.append(text) }
			}
		}
		return results
	}
}

final class EmojiPageView: UIView, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
	/// Called with the emoji to type, already in the chosen skin tone.
	var onPick: ((String) -> Void)?
	var skinTone = 0 { didSet { if skinTone != oldValue { grid.reloadData() } } }
	/// Most recent first. Shown as the first section, behind the clock button.
	var recents: [String] = [] { didSet { if recents != oldValue { grid.reloadSections([0]) } } }
	var labelColor: UIColor = .label { didSet { updateCategoryButtons() } }
	/// The grid's frame, and the category buttons' strip (between ABC and ⌫), in this view.
	var gridFrame: CGRect = .zero { didSet { setNeedsLayout() } }
	var categoryFrame: CGRect = .zero { didSet { setNeedsLayout() } }

	private static let rows = 5
	private let layout = UICollectionViewFlowLayout()
	private lazy var grid = UICollectionView(frame: .zero, collectionViewLayout: layout)
	private let categoryBar = UIStackView()
	/// Hairline between the search field and the grid, like the keyboard's top and bottom lines.
	private let separator = UIView()
	private var currentSection = 1

	override init(frame: CGRect) {
		super.init(frame: frame)
		layout.scrollDirection = .horizontal
		layout.minimumLineSpacing = 0
		layout.minimumInteritemSpacing = 0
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
		let symbols = ["clock"] + EmojiCatalog.categories.map(\.symbol)
		for (section, symbol) in symbols.enumerated() {
			let button = UIButton(type: .system)
			button.setImage(UIImage(systemName: symbol), for: .normal)
			button.addAction(UIAction { [weak self] _ in self?.scroll(to: section) }, for: .touchUpInside)
			categoryBar.addArrangedSubview(button)
		}
		addSubview(categoryBar)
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

	private func scroll(to section: Int, animated: Bool = true) {
		currentSection = section
		updateCategoryButtons()
		guard grid.numberOfItems(inSection: section) > 0 else { return }
		grid.layoutIfNeeded()
		if let x = grid.layoutAttributesForItem(at: IndexPath(item: 0, section: section))?.frame.minX {
			let maxX = max(0, grid.contentSize.width - grid.bounds.width)
			grid.setContentOffset(CGPoint(x: min(x - layout.sectionInset.left, maxX), y: 0), animated: animated)
		}
	}

	private func updateCategoryButtons() {
		for (section, view) in categoryBar.arrangedSubviews.enumerated() {
			view.tintColor = labelColor.withAlphaComponent(section == currentSection ? 1 : 0.45)
		}
	}

	private func emoji(at indexPath: IndexPath) -> String {
		if indexPath.section == 0 { return recents[indexPath.item] }
		return EmojiCatalog.categories[indexPath.section - 1].emoji[indexPath.item].toned(skinTone)
	}

	// MARK: Grid

	func numberOfSections(in collectionView: UICollectionView) -> Int { EmojiCatalog.categories.count + 1 }

	func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
		section == 0 ? recents.count : EmojiCatalog.categories[section - 1].emoji.count
	}

	func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
		let cell = collectionView.dequeueReusableCell(withReuseIdentifier: "emoji", for: indexPath) as! EmojiCell
		cell.label.text = emoji(at: indexPath)
		return cell
	}

	private var itemSide: CGFloat { max(1, grid.bounds.height / CGFloat(Self.rows)) }

	func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
											sizeForItemAt indexPath: IndexPath) -> CGSize {
		CGSize(width: itemSide, height: itemSide)
	}

	func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
											insetForSectionAt section: Int) -> UIEdgeInsets {
		// A small gap between categories; none around an empty recents section.
		collectionView.numberOfItems(inSection: section) == 0 ? .zero : UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
	}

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
