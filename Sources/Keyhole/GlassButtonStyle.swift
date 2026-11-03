import AppKit
import SwiftUI

struct GlassPressButtonStyle<S: Shape>: ButtonStyle {
    var tint: Color?
    var shape: S
    var padding = EdgeInsets()

    func makeBody(configuration: Configuration) -> some View {
        PressBody(configuration: configuration, tint: tint, shape: shape, padding: padding)
    }

    private struct PressBody: View {
        let configuration: Configuration
        let tint: Color?
        let shape: S
        let padding: EdgeInsets
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(padding)
                .contentShape(shape)
                .glassEffect(glass, in: shape)
                .brightness(hovering ? 0.03 : 0)
                .scaleEffect(configuration.isPressed ? 0.95 : 1)
                .opacity(isEnabled ? 1 : 0.4)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.12), value: hovering)
                .pointingHandCursor(isEnabled: isEnabled, hovering: $hovering)
        }

        private var glass: Glass {
            guard let tint else { return .regular }
            return .regular.tint(tint)
        }
    }
}

struct PointingHandCursor: ViewModifier {
    let isEnabled: Bool
    @Binding var hovering: Bool

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                let active = inside && isEnabled
                guard active != hovering else { return }
                hovering = active
                if active { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .onDisappear {
                if hovering { NSCursor.pop() }
            }
    }
}

extension View {
    func pointingHandCursor(isEnabled: Bool = true, hovering: Binding<Bool>) -> some View {
        modifier(PointingHandCursor(isEnabled: isEnabled, hovering: hovering))
    }
}

struct FlashingIconButton: View {
    let icon: String
    var size: CGFloat = 28
    var active = false
    var flashTrigger = 0
    let action: () -> Bool
    @State private var flashing = false
    @State private var resetTask: Task<Void, Never>?

    private var highlighted: Bool { active || flashing }

    var body: some View {
        Button {
            if action() { flash() }
        } label: {
            Image(systemName: flashing ? "checkmark" : icon)
                .font(.system(size: size * 0.42, weight: .semibold))
                .contentTransition(.symbolEffect(.replace, options: .speed(0.6)))
                .foregroundStyle(highlighted ? Color.black : Color.primary)
                .frame(width: size, height: size)
        }
        .buttonStyle(GlassPressButtonStyle(tint: highlighted ? .white.opacity(0.92) : nil, shape: Circle()))
        .animation(.easeInOut(duration: 0.35), value: highlighted)
        .onChange(of: flashTrigger) { flash() }
    }

    private func flash() {
        flashing = true
        resetTask?.cancel()
        resetTask = Task {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            flashing = false
        }
    }
}
