import AppKit
import SwiftUI

struct MenuBarWindowAnchor: NSViewRepresentable {
    func makeNSView(context: Context) -> AnchorView { AnchorView() }
    func updateNSView(_ nsView: AnchorView, context: Context) { nsView.pin() }

    final class AnchorView: NSView {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            for name in [NSWindow.didResizeNotification, NSWindow.didMoveNotification, NSWindow.didBecomeKeyNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.pin() }
                })
            }
            DispatchQueue.main.async { [weak self] in self?.pin() }
        }

        func pin() {
            guard let window, let screen = targetScreen(for: window.frame) else { return }
            let frame = screen.frame
            let visible = screen.visibleFrame
            let menuBar = visible.maxY < frame.maxY
                ? frame.maxY - visible.maxY
                : max(NSStatusBar.system.thickness, screen.safeAreaInsets.top)
            let top = frame.maxY - menuBar - 6
            let x = max(visible.minX + 6, min(window.frame.minX, visible.maxX - window.frame.width - 6))
            guard abs(window.frame.maxY - top) > 0.5 || abs(window.frame.minX - x) > 0.5 else { return }
            window.setFrameTopLeftPoint(NSPoint(x: x, y: top))
        }

        private func targetScreen(for rect: NSRect) -> NSScreen? {
            let candidates = NSScreen.screens.filter { $0.frame.minX <= rect.midX && rect.midX < $0.frame.maxX }
            return candidates.min { abs($0.frame.maxY - rect.maxY) < abs($1.frame.maxY - rect.maxY) }
                ?? NSScreen.main
        }
    }
}
