//
//  ScriptRunner.swift
//  Custom Trans 🏳️‍⚧️ Keyboard
//
//  Runs the user's format script with JavaScriptCore. The script body sees the
//  input as `$text` and returns the new text, like a Shortcuts "Run JavaScript" action.
//

import JavaScriptCore

nonisolated enum ScriptRunner {
    enum Failure: Error {
        case script(String)
        case notText
    }

    static func run(_ script: String, on text: String) -> Result<String, Failure> {
        guard let context = JSContext() else { return .failure(.script("JavaScriptCore unavailable")) }
        var error: String?
        context.exceptionHandler = { _, exception in error = exception?.toString() }
        context.setObject(text, forKeyedSubscript: "__input" as NSString)
        let value = context.evaluateScript("(function($text) {\n\(script)\n})(__input)")
        if let error { return .failure(.script(error)) }
        guard let value, value.isString, let result = value.toString() else { return .failure(.notText) }
        return .success(result)
    }
}
