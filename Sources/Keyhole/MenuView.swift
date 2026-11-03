import KeyholeCore
import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var model: RefViewModel
    @State private var secret = ""
    @State private var historyOpen = false
    @FocusState private var secretFocused: Bool
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(alignment: .leading, spacing: 12) {
                inputRow
                if let error = model.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                history
                footer
            }
            .padding(14)
        }
        .frame(width: 300)
        .animation(.easeOut(duration: 0.2), value: historyOpen)
        .onAppear {
            model.reload()
            secretFocused = true
        }
        .onReceive(ticker) { _ in model.reload() }
    }

    private var inputRow: some View {
        HStack(spacing: 8) {
            SecureField("시크릿 값", text: $secret)
                .textFieldStyle(.plain)
                .focused($secretFocused)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .glassEffect(.regular, in: Capsule())
            FlashingIconButton(
                icon: secret.isEmpty && model.latest != nil ? "doc.on.clipboard" : "arrow.up",
                size: 34,
                tint: secret.isEmpty ? nil : .accentColor,
                action: primaryAction
            )
            .keyboardShortcut(.defaultAction)
            .disabled(secret.isEmpty && model.latest == nil)
            .help(secret.isEmpty ? "마지막 참조 키 프롬프트 다시 복사" : "저장하고 프롬프트 복사")
        }
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 6) {
            HistoryToggle(count: model.refs.count, open: $historyOpen)
            if historyOpen {
                Group {
                    if model.refs.isEmpty {
                        Text("최근 24시간 안에 만든 참조 키가 없습니다")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if model.refs.count > 6 {
                        ScrollView { rows }.frame(height: 260)
                    } else {
                        rows
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 4) {
            ForEach(model.refs) { ref in
                HistoryRow(ref: ref)
            }
        }
    }

    private var footer: some View {
        HStack {
            Toggle("로그인 시 실행", isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            Spacer()
            Button("종료") { NSApplication.shared.terminate(nil) }
                .buttonStyle(.plain)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private func primaryAction() -> Bool {
        if secret.isEmpty {
            guard let latest = model.latest else { return false }
            model.copy(latest)
            return true
        }
        let saved = model.create(value: secret)
        secret = ""
        return saved
    }
}

private struct HistoryToggle: View {
    let count: Int
    @Binding var open: Bool
    @State private var hovering = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: 6) {
                Text("최근 24시간")
                Text("\(count)").monospacedDigit()
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .rotationEffect(.degrees(open ? 90 : 0))
            }
            .font(.callout)
            .foregroundStyle(hovering ? .primary : .secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor(hovering: $hovering)
    }
}

private struct HistoryRow: View {
    @EnvironmentObject private var model: RefViewModel
    let ref: SecretRef

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ref.token)
                    .font(.system(.caption, design: .monospaced))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                Text(model.remaining(ref))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 4)
            FlashingIconButton(icon: "doc.on.clipboard", size: 26) { model.copy(ref); return true }
                .help("프롬프트 복사")
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }
}
