import KeymoleCore
import AppKit
import QuartzCore
import SwiftUI

private final class GuidePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class GuidePlacement: ObservableObject {
    @Published var edge: GuideEdge = .right
    @Published var tip: CGFloat = 56
}

private struct FloatingGuideContent: View {
    @ObservedObject var model: RefViewModel
    @ObservedObject var placement: GuidePlacement

    var body: some View {
        Group {
            if let step = model.guideStep {
                OnboardingCoach(
                    step: step, edge: placement.edge, tip: placement.tip,
                    nextTitle: model.guideNextTitle, canAdvance: model.canAdvanceGuide,
                    previous: model.previousGuideStep, next: model.nextGuideStep, skip: model.finishGuide
                )
            }
        }
        .frame(width: 288)
        .padding(12)
        .fixedSize(horizontal: false, vertical: true)
    }
}

@MainActor
final class FloatingGuidePanel {
    let window: NSPanel
    private let model: RefViewModel
    private let placement = GuidePlacement()
    private var hostingView: NSHostingView<AnyView>!

    init(model: RefViewModel) {
        self.model = model
        window = GuidePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.title = L("Keymole 사용법", "Keymole Guide", "Keymole の使い方", "Keymole 使用指南")
        window.level = .popUpMenu
        window.isFloatingPanel = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        hostingView = NSHostingView(rootView: AnyView(FloatingGuideContent(model: model, placement: placement)))
        hostingView.sizingOptions = [.intrinsicContentSize]
        window.contentView = hostingView
    }

    func present(from parent: NSWindow, anchor: NSRect, animated: Bool) {
        guard model.guideStep != nil, !model.settingsOpen, parent.isVisible else { hide(); return }
        let screen = (parent.screen ?? NSScreen.main)?.visibleFrame ?? parent.frame
        let width: CGFloat = 312
        if parent.frame.minX - screen.minX >= width + 8 {
            placement.edge = .right
        } else if screen.maxX - parent.frame.maxX >= width + 8 {
            placement.edge = .left
        } else {
            placement.edge = .top
        }
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        guard size.height > 24 else { return }
        var frame = NSRect(origin: .zero, size: size)
        switch placement.edge {
        case .right:
            frame.origin.x = parent.frame.minX - size.width + 4
            frame.origin.y = anchor.midY - size.height / 2
        case .left:
            frame.origin.x = parent.frame.maxX - 4
            frame.origin.y = anchor.midY - size.height / 2
        case .top:
            frame.origin.x = anchor.midX - size.width / 2
            frame.origin.y = parent.frame.minY - size.height + 4
        }
        frame.origin.x = min(max(frame.minX, screen.minX + 8), screen.maxX - frame.width - 8)
        frame.origin.y = min(max(frame.minY, screen.minY + 8), screen.maxY - frame.height - 8)
        if placement.edge == .top {
            placement.tip = anchor.midX - frame.minX - 12
        } else {
            placement.tip = frame.maxY - 12 - anchor.midY
        }

        let wasVisible = window.isVisible
        if window.parent !== parent { parent.addChildWindow(window, ordered: .above) }
        let animate = animated && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !wasVisible {
            window.setFrame(frame, display: true)
            window.alphaValue = animate ? 0 : 1
            window.orderFront(nil)
        }
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.35
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                if window.frame != frame { window.animator().setFrame(frame, display: true) }
                window.animator().alphaValue = 1
            }
        } else {
            window.setFrame(frame, display: true)
            window.alphaValue = 1
        }
    }

    func hide() {
        let wasKey = window.isKeyWindow
        let parent = window.parent
        window.orderOut(nil)
        parent?.removeChildWindow(window)
        if wasKey, parent?.isVisible == true { parent?.makeKey() }
    }
}
