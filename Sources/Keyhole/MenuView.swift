import KeyholeCore
import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var model: RefViewModel
    @State private var label = ""
    @State private var secret = ""
    @State private var historyOpen = false
    @FocusState private var secretFocused: Bool
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            VStack(alignment: .leading, spacing: 14) {
                header
                inputCard
                if let latest = model.latest {
                    resultCard(latest)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                if let error = model.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
                history
                footer
            }
            .padding(16)
        }
        .frame(width: 340)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: model.latest)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: historyOpen)
        .onAppear {
            model.reload()
            secretFocused = true
        }
        .onReceive(ticker) { _ in model.reload() }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "key.horizontal.fill")
                .font(.title3)
                .foregroundStyle(.tint)
            Text("Keyhole").font(.headline)
            Spacer()
            Text("24시간 후 자동 삭제")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var inputCard: some View {
        VStack(spacing: 10) {
            field {
                TextField("이름표 (선택, 예: openai)", text: $label)
            }
            field {
                SecureField("시크릿 값", text: $secret)
                    .focused($secretFocused)
                    .onSubmit(create)
            }
            Button(action: create) {
                Label("참조 키 만들기", systemImage: "wand.and.sparkles")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(.white)
            }
            .buttonStyle(GlassPressButtonStyle(tint: .accentColor))
            .keyboardShortcut(.defaultAction)
            .disabled(secret.isEmpty)
        }
        .padding(12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
    }

    private func field<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private func resultCard(_ ref: SecretRef) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(ref.label.isEmpty ? "새 참조 키" : ref.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(model.remaining(ref))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(ref.token)
                .font(.system(.callout, design: .monospaced).weight(.medium))
                .textSelection(.enabled)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            CopyButton(title: "프롬프트 복사") { model.copy(ref) }
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(12)
        .glassEffect(.regular.tint(.accentColor.opacity(0.12)), in: RoundedRectangle(cornerRadius: 18))
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                historyOpen.toggle()
            } label: {
                HStack {
                    Text("최근 24시간")
                        .fontWeight(.medium)
                    Text("\(model.refs.count)")
                        .font(.caption.monospacedDigit())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1)
                        .background(.primary.opacity(0.1), in: Capsule())
                    Spacer()
                    Image(systemName: "chevron.right")
                        .fontWeight(.semibold)
                        .rotationEffect(.degrees(historyOpen ? 90 : 0))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassPressButtonStyle(
                shape: AnyShape(RoundedRectangle(cornerRadius: 12)),
                padding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
            ))

            if historyOpen {
                Group {
                    if model.refs.isEmpty {
                        Text("최근 24시간 안에 만든 참조 키가 없습니다")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 6)
                    } else if model.refs.count > 6 {
                        ScrollView { rows }.frame(height: 300)
                    } else {
                        rows
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 6) {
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
            .font(.caption)
            Spacer()
            Button("종료") { NSApplication.shared.terminate(nil) }
                .buttonStyle(GlassPressButtonStyle(padding: EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)))
                .font(.caption)
        }
    }

    private func create() {
        guard !secret.isEmpty else { return }
        if model.create(value: secret, label: label) {
            label = ""
        }
        secret = ""
    }
}

private struct HistoryRow: View {
    @EnvironmentObject private var model: RefViewModel
    let ref: SecretRef
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(ref.label.isEmpty ? "이름표 없음" : ref.label)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(ref.label.isEmpty ? .secondary : .primary)
                Text(ref.token)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                Text(model.remaining(ref))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 4)
            CopyButton(title: nil) { model.copy(ref) }
            Button {
                model.revoke(ref)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(hovering ? .red : .secondary)
            }
            .buttonStyle(GlassPressButtonStyle(padding: EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)))
            .help("지금 폐기")
        }
        .padding(10)
        .background(.primary.opacity(hovering ? 0.08 : 0.04), in: RoundedRectangle(cornerRadius: 12))
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}
