import AppKit
import SwiftUI

struct MenuBarWindowAnchor: NSViewRepresentable {
    var onOpen: () -> Void = {}
    var onClose: () -> Void = {}

    func makeNSView(context: Context) -> AnchorView { AnchorView() }

    func updateNSView(_ nsView: AnchorView, context: Context) {
        nsView.onOpen = onOpen
        nsView.onClose = onClose
        nsView.pin()
    }

    final class AnchorView: NSView {
        var onOpen: () -> Void = {}
        var onClose: () -> Void = {}
        private var observers: [NSObjectProtocol] = []

        private var shown = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            for name in [NSWindow.didResizeNotification, NSWindow.didMoveNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.pin() }
                })
            }
            observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.visibilityChanged() }
            })
            DispatchQueue.main.async { [weak self] in self?.visibilityChanged() }
        }

        private func visibilityChanged() {
            guard let window else { return }
            let visible = window.isVisible && window.occlusionState.contains(.visible)
            guard visible != shown else { return }
            shown = visible
            if visible {
                pin()
                window.makeKeyAndOrderFront(nil)
                onOpen()
            } else {
                onClose()
            }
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
