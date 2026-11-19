import AppKit

final class PanelClipView: NSView {
    override var isFlipped: Bool { true }

    init(hostingView: NSView) {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.cornerRadius = 16
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.1).cgColor
        addSubview(hostingView)
    }

    required init?(coder: NSCoder) { nil }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        for view in subviews {
            let frame = NSRect(x: 0, y: 0, width: bounds.width, height: view.frame.height)
            if view.frame != frame { view.frame = frame }
        }
    }
}

private final class PanelFrameAnimation: NSViewAnimation {
    override var runLoopModesForAnimating: [RunLoop.Mode]? { [.common] }
}

@MainActor
final class PanelSizeAnimator {
    private weak var window: NSWindow?
    private var animation: NSViewAnimation?
    private var targetHeight: CGFloat?

    var isAnimating: Bool { animation?.isAnimating == true }

    init(window: NSWindow) {
        self.window = window
    }

    func stop() {
        animation?.stop()
        animation = nil
        targetHeight = nil
    }

    func resize(to height: CGFloat, animated: Bool, reduceMotion: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) {
        guard let window, height > 0 else { return }
        let height = ceil(height)
        if isAnimating && targetHeight == height && animated && !reduceMotion { return }
        stop()
        let start = window.frame
        guard abs(start.height - height) > 0.5 else { return }
        let end = NSRect(x: start.minX, y: start.maxY - height, width: start.width, height: height)
        guard animated && !reduceMotion else {
            window.setFrame(end, display: true)
            window.invalidateShadow()
            return
        }
        let animation = PanelFrameAnimation(viewAnimations: [[
            NSViewAnimation.Key.target: window,
            NSViewAnimation.Key.startFrame: NSValue(rect: start),
            NSViewAnimation.Key.endFrame: NSValue(rect: end),
        ]])
        animation.duration = 0.22
        animation.animationCurve = .easeInOut
        animation.frameRate = Float(window.screen?.maximumFramesPerSecond ?? 60)
        animation.animationBlockingMode = .nonblocking
        targetHeight = height
        self.animation = animation
        animation.start()
    }
}
