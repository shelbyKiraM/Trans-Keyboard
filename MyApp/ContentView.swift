import SwiftUI
import Playgrounds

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

struct ContentView: View {
    @State private var theme = KeyboardTheme.load()
    @State private var customWords = SharedSettings.customWords
    @State private var newWord = ""
    @State private var doubleSpacePeriod = SharedSettings.doubleSpacePeriod
    @State private var devRow = SharedSettings.devRow
    @State private var autoPair = SharedSettings.autoPair
    @State private var debugLogging = SharedSettings.debugLogging
    @State private var script = SharedSettings.formatScript ?? ContentView.bundledScript
    @State private var scriptInput = "https://youtu.be/JlpuVHdZyqI?t=4&si=BIrd7elSNHkBoqTY"
    @State private var testText = ""
    @FocusState private var testFieldFocused: Bool

    static let bundledScript = Bundle.main.url(forResource: "format", withExtension: "js")
        .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "return $text"

    var body: some View {
        NavigationStack {
            Form {
                setupSection
                Section("Try it") {
                    TextField("Type here with the keyboard", text: $testText, axis: .vertical)
                        .lineLimit(4...)
                        .focused($testFieldFocused)
                        .contentShape(.rect)
                        .onTapGesture { testFieldFocused = true }
                }
                themeSection
                Section("Typing") {
                    VStack(alignment: .leading) {
                        Text("Key size: \(Int(keySize.wrappedValue * 100))%")
                        Slider(value: keySize, in: 0.9...1.1, step: 0.02)
                        Text("The keyboard's height stays the same, so bigger keys make the suggestion bar slimmer.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    Toggle("\".\" shortcut (double-tap space)", isOn: $doubleSpacePeriod)
                    Toggle("Developer mode (code keys and completions)", isOn: $devRow)
                    Toggle("Auto-close brackets and quotes", isOn: $autoPair)
                }
                wordsSection
                scriptSection
                Section {
                    Toggle("Debug logging", isOn: $debugLogging)
                    if debugLogging {
                        NavigationLink("View log") { DebugLogView() }
                    }
                } footer: {
                    Text("Saves the last 2 minutes of key presses, including what you type, for troubleshooting. Turning it off deletes the log.")
                }
                Section {
                    Text("Glide typing word list: hermitdave/FrequencyWords (OpenSubtitles 2018), CC-BY-SA 4.0. Next-word pairs: Peter Norvig, norvig.com/ngrams.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Trans 🏳️‍⚧️ Keyboard")
            .tint(theme.trail.map(Color.init(rgba:)) ?? trailFallback)  // switches use the glide color
            .background(TapMarkers(isOn: debugLogging))  // red dots: taps the app got (debug)
            .overlay(alignment: .top) {
                if debugLogging { TapCounter().padding(.top, 4) }
            }
        }
        .onChange(of: theme) { theme.save(); SharedSettings.postChange() }
        .onChange(of: customWords) { SharedSettings.customWords = customWords; SharedSettings.postChange() }
        // Skip saving when the value came from the keyboard: it already has it.
        .onChange(of: autoPair) {
            guard autoPair != SharedSettings.autoPair else { return }
            SharedSettings.autoPair = autoPair; SharedSettings.postChange()
        }
        .onChange(of: debugLogging) { SharedSettings.debugLogging = debugLogging; SharedSettings.postChange() }
        .onChange(of: devRow) {
            guard devRow != SharedSettings.devRow else { return }
            SharedSettings.devRow = devRow
            autoPair = devRow  // auto-close follows developer mode; its own switch can still flip it
            SharedSettings.autoPair = autoPair
            SharedSettings.postChange()
        }
        .onReceive(NotificationCenter.default.publisher(for: .keyboardChangedSettings)) { _ in
            autoPair = SharedSettings.autoPair
            devRow = SharedSettings.devRow
        }
        .onChange(of: doubleSpacePeriod) { SharedSettings.doubleSpacePeriod = doubleSpacePeriod; SharedSettings.postChange() }
        .onChange(of: script) { SharedSettings.formatScript = script == Self.bundledScript ? nil : script }
    }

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
            colorRow("Labels", \.label, fallback: .primary)
            colorRow("Glide trail", \.trail, fallback: trailFallback)
            if theme.glass == .flat {
                colorRow("Letter key borders", \.border, fallback: .white.opacity(0.35))
                colorRow("Special key borders", \.specialBorder, fallback: .white.opacity(0.35))
            }
            VStack(alignment: .leading) {
                Text("Glide trail width: \(Int(trailWidth.wrappedValue)) pt")
                Slider(value: trailWidth, in: 2...20, step: 1)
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

    /// Matches the keyboard: special-key color at full opacity, else the accent color.
    private var trailFallback: Color {
        theme.specialKey.map { Color(rgba: KeyboardTheme.RGBA(red: $0.red, green: $0.green, blue: $0.blue, alpha: 1)) }
            ?? .accentColor
    }

    private var keySize: Binding<Double> {
        Binding(get: { theme.keySize ?? 1 }, set: { theme.keySize = $0 })
    }

    /// Mirrors the keyboard's flat key color.
    private func flatPreviewColor(special: Bool) -> Color {
        if let tint = special ? theme.specialKey : theme.letterKey {
            return Color(rgba: tint)
        }
        return Color(white: special ? 0.27 : 0.42)
    }

    private var trailWidth: Binding<Double> {
        Binding(get: { theme.trailWidth ?? KeyboardTheme.defaultTrailWidth },
                set: { theme.trailWidth = $0 })
    }

    private var keyPreview: some View {
        HStack(spacing: 6) {
            ForEach(["shift", "Q", "W", "E", "delete.left"], id: \.self) { key in
                let special = key.count > 1
                Group {
                    if special { Image(systemName: key) } else { Text(key) }
                }
                .font(.title3)
                .foregroundStyle(theme.label.map(Color.init(rgba:)) ?? .primary)
                .frame(width: special ? 50 : 37, height: 45)
                .background(theme.glass == .flat ? flatPreviewColor(special: special) : .clear,
                            in: .rect(cornerRadius: 9))
                .glassEffect(theme.glass == .flat ? .identity : glass(tint: special ? theme.specialKey : theme.letterKey),
                             in: .rect(cornerRadius: 9))
                .overlay {
                    if theme.glass == .flat, let border = special ? theme.specialBorder : theme.border {
                        RoundedRectangle(cornerRadius: 9).strokeBorder(Color(rgba: border), lineWidth: 1)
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

    private var wordsSection: some View {
        Section {
            HStack {
                TextField("Add a word", text: $newWord)
                    .autocorrectionDisabled()
                    .onSubmit(addWord)
                Button("Add", action: addWord)
                    .disabled(newWord.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            ForEach(customWords, id: \.self) { Text($0) }
                .onDelete { customWords.remove(atOffsets: $0) }
        } header: {
            Text("Custom words")
        } footer: {
            Text("Used by glide typing and suggestions. Text Replacements from Settings › General › Keyboard work automatically.")
        }
    }

    private func addWord() {
        let word = newWord.trimmingCharacters(in: .whitespaces)
        guard !word.isEmpty, !customWords.contains(word) else { return }
        customWords.append(word)
        newWord = ""
    }

    // MARK: Format script

    private var scriptSection: some View {
        Section {
            TextEditor(text: $script)
                .font(.system(.footnote, design: .monospaced))
                .autocorrectionDisabled()
                .frame(minHeight: 200)
            TextField("Test input", text: $scriptInput, axis: .vertical)
                .font(.footnote)
            Text(scriptOutput)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Button("Restore default script") { script = Self.bundledScript }
                .disabled(script == Self.bundledScript)
        } header: {
            Text("Format script")
        } footer: {
            Text("The keyboard's format key (tools page) runs this on selected text, or on the clipboard and pastes the result. Input is $text; return the new text.")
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
