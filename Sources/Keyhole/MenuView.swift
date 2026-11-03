import KeyholeCore
import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var model: RefViewModel
    @State private var secret = ""
    @State private var saved: SecretRef?
    @State private var historyOpen = false
    @FocusState private var secretFocused: Bool
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var history: [SecretRef] {
        model.refs.filter { $0 != saved }
    }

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
                historySection
                footer
            }
            .padding(14)
        }
        .frame(width: 300)
        .background(MenuBarWindowAnchor())
        .animation(.easeOut(duration: 0.2), value: historyOpen)
        .onAppear {
            model.reload()
            secretFocused = true
        }
        .onReceive(ticker) { _ in model.reload() }
    }

    private var inputRow: some View {
        HStack(spacing: 8) {
            SecureField(saved == nil ? "시크릿 값" : "저장됨 · 다시 열면 새로 입력", text: $secret)
                .textFieldStyle(.plain)
                .focused($secretFocused)
                .disabled(saved != nil)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .glassEffect(.regular, in: Capsule())
            FlashingIconButton(
                icon: saved == nil ? "square.and.arrow.down" : "doc.on.clipboard",
                size: 34,
                tint: saved == nil && !secret.isEmpty ? .accentColor : nil,
                action: primaryAction
            )
            .keyboardShortcut(.defaultAction)
            .disabled(saved == nil && secret.isEmpty)
            .help(saved == nil ? "저장하고 프롬프트 복사" : "프롬프트 다시 복사")
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HistoryToggle(count: history.count, open: $historyOpen)
            if historyOpen {
                Group {
                    if history.isEmpty {
                        Text("최근 24시간 안에 만든 참조 키가 없습니다")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if history.count > 7 {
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
            ForEach(history) { ref in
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
        if let saved {
            model.copy(saved)
            return true
        }
        guard !secret.isEmpty, let ref = model.create(value: secret) else { return false }
        secret = ""
        saved = ref
        return true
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
                Text("\(count)항목").monospacedDigit()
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
            Text(ref.token)
                .font(.system(.caption, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
            Spacer(minLength: 4)
            FlashingIconButton(icon: "doc.on.clipboard", size: 26) { model.copy(ref); return true }
                .help("프롬프트 복사")
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 10)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }
}
