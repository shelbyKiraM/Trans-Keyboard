//
//  EmojiWords.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Common words and the emoji suggested for them, like Gboard's emoji suggestions.
//

enum EmojiWords {
    private static let map: [String: String] = [
        "love": "❤️", "heart": "❤️", "loved": "🥰", "lovely": "🥰", "cute": "🥺", "aww": "🥺",
        "happy": "😊", "smile": "😊", "glad": "😊", "lol": "😂", "haha": "😂", "lmao": "😂", "funny": "😂",
        "sad": "😢", "cry": "😭", "crying": "😭", "sorry": "😔", "angry": "😠", "mad": "😠", "ugh": "😩",
        "tired": "😴", "sleep": "😴", "sleepy": "😴", "bed": "🛏️", "wow": "😮", "omg": "😱", "scared": "😱",
        "cool": "😎", "think": "🤔", "thinking": "🤔", "hmm": "🤔", "shrug": "🤷", "idk": "🤷",
        "yes": "👍", "ok": "👍", "okay": "👍", "good": "👍", "no": "👎", "thanks": "🙏", "thank": "🙏",
        "please": "🙏", "pray": "🙏", "hi": "👋", "hello": "👋", "hey": "👋", "bye": "👋",
        "clap": "👏", "congrats": "🎉", "party": "🎉", "birthday": "🎂", "cake": "🎂", "gift": "🎁",
        "fire": "🔥", "lit": "🔥", "hot": "🔥", "cold": "🥶", "sun": "☀️", "sunny": "☀️", "rain": "🌧️",
        "snow": "❄️", "star": "⭐", "sparkle": "✨", "magic": "✨", "rainbow": "🌈", "flower": "🌸",
        "trans": "🏳️‍⚧️", "gay": "🏳️‍🌈", "pride": "🏳️‍🌈", "queer": "🏳️‍🌈",
        "cat": "🐱", "cats": "🐱", "kitty": "🐱", "dog": "🐶", "dogs": "🐶", "puppy": "🐶", "bunny": "🐰",
        "fox": "🦊", "bear": "🐻", "frog": "🐸", "bird": "🐦", "fish": "🐟", "bug": "🐛",
        "food": "🍔", "hungry": "🍔", "pizza": "🍕", "burger": "🍔", "taco": "🌮", "coffee": "☕", "tea": "🍵",
        "beer": "🍺", "wine": "🍷", "drink": "🥤", "apple": "🍎", "cookie": "🍪", "ice": "🧊",
        "music": "🎵", "song": "🎵", "game": "🎮", "games": "🎮", "book": "📖", "read": "📖",
        "phone": "📱", "call": "📞", "computer": "💻", "code": "💻", "money": "💰", "car": "🚗",
        "home": "🏠", "house": "🏠", "work": "💼", "school": "🏫", "time": "⏰", "late": "⏰",
        "kiss": "😘", "hug": "🫂", "hugs": "🫂", "eyes": "👀", "look": "👀", "brain": "🧠", "muscle": "💪",
        "strong": "💪", "skull": "💀", "dead": "💀", "dying": "💀", "ghost": "👻", "robot": "🤖",
        "check": "✅", "done": "✅", "wait": "⏳", "rocket": "🚀", "ship": "🚀", "world": "🌍", "moon": "🌙",
    ]

    /// The emoji for `word` (any case), if it has one.
    static func emoji(for word: String) -> String? {
        map[word.lowercased()]
    }

    static func isEmoji(_ text: String) -> Bool {
        map.values.contains(text)
    }
}
