import AppKit
import SwiftUI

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
            .onContinuousHover { phase in
                if case .active = phase, hovering { NSCursor.pointingHand.set() }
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

struct InlinePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct FooterButton: View {
    let systemName: String
    let title: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemName)
                    .font(.system(size: 11, weight: .medium))
                Text(title)
            }
            .font(.caption)
            .foregroundStyle(hovering ? .primary : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(.primary.opacity(hovering ? 0.06 : 0))
            )
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(InlinePressStyle())
        .pointingHandCursor(hovering: $hovering)
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
