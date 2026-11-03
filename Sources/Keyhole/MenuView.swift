import KeyholeCore
import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var model: RefViewModel
    @State private var secret = ""
    @State private var saved: SecretRef?
    @State private var historyOpen = false
    @State private var settingsOpen = false
    @AppStorage("generatorFormat") private var format: SecretFormat = .hex
    @AppStorage("generatorBytes") private var bytes = 32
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
                if settingsOpen {
                    settings
                        .transition(.opacity)
                }
                footer
            }
            .padding(14)
        }
        .frame(width: 300)
        .background(MenuBarWindowAnchor(onOpen: open, onClose: close))
        .animation(.easeOut(duration: 0.2), value: historyOpen)
        .animation(.easeOut(duration: 0.2), value: settingsOpen)
        .onAppear(perform: open)
        .onReceive(ticker) { _ in model.reload() }
    }

    private var inputRow: some View {
        HStack(spacing: 8) {
            SecretField(
                placeholder: saved == nil ? "시크릿 값" : "저장됨 · 다시 열면 새로 입력",
                text: $secret,
                locked: saved != nil,
                focused: $secretFocused,
                onGenerate: { secret = SecretGenerator.generate(format: format, bytes: bytes) },
                onCopy: { model.copyText(secret) }
            )
            FlashingIconButton(
                icon: saved == nil ? "square.and.arrow.down" : "doc.on.clipboard",
                size: 34,
                active: saved == nil && !secret.isEmpty,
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

    private var settings: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("설정")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack {
                Text("형식")
                Spacer()
                Picker("형식", selection: $format) {
                    ForEach(SecretFormat.allCases) { Text($0.title).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            HStack {
                Text("길이")
                Spacer()
                Picker("길이", selection: $bytes) {
                    ForEach(SecretGenerator.byteOptions, id: \.self) { Text("\($0)바이트").tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }
            Text("생성되는 값: \(SecretGenerator.length(format: format, bytes: bytes))자")
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Divider()
                .padding(.vertical, 2)
            HStack {
                Text("로그인 시 실행")
                Spacer()
                Toggle("로그인 시 실행", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
            }
        }
        .font(.callout)
        .padding(10)
        .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
    }

    private var footer: some View {
        HStack {
            FooterButton(systemName: "gearshape", title: "설정", active: settingsOpen) { settingsOpen.toggle() }
            Spacer()
            FooterButton(systemName: "power", title: "종료") {
                InputSourceGuard.restore()
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, -6)
    }

    private func open() {
        InputSourceGuard.useASCII()
        model.reload()
        secretFocused = true
    }

    private func close() {
        InputSourceGuard.restore()
        secret = ""
        saved = nil
        historyOpen = false
        settingsOpen = false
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

private struct SecretField: View {
    let placeholder: String
    @Binding var text: String
    let locked: Bool
    var focused: FocusState<Bool>.Binding
    let onGenerate: () -> Void
    let onCopy: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: locked ? "checkmark.circle" : "lock")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            SecureField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .focused(focused)
                .disabled(locked)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !locked {
                InlineActionButton(isEmpty: text.isEmpty, onGenerate: onGenerate, onCopy: onCopy)
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 5)
        .frame(height: 34)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(.primary.opacity(hovering && !locked ? 0.09 : 0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.primary.opacity(borderOpacity), lineWidth: 1)
        )
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeOut(duration: 0.12), value: focused.wrappedValue)
    }

    private var borderOpacity: Double {
        if locked { return 0.06 }
        if focused.wrappedValue { return 0.24 }
        return hovering ? 0.14 : 0.09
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

private struct InlineActionButton: View {
    let isEmpty: Bool
    let onGenerate: () -> Void
    let onCopy: () -> Void
    @State private var hovering = false
    @State private var copied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            if isEmpty {
                onGenerate()
            } else {
                onCopy()
                copied = true
                resetTask?.cancel()
                resetTask = Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    guard !Task.isCancelled else { return }
                    copied = false
                }
            }
        } label: {
            Text(isEmpty ? "생성" : (copied ? "복사됨" : "복사"))
                .font(.caption.weight(.semibold))
                .contentTransition(.opacity)
                .foregroundStyle(copied ? .green : .primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(.primary.opacity(hovering ? 0.14 : 0.08)))
                .contentShape(Capsule())
        }
        .buttonStyle(InlinePressStyle())
        .pointingHandCursor(hovering: $hovering)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeInOut(duration: 0.35), value: copied)
        .animation(.easeInOut(duration: 0.35), value: isEmpty)
        .help(isEmpty ? "랜덤 값 생성" : "입력된 값 복사")
    }
}

private struct InlinePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

private struct FooterButton: View {
    let systemName: String
    let title: String
    var active = false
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
            .foregroundStyle(active || hovering ? .primary : .secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(.primary.opacity(active ? 0.08 : (hovering ? 0.06 : 0)))
            )
            .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(InlinePressStyle())
        .pointingHandCursor(hovering: $hovering)
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
