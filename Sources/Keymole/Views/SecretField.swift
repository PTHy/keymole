import KeymoleCore
import SwiftUI

struct SecretField: View {
    @Binding var text: String
    @Binding var isRevealed: Bool
    let focusToken: Int
    let saved: Bool
    let hasCopiedPrompt: Bool
    let isDemo: Bool
    let flashToken: Int
    let onSubmit: () -> Void
    let guideActionHighlighted: Bool
    let onActionFrameChange: (CGRect) -> Void
    @State private var focused = false
    @State private var flashing = false
    @State private var flashTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var showsActions: Bool { saved || !text.isEmpty }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock")
                .font(.system(size: 12)).foregroundStyle(.secondary).frame(width: 16)
            Group {
                if saved {
                    Text(isDemo
                         ? (hasCopiedPrompt ? L("프롬프트 복사 예시", "Prompt copy example", "プロンプトコピーのサンプル", "提示词复制示例") : L("저장 완료 예시", "Save example", "保存のサンプル", "保存示例"))
                         : (hasCopiedPrompt ? L("프롬프트를 복사했습니다", "Prompt copied", "プロンプトをコピーしました", "提示词已复制") : L("저장되었습니다", "Saved", "保存済み", "已保存")))
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    SecretInput(
                        placeholder: L("시크릿 값", "Secret value", "シークレットの値", "密钥值"), text: $text,
                        focusToken: focusToken, isRevealed: isRevealed,
                        isFocused: $focused, onSubmit: onSubmit
                    )
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.trailing, showsActions ? (saved ? 32 : 66) : 0)
        }
        .padding(.leading, 12).padding(.trailing, 6)
        .frame(height: 40)
        .background(.primary.opacity(focused ? 0.09 : 0.06), in: RoundedRectangle(cornerRadius: 11))
        .overlay(alignment: .trailing) {
            HStack(spacing: 6) {
                if !saved {
                    Button { isRevealed.toggle() } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .font(.system(size: 12)).foregroundStyle(.secondary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help(isRevealed ? L("값 숨기기", "Hide value", "値を隠す", "隐藏值") : L("값 표시", "Show value", "値を表示", "显示值"))
                    .accessibilityLabel(isRevealed ? L("시크릿 값 숨기기", "Hide secret value", "シークレットの値を隠す", "隐藏密钥值") : L("시크릿 값 표시", "Show secret value", "シークレットの値を表示", "显示密钥值"))
                }
                Button(action: onSubmit) {
                    ZStack {
                        Image(systemName: saved ? "text.bubble" : "square.and.arrow.down")
                            .contentTransition(.opacity)
                            .opacity(flashing ? 0 : 1)
                        Image(systemName: "checkmark").opacity(flashing ? 1 : 0)
                    }
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: flashing)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: saved)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                        .frame(width: 28, height: 28)
                        .background(Color.primary.opacity(0.88), in: RoundedRectangle(cornerRadius: showsActions ? 8 : 12))
                        .scaleEffect(showsActions ? 1 : 0.9)
                }
                .buttonStyle(QuietIconPressStyle())
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GuideTarget.coordinateSpace)) } action: { onActionFrameChange($0) }
                .overlay {
                    if guideActionHighlighted {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(.primary.opacity(0.4), lineWidth: 1.5)
                            .padding(-3)
                            .allowsHitTesting(false)
                    }
                }
                .help(saved ? L("프롬프트 복사", "Copy prompt", "プロンプトをコピー", "复制提示词") : L("시크릿 저장", "Save secret", "シークレットを保存", "保存密钥"))
                .accessibilityLabel(saved ? L("프롬프트 복사", "Copy prompt", "プロンプトをコピー", "复制提示词") : L("시크릿 저장", "Save secret", "シークレットを保存", "保存密钥"))
            }
            .padding(.trailing, 6)
            .opacity(showsActions ? 1 : 0)
            .blur(radius: showsActions ? 0 : 1)
            .allowsHitTesting(showsActions)
            .accessibilityHidden(!showsActions)
            .animation(reduceMotion ? nil : .easeInOut(duration: showsActions ? 0.64 : 0.85), value: showsActions)
        }
        .onChange(of: text.isEmpty) { if text.isEmpty { isRevealed = false } }
        .onChange(of: flashToken) {
            flashTask?.cancel()
            flashing = true
            flashTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(950))
                guard !Task.isCancelled else { return }
                flashing = false
            }
        }
        .onChange(of: saved) {
            if saved { focused = false }
            if !saved { flashTask?.cancel(); flashing = false }
        }
        .onDisappear { flashTask?.cancel() }
    }
}

struct InputAction: View {
    let title: String
    var icon: String? = nil
    var primary = false
    var enabled = true
    var quiet = false
    var width: CGFloat? = nil
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)) }
                Text(title).font(.system(size: primary ? 12 : 11, weight: .medium))
            }
            .foregroundStyle(primary && enabled ? Color(nsColor: .windowBackgroundColor) : Color.primary.opacity(enabled ? 0.85 : 0.3))
            .padding(.horizontal, primary ? 12 : 9)
            .frame(width: width, height: primary ? 28 : 26)
            .background(Color.primary.opacity(quiet ? 0 : (enabled ? (primary ? (hovering ? 0.78 : 0.88) : 0.075) : 0.035)), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(InlinePressStyle()).disabled(!enabled)
        .pointingHandCursor(isEnabled: enabled, hovering: $hovering)
    }
}
