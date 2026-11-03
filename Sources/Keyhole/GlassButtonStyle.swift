import AppKit
import SwiftUI

struct GlassPressButtonStyle: ButtonStyle {
    var tint: Color?
    var shape: AnyShape = AnyShape(Capsule())
    var padding = EdgeInsets(top: 7, leading: 14, bottom: 7, trailing: 14)

    func makeBody(configuration: Configuration) -> some View {
        PressBody(configuration: configuration, tint: tint, shape: shape, padding: padding)
    }

    private struct PressBody: View {
        let configuration: Configuration
        let tint: Color?
        let shape: AnyShape
        let padding: EdgeInsets
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .padding(padding)
                .contentShape(shape)
                .glassEffect(glass, in: shape)
                .overlay(shape.stroke(.white.opacity(hovering ? 0.35 : 0), lineWidth: 1))
                .scaleEffect(configuration.isPressed ? 0.93 : (hovering ? 1.04 : 1))
                .brightness(configuration.isPressed ? -0.08 : (hovering ? 0.06 : 0))
                .opacity(isEnabled ? 1 : 0.4)
                .animation(.spring(response: 0.22, dampingFraction: 0.65), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: hovering)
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

        private var glass: Glass {
            guard let tint else { return .regular.interactive() }
            return .regular.tint(tint.opacity(hovering ? 0.75 : 0.55)).interactive()
        }
    }
}

struct CopyButton: View {
    let title: String?
    let action: () -> Void
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            action()
            withAnimation(.spring(response: 0.25, dampingFraction: 0.6)) { copied = true }
            resetTask?.cancel()
            resetTask = Task {
                try? await Task.sleep(for: .seconds(1.6))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.2)) { copied = false }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .contentTransition(.symbolEffect(.replace))
                    .fontWeight(.semibold)
                if let title {
                    Text(copied ? "복사됨" : title)
                        .contentTransition(.opacity)
                }
            }
            .foregroundStyle(copied ? .white : .primary)
        }
        .buttonStyle(GlassPressButtonStyle(
            tint: copied ? .green : nil,
            padding: title == nil
                ? EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
                : EdgeInsets(top: 7, leading: 14, bottom: 7, trailing: 14)
        ))
        .help("LLM에 붙여 넣을 프롬프트(참조 키 포함) 복사")
    }
}
