//
//  EmojiWords.swift
//  Trans 🏳️‍⚧️ Keyboard
//
//  Common words and the emoji suggested for them, up to three each like the stock keyboard.
//  People emoji are written without a skin tone; `emoji(for:tone:)` adds the chosen one.
//

enum EmojiWords {
	private static let map: [String: [String]] = [
		// Feelings
		"love": ["❤️", "🥰", "😻"], "loved": ["🥰", "❤️"], "lovely": ["🥰", "😍"], "heart": ["❤️", "💕", "💖"],
		"cute": ["🥺", "🥰", "😻"], "aww": ["🥰", "🥺", "🥹"], "aw": ["🥰", "🥺", "🥹"], "adorable": ["🥺", "🥰"],
		"happy": ["😊", "😄", "🥳"], "smile": ["😊", "😄"], "glad": ["😊"], "yay": ["🥳", "🎉"],
		"lol": ["😂", "🤣", "😹"], "laugh": ["😂", "🤣", "😅"], "laughing": ["😂", "🤣", "😅"], "haha": ["😂", "🤣", "😹"], "lmao": ["😂", "🤣", "💀"], "funny": ["😂", "🤣", "😹"],
		"sad": ["😢", "😔", "😿"], "cry": ["😭", "😢", "😿"], "crying": ["😭", "😢", "😿"], "sorry": ["😔", "🙏"],
		"angry": ["😠", "😡", "🤬"], "mad": ["😠", "😡"], "ugh": ["😩", "😤", "🙄"], "annoyed": ["😤", "🙄"],
		"tired": ["😴", "🥱", "😩"], "sleep": ["😴", "💤", "🛌"], "sleepy": ["😴", "🥱"], "bed": ["🛏️", "🛌"],
		"wow": ["😮", "🤩", "🙀"], "omg": ["😱", "🙀", "🤯"], "scared": ["😱", "😨", "🙀"], "shocked": ["😱", "🙀", "🤯"],
		"cool": ["😎", "🆒"], "smirk": ["😏", "😼"], "smug": ["😏", "😼"], "heh": ["😏", "😼"], "think": ["🤔", "💭"], "thinking": ["🤔", "💭"], "hmm": ["🤔", "🧐"],
		"idk": ["🤷‍♀️", "🤷", "🤷‍♂️"], "shrug": ["🤷‍♀️", "🤷", "🤷‍♂️"], "whatever": ["🤷‍♀️", "🙄"],
		"facepalm": ["🤦‍♀️", "🤦", "🤦‍♂️"], "eyeroll": ["🙄"], "nervous": ["😬", "😅"],
		"awkward": ["😬", "😅"], "oops": ["😅", "🙈"], "blush": ["😊", "☺️"], "shy": ["👉👈", "🥺"],
		"sick": ["🤒", "🤢", "🤧"], "hot": ["🥵", "🔥"], "cold": ["🥶", "❄️"], "crazy": ["🤪", "😵‍💫"],
		"bored": ["😐", "🥱"], "excited": ["🤩", "🥳"], "proud": ["🥹", "💪"], "please": ["🙏", "🥺"],
		// Gestures and people
		"yes": ["👍", "✅"], "ok": ["👌", "👍", "🆗"], "okay": ["👌", "👍"], "good": ["👍", "👌"],
		"no": ["👎", "🙅‍♀️", "❌"], "nope": ["🙅‍♀️", "👎"], "thanks": ["🙏", "🥰"], "thank": ["🙏"], "ty": ["🙏"],
		"pray": ["🙏"], "hi": ["👋", "😊"], "hello": ["👋", "😊"], "hey": ["👋"], "bye": ["👋", "😘"],
		"wave": ["👋"], "clap": ["👏"], "yass": ["💅", "👏"], "slay": ["💅", "✨", "👑"], "queen": ["👑", "💅"],
		"strong": ["💪"], "muscle": ["💪"], "gym": ["💪", "🏋️‍♀️"], "run": ["🏃‍♀️", "🏃"], "running": ["🏃‍♀️", "🏃"],
		"dance": ["💃", "🕺"], "dancing": ["💃", "🕺"], "party": ["🎉", "🥳", "💃"], "hug": ["🫂", "🤗"],
		"hugs": ["🫂", "🤗"], "kiss": ["😘", "💋"], "kisses": ["😘", "💋"], "point": ["👉", "👆"],
		"cross": ["🤞"], "luck": ["🤞", "🍀"], "peace": ["✌️", "☮️"], "fist": ["👊", "✊"], "deal": ["🤝"],
		"girl": ["👧", "👩"], "woman": ["👩"], "boy": ["👦", "👨"], "man": ["👨"], "baby": ["👶", "🍼"],
		"eyes": ["👀"], "look": ["👀"], "see": ["👀"], "brain": ["🧠"], "skull": ["💀"], "dead": ["💀", "☠️"],
		"dying": ["💀", "😭"], "ghost": ["👻"], "robot": ["🤖"], "alien": ["👽"], "clown": ["🤡"],
		"nails": ["💅"], "lipstick": ["💄"],
		// Common words Unicode's names miss (emoji named by word come after these; see EmojiCatalog)
		"pumpkin": ["🎃"], "lock": ["🔒", "🔐", "🔓"], "locked": ["🔒"], "poop": ["💩"], "poo": ["💩"],
		"vote": ["🗳️"], "voting": ["🗳️"], "election": ["🗳️"],
		// Pride
		"trans": ["🏳️‍⚧️", "⚧️"], "transgender": ["🏳️‍⚧️", "⚧️"], "gay": ["🏳️‍🌈", "🌈"], "pride": ["🏳️‍🌈", "🏳️‍⚧️"],
		"queer": ["🏳️‍🌈", "🌈"], "lesbian": ["👩‍❤️‍👩", "🏳️‍🌈"], "rainbow": ["🌈"],
		// Celebrations
		"congrats": ["🎉", "🥳", "👏"], "congratulations": ["🎉", "🥳"], "birthday": ["🎂", "🎉", "🥳"],
		"cake": ["🎂", "🍰"], "gift": ["🎁"], "present": ["🎁"], "christmas": ["🎄", "🎅"], "halloween": ["🎃", "👻"],
		// Nature and weather
		"fire": ["🔥"], "lit": ["🔥"], "sun": ["☀️", "🌞"], "sunny": ["☀️", "😎"], "rain": ["🌧️", "☔"],
		"snow": ["❄️", "☃️"], "star": ["⭐", "🌟"], "stars": ["✨", "⭐"], "sparkle": ["✨"], "magic": ["✨", "🪄"],
		"flower": ["🌸", "🌷", "🌹"], "flowers": ["💐", "🌸"], "rose": ["🌹"], "tree": ["🌳", "🌲"],
		"world": ["🌍", "🌎"], "moon": ["🌙", "🌕"], "night": ["🌙", "🌃"], "ocean": ["🌊"], "beach": ["🏖️", "🌊"],
		// Animals
		"cat": ["🐱", "🐈", "😻"], "cats": ["🐱", "🐈", "😻"], "kitty": ["🐱", "😺", "😻"], "meow": ["🐱", "😺", "😼"], "dog": ["🐶", "🐕"], "dogs": ["🐶", "🐕"],
		"puppy": ["🐶"], "bunny": ["🐰"], "fox": ["🦊"], "bear": ["🐻"], "frog": ["🐸"], "bird": ["🐦"],
		"fish": ["🐟", "🐠"], "bug": ["🐛", "🐞"], "snake": ["🐍"], "horse": ["🐴"], "unicorn": ["🦄"],
		"dragon": ["🐉", "🐲"], "butterfly": ["🦋"], "bee": ["🐝"], "shark": ["🦈"], "penguin": ["🐧"],
		// Food and drink
		"food": ["🍔", "🍕", "🍝"], "hungry": ["🍔", "🤤"], "yum": ["😋", "🤤"], "pizza": ["🍕"], "burger": ["🍔"],
		"taco": ["🌮"], "tacos": ["🌮"], "sushi": ["🍣"], "pasta": ["🍝"], "fries": ["🍟"], "coffee": ["☕"],
		"tea": ["🍵", "🫖"], "beer": ["🍺", "🍻"], "wine": ["🍷"], "drink": ["🥤", "🍹"], "drinks": ["🍹", "🍻"],
		"apple": ["🍎"], "cookie": ["🍪"], "cookies": ["🍪"], "ice": ["🧊"], "candy": ["🍬", "🍭"],
		"chocolate": ["🍫"], "donut": ["🍩"], "popcorn": ["🍿"],
		// Things and places
		"music": ["🎵", "🎶", "🎧"], "song": ["🎵", "🎶"], "game": ["🎮"], "games": ["🎮"], "book": ["📖", "📚"],
		"books": ["📚"], "read": ["📖"], "movie": ["🎬", "🍿"], "phone": ["📱"], "call": ["📞", "📱"],
		"computer": ["💻"], "code": ["💻", "👩‍💻"], "money": ["💰", "💸", "🤑"], "car": ["🚗"], "plane": ["✈️"],
		"travel": ["✈️", "🧳"], "home": ["🏠", "🏡"], "house": ["🏠"], "work": ["💼", "👩‍💻"], "school": ["🏫", "📚"],
		"time": ["⏰", "🕐"], "late": ["⏰", "🏃‍♀️"], "wait": ["⏳"], "soon": ["🔜"], "check": ["✅"],
		"done": ["✅", "🎉"], "rocket": ["🚀"], "ship": ["🚀", "🚢"], "idea": ["💡"], "secret": ["🤫"],
		"shh": ["🤫"], "warning": ["⚠️"], "stop": ["🛑", "✋"], "question": ["❓"], "help": ["🆘", "🙏"],
		"crown": ["👑"], "diamond": ["💎"], "camera": ["📷"], "photo": ["📸"], "mail": ["📧", "✉️"],
		"art": ["🎨"], "paint": ["🎨"], "shopping": ["🛍️"],
		"shower": ["🚿", "🧼", "🛁"], "bath": ["🛁", "🧼", "🫧"], "soap": ["🧼", "🫧"], "wash": ["🧼", "🚿"],
		"clean": ["🧼", "✨", "🫧"], "bubbles": ["🫧"], "hundred": ["💯"], "perfect": ["💯", "👌"],
		// Sports
		"ball": ["⚽", "🏀", "🏈"], "balls": ["⚽", "🏀", "🏈"], "sports": ["⚽", "🏀", "🏆"], "sport": ["⚽", "🏀", "🏆"],
		"soccer": ["⚽", "🥅"], "football": ["🏈", "⚽"], "basketball": ["🏀", "⛹️‍♀️"], "baseball": ["⚾", "🧢"],
		"softball": ["🥎"], "tennis": ["🎾", "🏸"], "volleyball": ["🏐"], "rugby": ["🏉"], "golf": ["⛳", "🏌️‍♀️"],
		"bowling": ["🎳"], "pool": ["🎱", "🏊‍♀️"], "billiards": ["🎱"], "hockey": ["🏒", "🏑", "🥅"], "ski": ["🎿", "⛷️", "🏂"],
		"swim": ["🏊‍♀️", "🏊", "🌊"], "swimming": ["🏊‍♀️", "🏊"], "bike": ["🚲", "🚴‍♀️", "🚵‍♀️"], "bicycle": ["🚲", "🚴‍♀️"],
		"cricket": ["🏏", "🦗"], "pingpong": ["🏓"], "badminton": ["🏸"], "skate": ["⛸️", "🛹", "🛼"], "surf": ["🏄‍♀️", "🌊"],
		"trophy": ["🏆", "🥇"], "win": ["🏆", "🥇", "🎉"], "winner": ["🏆", "🥇", "👑"], "medal": ["🏅", "🥇"], "champion": ["🏆", "👑"],
		// More everyday words
		"snowman": ["⛄", "☃️"], "fireworks": ["🎆", "🎇"], "sparkler": ["🎇"], "sunflower": ["🌻"], "earth": ["🌍", "🌎", "🌏"],
		"globe": ["🌍", "🌎", "🌐"], "planet": ["🪐", "🌍"], "cheese": ["🧀", "🍕"], "bread": ["🍞", "🥖", "🥐"], "toast": ["🍞", "🥂"],
		"egg": ["🥚", "🍳"], "eggs": ["🥚", "🍳"], "water": ["💧", "🌊", "🚰"], "laptop": ["💻"], "balloon": ["🎈"], "balloons": ["🎈", "🎉"],
		"confetti": ["🎊", "🎉"], "bicycles": ["🚲", "🚴‍♀️"], "tennis ball": ["🎾"], "eight": ["🎱", "8️⃣"], "crystal": ["🔮", "💎"],
		"fortune": ["🔮", "🥠"], "disco": ["🪩", "🕺"], "ballet": ["🩰", "🧑‍🩰"], "cart": ["🛒"], "bag": ["👜", "🛍️", "🎒"],
		"bags": ["🛍️", "👜"], "bottle": ["🍾", "🧴"], "champagne": ["🍾", "🥂"], "cheers": ["🥂", "🍻"], "camp": ["🏕️", "⛺"],
		"camping": ["🏕️", "⛺"], "tent": ["⛺", "🏕️"], "bicep": ["💪"], "sunglasses": ["😎", "🕶️"], "ping": ["🏓"],
	]

	/// Emoticons and numbers typed on the 123 pages, and the emoji offered for them.
	private static let emoticons: [String: String] = [
		":)": "🙂", ":-)": "🙂", ":D": "😃", ":-D": "😃", ";)": "😉", ";-)": "😉", ";D": "😜",
		":(": "🙁", ":-(": "🙁", ":'(": "😢", ":,(": "😢", ">:(": "😠", ":P": "😛", ":p": "😛",
		":-P": "😛", ";P": "😜", ";p": "😜", ":O": "😮", ":o": "😮", ":*": "😘", ";*": "😘",
		":|": "😐", ":/": "😕", ":\\": "😕", ":$": "😳", ":3": "😺", "XD": "😆", "xD": "😆",
		"B)": "😎", "8)": "😎", "^_^": "😊", "^^": "😊", "-_-": "😑", "T_T": "😭", "O_O": "😳",
		"<3": "❤️", "</3": "💔", "o/": "👋", "\\o/": "🙌", "+1": "👍", "-1": "👎",
		"100": "💯", "1000": "💯", "#1": "🥇", "!!": "‼️", "?!": "⁉️", "!?": "⁉️",
	]

	/// The emoticon at the end of `token` (the longest one), and its emoji.
	static func emoticon(endingAt token: String) -> (typed: String, emoji: String)? {
		for length in stride(from: min(token.count, 4), through: 2, by: -1) {
			let typed = String(token.suffix(length))
			if let emoji = emoticons[typed] { return (typed, emoji) }
		}
		return nil
	}

	/// The user's own emoji for words (the app's Emoji for words), shown before the built-in ones.
	nonisolated(unsafe) static var custom: [String: [String]] = [:]

	/// The built-in words and their emoji, for the app to show.
	static var builtIn: [String: [String]] { map }

	/// The emoji for `word` (any case), most fitting first: the user's own, then built-in ones,
	/// with `tone` (1 lightest … 5 darkest, 0 none) applied to every person or hand that takes one.
	/// "aw" with any number of w's ("awwww") counts as "aww".
	static func emoji(for word: String, tone: Int) -> [String] {
		var key = word.lowercased()
		if key.count > 3, key.hasPrefix("aw"), key.dropFirst().allSatisfy({ $0 == "w" }) { key = "aww" }
		var result: [String] = []
		for emoji in (custom[key] ?? []) + (map[key] ?? []) where !result.contains(emoji) { result.append(emoji) }
		return result.map { toned($0, tone) }
	}

	/// Gendered forms of one emoji grouped where the first of them stands, woman, person, then
	/// man (👩‍🎤 🧑‍🎤 👨‍🎤, 🏃‍♀️ 🏃 🏃‍♂️, 👧 🧒 👦). Everything else keeps its place.
	static func genderOrdered(_ emoji: [String]) -> [String] {
		let groups = Dictionary(grouping: emoji, by: genderless)
		var done = Set<String>()
		var result: [String] = []
		for item in emoji where done.insert(genderless(item)).inserted {
			result += groups[genderless(item)]!.sorted { genderRank($0) < genderRank($1) }
		}
		return result
	}

	/// Woman, man and person forms swap to each other's scalars.
	private static let genderSwaps: [UInt32: UInt32] = [
		0x1F469: 0x1F9D1, 0x1F468: 0x1F9D1,  // woman, man → person
		0x1F467: 0x1F9D2, 0x1F466: 0x1F9D2,  // girl, boy → child
		0x1F475: 0x1F9D3, 0x1F474: 0x1F9D3,  // old woman, old man → older person
	]

	/// The emoji with its gender taken out: the person form, without a ♀/♂ sign.
	private static func genderless(_ emoji: String) -> String {
		var scalars = Array(emoji.unicodeScalars)
		// "‍♀️" / "‍♂️" endings (🏃‍♀️ → 🏃).
		if let sign = scalars.lastIndex(where: { $0 == "\u{2640}" || $0 == "\u{2642}" }), sign > 0, scalars[sign - 1] == "\u{200D}" {
			scalars.removeSubrange((sign - 1)...)
		}
		return String(String.UnicodeScalarView(scalars.map { genderSwaps[$0.value].flatMap(Unicode.Scalar.init) ?? $0 }))
	}

	/// 0 woman, 1 person, 2 man.
	private static func genderRank(_ emoji: String) -> Int {
		let scalars = emoji.unicodeScalars.map(\.value)
		if scalars.contains(where: [0x1F469, 0x1F467, 0x1F475, 0x2640].contains) { return 0 }
		if scalars.contains(where: [0x1F468, 0x1F466, 0x1F474, 0x2642].contains) { return 2 }
		return 1
	}

	/// The five skin-tone modifiers, U+1F3FB…U+1F3FF.
	static func toned(_ emoji: String, _ tone: Int) -> String {
		guard (1...5).contains(tone), let modifier = Unicode.Scalar(0x1F3FA + tone) else { return emoji }
		var scalars = String.UnicodeScalarView()
		var skipVariation = false
		for scalar in emoji.unicodeScalars {
			// A tone replaces the variation selector that asks for emoji style (✌️ → ✌🏽).
			if skipVariation && scalar == "\u{FE0F}" { skipVariation = false; continue }
			skipVariation = false
			scalars.append(scalar)
			if scalar.properties.isEmojiModifierBase {
				scalars.append(modifier)
				skipVariation = true
			}
		}
		return String(scalars)
	}
}
