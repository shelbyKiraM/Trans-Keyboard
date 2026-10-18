//
//  KeyboardLayout.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Key geometry measured from the stock keyboard (IMG_7491.PNG, 1320 × 2868 px).
//  All frames are in "design space": the 1320 × 813 px keyboard area at 3×,
//  which is 440 × 271 pt. The controller scales them to the real view size.
//

import CoreGraphics

enum KeyboardLayer {
    case letters, numbers, symbols, tools
}

enum Tool: Equatable {
    case left, right, up, down, lineStart, lineEnd
    case copy, cut, paste, format, openApp, dismiss
}

enum KeyAction: Equatable {
    case character(String)
    case shift
    case backspace
    case space
    case returnKey
    case globe
    /// Switches to the next keyboard in the list, usually Emoji.
    case nextKeyboard
    case layer(KeyboardLayer)
    case tool(Tool)
}

struct KeySpec {
    let action: KeyAction
    let frame: CGRect
    /// Characters offered in a popup when the key is held.
    var alternates: [String] = []
    /// Small character in the key's corner: what holding it types first (Gboard's number hints).
    var hint: String?

    /// Special keys get the special tint. Space matches the letter keys, like the stock keyboard.
    var isSpecial: Bool {
        switch action {
        case .character, .space: false
        default: true
        }
    }
}

enum KeyboardLayout {
    static let designSize = CGSize(width: 1320, height: 813)
    /// Height the optional developer row adds above the letters (one row pitch).
    static let devRowHeight: CGFloat = 168

    static func designHeight(devRow: Bool) -> CGFloat {
        designSize.height + (devRow ? devRowHeight : 0)
    }
    /// Horizontal distance between neighbouring letter keys.
    static let pitch: CGFloat = 130
    /// Top of the first key row. The area above holds the suggestion bar.
    static let keysTop: CGFloat = 153

    private static let rowTops: [CGFloat] = [153, 321, 489, 657]
    private static let keyHeight: CGFloat = 134
    private static let keyWidth: CGFloat = 112
    private static let sideKeyWidth: CGFloat = 150

    /// With `devRow`, a row of developer keys sits on top and the usual rows move down.
    static func keys(for layer: KeyboardLayer, showsGlobe: Bool, devRow: Bool = false) -> [KeySpec] {
        let keys = baseKeys(for: layer, showsGlobe: showsGlobe)
        guard devRow else { return keys }
        let shifted = keys.map {
            KeySpec(action: $0.action, frame: $0.frame.offsetBy(dx: 0, dy: devRowHeight),
                    alternates: $0.alternates, hint: $0.hint)
        }
        return row("\t`~{}[]<>|", x: 19, row: 0) + shifted
    }

    private static func baseKeys(for layer: KeyboardLayer, showsGlobe: Bool) -> [KeySpec] {
        var keys: [KeySpec] = []
        switch layer {
        case .letters:
            keys += row("qwertyuiop", x: 19, row: 0)
            keys += row("asdfghjkl", x: 84, row: 1)
            keys.append(key(.shift, x: 20, width: sideKeyWidth, row: 2))
            keys += row("zxcvbnm", x: 214, row: 2)
        case .numbers:
            keys += row("1234567890", x: 19, row: 0)
            keys += row("-/:;()$&@\"", x: 19, row: 1)
            keys.append(key(.layer(.symbols), x: 20, width: sideKeyWidth, row: 2))
            keys += row(".,?!'", x: 188, row: 2, width: 174, pitch: 192)  // fills #+= … ⌫
        case .symbols:
            keys += row("[]{}#%^*+=", x: 19, row: 0)
            keys += row("_\\|~<>€£¥•", x: 19, row: 1)
            keys.append(key(.layer(.tools), x: 20, width: sideKeyWidth, row: 2))
            keys += row(".,?!'", x: 188, row: 2, width: 174, pitch: 192)  // fills #+= … ⌫
        case .tools:
            let wide: CGFloat = 307, widePitch: CGFloat = 325
            for (index, tool) in [Tool.left, .up, .down, .right].enumerated() {
                keys.append(key(.tool(tool), x: 19 + CGFloat(index) * widePitch, width: wide, row: 0))
            }
            for (index, tool) in [Tool.copy, .cut, .paste, .format].enumerated() {
                keys.append(key(.tool(tool), x: 19 + CGFloat(index) * widePitch, width: wide, row: 1))
            }
            keys.append(key(.layer(.numbers), x: 20, width: sideKeyWidth, row: 2))
            for (index, tool) in [Tool.lineStart, .lineEnd, .openApp, .dismiss].enumerated() {
                keys.append(key(.tool(tool), x: 214 + CGFloat(index) * 195, width: 177, row: 2))
            }
        }
        keys.append(key(.backspace, x: 1150, width: sideKeyWidth, row: 2))

        // Bottom row: 123 | emoji | (globe) | space | . | return
        keys.append(key(.layer(layer == .letters ? .numbers : .letters), x: 20, width: 190, row: 3))
        keys.append(key(.nextKeyboard, x: 228, width: 130, row: 3))
        var spaceX: CGFloat = 376
        if showsGlobe {
            keys.append(key(.globe, x: spaceX, width: 130, row: 3))
            spaceX += 148
        }
        keys.append(key(.space, x: spaceX, width: 875 - spaceX, row: 3))
        var dot = key(.character("."), x: 893, width: 130, row: 3)
        dot.alternates = dotAlternates
        keys.append(dot)
        keys.append(key(.returnKey, x: 1041, width: 260, row: 3))
        return keys
    }

    /// Accents and related characters offered when a key is held, like the stock keyboard.
    private static let heldAlternates: [Character: [String]] = [
        "q": ["1"], "w": ["2"], "r": ["4"], "t": ["5"], "p": ["0"],
        "e": ["3", "è", "é", "ê", "ë", "ē", "ė", "ę"],
        "y": ["6", "ÿ", "ý"],
        "u": ["7", "û", "ü", "ù", "ú", "ū"],
        "i": ["8", "î", "ï", "í", "ī", "į", "ì"],
        "o": ["9", "ô", "ö", "ò", "ó", "œ", "ø", "ō", "õ"],
        "a": ["à", "á", "â", "ä", "æ", "ã", "å", "ā"],
        "c": ["ç", "ć", "č"],
        "n": ["ñ", "ń"],
        "s": ["ß", "ś", "š"],
        "z": ["ž", "ź", "ż"],
        "l": ["ł"],
        "g": ["ğ"],
        "0": ["°"],
        "-": ["–", "—", "•"],
        "$": ["€", "£", "¥", "₩", "¢"],
        "&": ["§"],
        "\"": ["“", "”", "„", "«", "»"],
        "'": ["‘", "’", "`"],
        "?": ["¿"],
        "!": ["¡"],
        "/": ["\\"],
        // Developer row
        "`": ["'", "\""],
        "~": ["$", "#", "@", "%", "^", "&", "*", "_", "=", "+", "-", ";", ":"],
        "{": ["("],
        "}": [")"],
        "[": ["("],
        "]": [")"],
        "|": ["\\", "/"],
    ]

    /// Top-row letters: the digit they type when held, shown as a hint.
    private static let digitHints: [Character: String] = [
        "q": "1", "w": "2", "e": "3", "r": "4", "t": "5", "y": "6", "u": "7", "i": "8", "o": "9", "p": "0",
    ]

    /// Shown in two rows of 8 when "." is held.
    static let dotAlternates = ["&", "%", "+", "\"", "-", ":", "'", "@",
                                ";", "/", "(", ")", "#", "!", ",", "?"]

    private static func row(_ characters: String, x: CGFloat, row: Int,
                            width: CGFloat = keyWidth, pitch: CGFloat = pitch) -> [KeySpec] {
        characters.enumerated().map { index, character in
            var spec = key(.character(String(character)), x: x + CGFloat(index) * pitch, width: width, row: row)
            spec.alternates = heldAlternates[character] ?? []
            spec.hint = digitHints[character]
            return spec
        }
    }

    private static func key(_ action: KeyAction, x: CGFloat, width: CGFloat, row: Int) -> KeySpec {
        KeySpec(action: action, frame: CGRect(x: x, y: rowTops[row], width: width, height: keyHeight))
    }
}
