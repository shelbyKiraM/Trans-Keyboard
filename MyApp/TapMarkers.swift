//
//  TapMarkers.swift
//  MyApp
//
//  Debug aid: a red dot wherever this app's window receives a touch. The keyboard is
//  see-through, so a dot showing under it means a tap fell through the keyboard to the app.
//

import SwiftUI
import UIKit

extension Notification.Name {
    /// One of the app's windows got a touch (debug).
    static let appGotTap = Notification.Name("appGotTap")
    /// The keyboard got a touch (debug, relayed from its Darwin notification).
    static let keyboardGotTap = Notification.Name("keyboardGotTap")
}

/// Debug strip: counts touches the keyboard and the app receive, flashing on each.
struct TapCounter: View {
    @State private var keyboard = 0
    @State private var app = 0
    @State private var keyboardFlash = false
    @State private var appFlash = false

    var body: some View {
        HStack(spacing: 16) {
            Label("\(keyboard)", systemImage: "keyboard")
                .foregroundStyle(keyboardFlash ? .green : .secondary)
            Label("\(app)", systemImage: "iphone")
                .foregroundStyle(appFlash ? .red : .secondary)
            Button("Reset") { keyboard = 0; app = 0 }
                .font(.caption)
        }
        .font(.callout.monospacedDigit())
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .capsule)
        .onReceive(NotificationCenter.default.publisher(for: .keyboardGotTap)) { _ in
            keyboard += 1
            flash($keyboardFlash)
        }
        .onReceive(NotificationCenter.default.publisher(for: .appGotTap)) { _ in
            app += 1
            flash($appFlash)
        }
    }

    private func flash(_ state: Binding<Bool>) {
        state.wrappedValue = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { state.wrappedValue = false }
    }
}

struct TapMarkers: UIViewRepresentable {
    var isOn: Bool

    func makeUIView(context: Context) -> TapMarkerInstaller { TapMarkerInstaller() }

    func updateUIView(_ view: TapMarkerInstaller, context: Context) {
        view.isOn = isOn
    }
}

/// Installs touch watchers on every window of the app's scene (including the ones iOS keeps
/// for the keyboard), logs each touch, and draws fading dots on the main window.
final class TapMarkerInstaller: UIView, UIGestureRecognizerDelegate {
    var isOn = false { didSet { update() } }
    private var watchers: [UIGestureRecognizer] = []
    private let dots = UIView()
    private var refresh: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        dots.isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        update()
    }

    private func update() {
        guard let window else { return }
        if isOn {
            dots.frame = window.bounds
            dots.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            window.addSubview(dots)  // re-adding keeps it on top
            watchAllWindows()
            // Keyboard windows come and go: pick up new ones.
            if refresh == nil {
                refresh = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.watchAllWindows() }
                }
            }
        } else {
            watchers.forEach { $0.view?.removeGestureRecognizer($0) }
            watchers.removeAll()
            dots.removeFromSuperview()
            refresh?.invalidate()
            refresh = nil
        }
    }

    private func watchAllWindows() {
        guard let scene = window?.windowScene else { return }
        for candidate in scene.windows where !watchers.contains(where: { $0.view === candidate }) {
            let watcher = UITapGestureRecognizer()
            watcher.cancelsTouchesInView = false
            watcher.delaysTouchesBegan = false
            watcher.delegate = self
            candidate.addGestureRecognizer(watcher)
            watchers.append(watcher)
        }
    }

    private func log(_ message: String) {
        guard let url = SharedSettings.debugLogURL,
              let data = "\(String(format: "%.3f", CACurrentMediaTime())) APP \(message)\n".data(using: .utf8) else { return }
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile(); handle.write(data); try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    /// Sees every touch without taking it.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let window else { return false }
        NotificationCenter.default.post(name: .appGotTap, object: nil)
        let touched = gestureRecognizer.view as? UIWindow
        let screenPoint = touch.location(in: nil)
        log("touch \(Int(screenPoint.x)),\(Int(screenPoint.y)) window=\(touched.map { String(describing: type(of: $0)) } ?? "?")")
        window.bringSubviewToFront(dots)
        let point = touch.location(in: window)
        let dot = UIView(frame: CGRect(x: point.x - 9, y: point.y - 9, width: 18, height: 18))
        dot.backgroundColor = .systemRed
        dot.layer.cornerRadius = 9
        dots.addSubview(dot)
        UIView.animate(withDuration: 0.4, delay: 1.2) { dot.alpha = 0 } completion: { _ in dot.removeFromSuperview() }
        return false
    }
}
