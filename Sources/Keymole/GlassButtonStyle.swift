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
    @Environment(\.isEnabled) private var controlEnabled

    func body(content: Content) -> some View {
        content
            .onHover { inside in
                let active = inside && isEnabled && controlEnabled
                guard active != hovering else { return }
                hovering = active
                if active { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .onChange(of: isEnabled && controlEnabled) { _, enabled in
                if !enabled && hovering {
                    hovering = false
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if hovering {
                    hovering = false
                    NSCursor.pop()
                }
            }
    }
}

private struct AutomaticPointingHandCursor: ViewModifier {
    @State private var hovering = false

    func body(content: Content) -> some View {
        content.modifier(PointingHandCursor(isEnabled: true, hovering: $hovering))
    }
}

extension View {
    func pointingHandCursor() -> some View {
        modifier(AutomaticPointingHandCursor())
    }

    func pointingHandCursor(isEnabled: Bool = true, hovering: Binding<Bool>) -> some View {
        modifier(PointingHandCursor(isEnabled: isEnabled, hovering: hovering))
    }
}

struct QuietIconPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.black.opacity(configuration.isPressed ? 0.08 : 0))
                    .allowsHitTesting(false)
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
            .pointingHandCursor()
    }
}

struct FlashingIconButton: View {
    let icon: String
    var size: CGFloat = 28
    let action: () -> Bool
    @State private var flashing = false
    @State private var resetTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            if action() { flash() }
        } label: {
            ZStack {
                Image(systemName: icon).opacity(flashing ? 0 : 1)
                Image(systemName: "checkmark").opacity(flashing ? 1 : 0)
            }
            .foregroundStyle(.primary)
            .font(.system(size: size * 0.42, weight: .medium))
            .frame(width: size, height: size)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: flashing)
        }
        .buttonStyle(QuietIconPressStyle())
        .onDisappear {
            resetTask?.cancel()
            flashing = false
        }
    }

    private func flash() {
        flashing = true
        resetTask?.cancel()
        resetTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            flashing = false
        }
    }
}
