import AppKit
import SwiftUI

extension KeymoleApp {
    @objc func togglePanel() {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    func openPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        model.prepareForOpen()
        pendingPanelFit?.cancel()
        animateNextFit = false
        panelSizeAnimator.stop()
        hostingView.setFrameSize(hostingView.fittingSize)
        hostingView.layoutSubtreeIfNeeded()
        guard collapsedHeight > 0 else {
            DispatchQueue.main.async { [weak self] in self?.openPanel() }
            return
        }
        let height = model.historyOpen && !model.settingsOpen ? hostingView.fittingSize.height : collapsedHeight
        let size = NSSize(width: 320, height: ceil(height))
        let visible = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? anchor
        let x = min(max(anchor.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        panel.setFrame(NSRect(x: x, y: anchor.minY - 6 - size.height, width: size.width, height: size.height), display: true)
        panel.makeKeyAndOrderFront(nil)
        model.menuOpened()
        updateGuide()
        logPanelState("open")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.logPanelState("open+0.5") }

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let point = NSEvent.mouseLocation
                guard !self.panel.frame.contains(point),
                      !(self.floatingGuide.window.isVisible && self.floatingGuide.window.frame.contains(point)) else { return }
                self.closeUnlessApproving()
            }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            if self?.model.isApproving == true { return event }
            self?.closePanel()
            return nil
        }
    }

    func closePanel() {
        guard panel.isVisible else { return }
        pendingPanelFit?.cancel()
        animateNextFit = false
        panelSizeAnimator.stop()
        model.saveLabel()
        secretInput(in: hostingView)?.endFocus()
        panel.makeFirstResponder(nil)
        floatingGuide.hide()
        panel.orderOut(nil)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        clickMonitor = nil
        keyMonitor = nil
        model.menuClosed()
    }

    func closeUnlessApproving() {
        if !model.isApproving { closePanel() }
    }

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.panel.isVisible, self.model.guideStep == nil,
                  !self.panel.isKeyWindow, !self.floatingGuide.window.isKeyWindow else { return }
            self.closeUnlessApproving()
        }
    }

    func windowDidMove(_ notification: Notification) {
        if notification.object as? NSWindow === panel { updateGuide(animated: false) }
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        if notification.object as? NSWindow === panel { logPanelState("occlusion") }
    }

    func logPanelState(_ tag: String) {
        let clip = panel.contentView
        let msg = "\(tag) visible=\(panel.isVisible) occl=\(panel.occlusionState.contains(.visible)) panel=\(NSStringFromRect(panel.frame)) clip=\(NSStringFromRect(clip?.frame ?? .zero)) host=\(NSStringFromRect(hostingView.frame)) fit=\(NSStringFromSize(hostingView.fittingSize)) collapsed=\(collapsedHeight) hidden=\(hostingView.isHidden) alpha=\(panel.alphaValue) hostLayer=\(hostingView.layer != nil) anim=\(panelSizeAnimator.isAnimating) space=\(panel.isOnActiveSpace)"
        diagLog.notice("\(msg, privacy: .public)")
    }

    func windowDidResize(_ notification: Notification) {
        if notification.object as? NSWindow === panel { updateGuide(animated: false) }
    }

    func updateGuide(animated: Bool = true) {
        guard let floatingGuide else { return }
        guard panel.isVisible, let step = model.guideStep, !model.settingsOpen else { floatingGuide.hide(); return }
        let anchor: NSRect
        if step == .reopen, let button = statusItem.button, let window = button.window {
            anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        } else {
            let target: GuideTarget = step == .label ? .label : (step == .save || step == .prompt ? .action : .input)
            if var rect = guideTargets[target] ?? guideTargets[.input] {
                if !hostingView.isFlipped { rect.origin.y = hostingView.bounds.height - rect.maxY }
                anchor = panel.convertToScreen(hostingView.convert(rect, to: nil))
            } else {
                anchor = NSRect(x: panel.frame.minX + 16, y: panel.frame.maxY - 56, width: 288, height: 40)
            }
        }
        floatingGuide.present(from: panel, anchor: anchor, animated: animated)
    }

    func secretInput(in view: NSView) -> SecretInputView? {
        if let input = view as? SecretInputView { return input }
        return view.subviews.lazy.compactMap { self.secretInput(in: $0) }.first
    }

    func schedulePanelFit(animated: Bool = false) {
        guard panel?.isVisible == true else { return }
        animateNextFit = animateNextFit || animated
        pendingPanelFit?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let animated = self.animateNextFit
            self.animateNextFit = false
            self.pendingPanelFit = nil
            self.fitPanelToContent(animated: animated)
        }
        pendingPanelFit = work
        DispatchQueue.main.async(execute: work)
    }

    func fitPanelToContent(animated: Bool) {
        guard panel.isVisible, collapsedHeight > 0 else { return }
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        if hostingView.frame.size != size { hostingView.setFrameSize(size) }
        logPanelState("fit")
        let height = model.historyOpen && !model.settingsOpen ? size.height : collapsedHeight
        panelSizeAnimator.resize(to: height, animated: animated || panelSizeAnimator.isAnimating)
        updateGuide(animated: animated)
    }
}
