//
//  CodeWords.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Common JavaScript / DOM names offered in developer mode, so long identifiers like
//  `document.querySelector(` take a few letters or one glide. Calls end in "(".
//

enum CodeWords {
    static let all = [
        "document", "window", "console", "log(", "error(", "warn(",
        "querySelector(", "querySelectorAll(", "getElementById(", "getElementsByClassName(",
        "addEventListener(", "removeEventListener(", "createElement(", "appendChild(", "removeChild(",
        "innerHTML", "innerText", "textContent", "classList", "dataset", "style",
        "setAttribute(", "getAttribute(", "closest(", "matches(", "preventDefault(", "stopPropagation(",
        "function", "return", "const", "let", "var", "async", "await", "Promise", "then(", "catch(", "finally",
        "fetch(", "JSON", "stringify(", "parse(", "length", "push(", "pop(", "map(", "filter(", "reduce(",
        "forEach(", "find(", "some(", "every(", "includes(", "indexOf(", "slice(", "splice(", "split(",
        "join(", "replace(", "replaceAll(", "trim(", "toLowerCase(", "toUpperCase(", "startsWith(", "endsWith(",
        "Object", "keys(", "values(", "entries(", "Array", "from(", "isArray(",
        "undefined", "null", "true", "false", "typeof", "instanceof",
        "export", "import", "default", "class", "constructor", "extends", "this", "new",
        "if", "else", "for", "while", "switch", "case", "break", "continue", "try", "throw", "Error(",
        "setTimeout(", "setInterval(", "clearTimeout(", "clearInterval(", "requestAnimationFrame(",
        "localStorage", "getItem(", "setItem(", "location", "href", "navigator", "event", "target", "value",
        "prototype", "Math", "floor(", "round(", "random(", "Date", "now(", "Number", "String", "Boolean",
    ]

    /// Code words starting with `prefix` (any case), shortest first.
    static func matching(_ prefix: String) -> [String] {
        guard !prefix.isEmpty else { return [] }
        let lower = prefix.lowercased()
        return all
            .filter { $0.lowercased().hasPrefix(lower) && $0.lowercased() != lower }
            .sorted { $0.count < $1.count }
    }
}
