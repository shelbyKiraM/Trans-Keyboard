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
    /// Phone-style digit pad, opened for number fields (iOS keeps its own keyboard for number pads).
    case numpad
}

/// What the focused field is for. URL and email fields get a few keys of their own.
enum FieldKind {
    case text, url, email, social

    /// Keys between space and the tools key on the letters page.
    var extraKeys: [String] {
        switch self {
        case .text: []
        case .url: ["/"]
        case .email, .social: ["@"]
        }
    }
}

enum Tool: Equatable {
    case left, right, up, down, lineStart, lineEnd
    case copy, cut, paste, format, undo, redo, openApp, dismiss, devKeys, autoPair, sidePanels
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
    var frame: CGRect
    /// Characters offered in a popup when the key is held.
    var alternates: [String] = []
    /// Small character in the key's corner: what holding it types first (Gboard's number hints).
    var hint: String?
    /// Drawn in the special-key color although it types a character (the bottom row's ".").
    var specialTint = false
    /// The alternate picked when the finger doesn't move: the digit on top-row letters, "?" on ".".
    var defaultAlternate: Int?

    /// Special keys get the special tint. Space matches the letter keys, like the stock keyboard.
    var isSpecial: Bool {
        if specialTint { return true }
        switch action {
        case .character, .space: return false
        default: return true
        }
    }
}

enum KeyboardLayout {
    static let designSize = CGSize(width: 1320, height: 813)
    /// Horizontal distance between neighbouring letter keys.
    static let pitch: CGFloat = 130
    /// Width of each landscape side panel; its keys sit left of 0 and right of `designSize.width`.
    static let sidePanelWidth: CGFloat = 300
    /// Top of the first key row. The area above holds the suggestion bar.
    static let keysTop: CGFloat = 153
    /// Height of the four key rows, from the first row's top to the keyboard's bottom.
    static let keysAreaHeight: CGFloat = 660
    /// Developer keys shown in the suggestion bar when the developer row is on.
    static let devKeys = ["\t", "(", "=>", "{", "}", "[", "]", "<", ">", ":", ",", "`", "|", "~"]

    private static let rowTops: [CGFloat] = [153, 321, 489, 657]
    private static let keyHeight: CGFloat = 134
    private static let keyWidth: CGFloat = 112
    private static let sideKeyWidth: CGFloat = 150

    /// `top` moves every key row so the first starts there (the key-size setting).
    /// `sidePanels` adds the landscape tool columns left and right of the keys.
    static func keys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind = .text,
                     sidePanels: Bool = false, top: CGFloat = keysTop) -> [KeySpec] {
        var keys = baseKeys(for: layer, showsGlobe: showsGlobe, field: field, toolsKey: !sidePanels)
        if sidePanels { keys += sidePanelKeys }
        return keys.map {
            var spec = $0
            spec.frame = spec.frame.offsetBy(dx: 0, dy: top - keysTop)
            return spec
        }
    }

    /// Landscape: edit keys on the left, arrows and toggles on the right, like the old Plus phones.
    private static var sidePanelKeys: [KeySpec] {
        var keys: [KeySpec] = []
        let span: CGFloat = sidePanelWidth - 37  // 18 px gap to the keys, 19 px to the edge
        let leftX = -sidePanelWidth + 19, rightX = designSize.width + 18
        let leftWidth = (span - 18) / 2
        let left: [[KeyAction]] = [[.tool(.undo), .tool(.redo)], [.tool(.cut), .tool(.copy)],
                                   [.tool(.paste), .tool(.format)], [.character("\t"), .tool(.sidePanels)]]
        for (row, actions) in left.enumerated() {
            for (column, action) in actions.enumerated() {
                var spec = key(action, x: leftX + CGFloat(column) * (leftWidth + 18), width: leftWidth, row: row)
                spec.specialTint = action == .character("\t")  // tab is a tool here, not a character key
                keys.append(spec)
            }
        }
        let rightWidth = (span - 36) / 3
        let right: [[Tool]] = [[.devKeys, .autoPair, .openApp], [.lineStart, .up, .lineEnd], [.left, .down, .right]]
        for (row, tools) in right.enumerated() {
            for (column, tool) in tools.enumerated() {
                keys.append(key(.tool(tool), x: rightX + CGFloat(column) * (rightWidth + 18), width: rightWidth, row: row))
            }
        }
        keys.append(key(.tool(.dismiss), x: rightX, width: span, row: 3))
        return keys
    }

    /// `toolsKey` is off while the side panels show, since they hold every tool.
    private static func baseKeys(for layer: KeyboardLayer, showsGlobe: Bool, field: FieldKind,
                                 toolsKey: Bool) -> [KeySpec] {
        if layer == .numpad { return numpadKeys }
        var keys: [KeySpec] = []
        switch layer {
        case .numpad:
            break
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
            // Six keys over the same span as the four arrows above.
            let editPitch = (3 * widePitch + wide + 18) / 6
            for (index, tool) in [Tool.copy, .cut, .paste, .format, .undo, .redo].enumerated() {
                keys.append(key(.tool(tool), x: 19 + CGFloat(index) * editPitch, width: editPitch - 18, row: 1))
            }
            keys.append(key(.layer(.numbers), x: 20, width: sideKeyWidth, row: 2))
            for (index, tool) in [Tool.lineStart, .lineEnd, .devKeys, .autoPair, .sidePanels, .openApp, .dismiss].enumerated() {
                keys.append(key(.tool(tool), x: 188 + CGFloat(index) * 137.4, width: 119.4, row: 2))  // fills 123 … ⌫
            }
        }
        keys.append(key(.backspace, x: 1150, width: sideKeyWidth, row: 2))

        // Bottom row: 123 | emoji | (globe) | space | (/ or @) | tools | . | return
        keys.append(key(.layer(layer == .letters ? .numbers : .letters), x: 20, width: 190, row: 3))
        keys.append(key(.nextKeyboard, x: 228, width: 130, row: 3))
        var spaceX: CGFloat = 376
        if showsGlobe {
            keys.append(key(.globe, x: spaceX, width: 130, row: 3))
            spaceX += 148
        }
        let extras = layer == .letters ? field.extraKeys : []
        let spaceEnd = (toolsKey ? 763 : 893) - CGFloat(extras.count) * 130
        keys.append(key(.space, x: spaceX, width: spaceEnd - spaceX, row: 3))
        for (index, character) in extras.enumerated() {
            keys.append(key(.character(character), x: spaceEnd + 18 + CGFloat(index) * 130, width: 112, row: 3))
        }
        if toolsKey { keys.append(key(.layer(.tools), x: 781, width: 112, row: 3)) }
        var dot = key(.character("."), x: 911, width: 112, row: 3)
        dot.specialTint = true
        if field == .url || field == .email {
            dot.alternates = domainEndings
            dot.defaultAlternate = 0
        } else {
            dot.alternates = dotAlternates
            dot.defaultAlternate = dotAlternates.firstIndex(of: "?")
        }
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
    ]

    /// Top-row letters: the digit they type when held, shown as a hint.
    private static let digitHints: [Character: String] = [
        "q": "1", "w": "2", "e": "3", "r": "4", "t": "5", "y": "6", "u": "7", "i": "8", "o": "9", "p": "0",
    ]

    /// Shown in two rows of 8 when "." is held.
    static let dotAlternates = ["&", "%", "+", "\"", "-", ":", "'", "@",
                                ";", "/", "(", ")", "#", "!", ",", "?"]

    /// 1–9 in three rows, then . 0 ⌫, like Apple's decimal pad. Signs and ABC on the left;
    /// tools, space and a tall return on the right.
    private static var numpadKeys: [KeySpec] {
        var keys: [KeySpec] = []
        for (row, sign) in ["+", "-", ","].enumerated() {
            keys.append(key(.character(sign), x: 20, width: 190, row: row))
        }
        keys.append(key(.layer(.letters), x: 20, width: 190, row: 3))
        let digitWidth: CGFloat = 276, digitPitch: CGFloat = 294
        for (index, digit) in "123456789".enumerated() {
            keys.append(key(.character(String(digit)), x: 228 + CGFloat(index % 3) * digitPitch,
                            width: digitWidth, row: index / 3))
        }
        var dot = key(.character("."), x: 228, width: digitWidth, row: 3)
        dot.alternates = dotAlternates
        dot.defaultAlternate = dotAlternates.firstIndex(of: "?")
        dot.specialTint = true
        keys.append(dot)
        keys.append(key(.character("0"), x: 228 + digitPitch, width: digitWidth, row: 3))
        keys.append(key(.backspace, x: 228 + 2 * digitPitch, width: digitWidth, row: 3))
        keys.append(key(.layer(.tools), x: 1110, width: 191, row: 0))
        keys.append(key(.space, x: 1110, width: 191, row: 1))
        var enter = key(.returnKey, x: 1110, width: 191, row: 2)
        enter.frame.size.height = rowTops[3] + keyHeight - rowTops[2]
        keys.append(enter)
        return keys
    }

    /// Shown when "." is held in URL and email fields.
    static let domainEndings = [".com", ".org", ".net", ".cat", ".edu", ".io", ".dev", ".gay"]

    private static func row(_ characters: String, x: CGFloat, row: Int,
                            width: CGFloat = keyWidth, pitch: CGFloat = pitch) -> [KeySpec] {
        characters.enumerated().map { index, character in
            var spec = key(.character(String(character)), x: x + CGFloat(index) * pitch, width: width, row: row)
            spec.alternates = heldAlternates[character] ?? []
            spec.hint = digitHints[character]
            if spec.hint != nil { spec.defaultAlternate = 0 }
            return spec
        }
    }

    private static func key(_ action: KeyAction, x: CGFloat, width: CGFloat, row: Int) -> KeySpec {
        KeySpec(action: action, frame: CGRect(x: x, y: rowTops[row], width: width, height: keyHeight))
    }
}
