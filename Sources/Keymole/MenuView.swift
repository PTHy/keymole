import KeymoleCore
import SwiftUI

struct MenuView: View {
    var onCollapsedHeightChange: (CGFloat) -> Void = { _ in }
    var onContentHeightChange: (CGFloat) -> Void = { _ in }
    var onGuideTargetChange: (GuideTarget, CGRect) -> Void = { _, _ in }
    @EnvironmentObject private var model: RefViewModel
    @AppStorage("generatorFormat") private var format: SecretFormat = .hex
    @AppStorage("generatorBytes") private var bytes = 32
    @AppStorage(Preferences.lifetimeKey) private var lifetime = RefStore.lifetime
    @AppStorage(Preferences.languageKey) private var language = AppLanguage.system.rawValue
    @State private var showingLabelSaved = false
    @FocusState private var labelFocused: Bool
    @State private var editingLabel = false
    @State private var settingsHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let ticker = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    private var history: [SecretRef] {
        model.refs.filter { $0.token != model.saved?.token }
    }

    var body: some View {
        VStack(spacing: 0) {
            mainContent
                .padding(16)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onCollapsedHeightChange($0) }
            if !model.settingsOpen && !history.isEmpty {
                HistoryList(refs: history)
                    .padding(.horizontal, 16).padding(.top, -10).padding(.bottom, 16)
                    .disabled(!model.historyOpen)
                    .allowsHitTesting(model.historyOpen)
                    .accessibilityHidden(!model.historyOpen)
            }
        }
        .id(language)
        .frame(width: 320, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .coordinateSpace(name: GuideTarget.coordinateSpace)
        .background(PanelBackground())
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onContentHeightChange($0) }
        .onReceive(ticker) { _ in model.reload() }
        .onChange(of: model.saved?.token) {
            labelFocused = false
            editingLabel = false
        }
        .onChange(of: model.historyOpen) { if !model.historyOpen { model.hideValue() } }
        .onChange(of: model.settingsOpen) { if model.settingsOpen { model.hideValue() } }
    }

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.settingsOpen {
                settingsPage
            } else {
                inputSection
                inputStatus
                if !model.guardSecrets {
                    Label(L("2차 승인이 꺼져 있어 새 시크릿은 승인 없이 쓰입니다.", "Approval is off, so new secrets are used without approval."), systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Rectangle().fill(.primary.opacity(0.09)).frame(height: 1)
                footer
            }
        }
    }

    @ViewBuilder
    private var errorText: some View {
        if let error = model.errorMessage {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SecretField(
                text: $model.secret, isRevealed: $model.isRevealed,
                focusToken: model.focusToken, saved: model.saved != nil,
                hasCopiedPrompt: model.hasCopiedPrompt, isDemo: model.guideStep != nil,
                flashToken: model.flashToken,
                onSubmit: { model.saved == nil ? model.submit() : model.copySavedPrompt() },
                guideActionHighlighted: model.guideStep == .save || model.guideStep == .prompt,
                onActionFrameChange: { onGuideTargetChange(.action, $0) }
            )
            .overlay {
                if model.guideStep == .input {
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(.primary.opacity(0.35), lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GuideTarget.coordinateSpace)) } action: { onGuideTargetChange(.input, $0) }
            .zIndex(1)
            ZStack(alignment: .leading) {
                HStack {
                    Button { model.secret = SecretGenerator.generate(format: format, bytes: bytes) } label: {
                        Label(L("값 생성", "Generate"), systemImage: "arrow.clockwise")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .padding(.leading, 12)
                    Spacer()
                }
                .opacity(model.saved == nil ? 1 : 0)
                .allowsHitTesting(model.saved == nil)
                .accessibilityHidden(model.saved != nil)
                labelEditor
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(GuideTarget.coordinateSpace)) } action: { onGuideTargetChange(.label, $0) }
                    .padding(.horizontal, 6)
                    .offset(y: model.saved == nil && !reduceMotion ? -24 : 0)
                    .opacity(model.saved == nil ? 0 : 1)
                    .blur(radius: model.saved == nil && !reduceMotion ? 1 : 0)
                    .allowsHitTesting(model.saved != nil)
                    .accessibilityHidden(model.saved == nil)
                    .disabled(model.saved == nil)
            }
            .frame(height: 32, alignment: .top)
            .clipped()
            .animation(reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.6), value: model.saved != nil)
        }
    }

    @ViewBuilder
    private var inputStatus: some View {
        if let error = model.labelError ?? model.errorMessage {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "exclamationmark.circle").foregroundStyle(.red).frame(width: 16)
                Text(model.labelError == nil ? error : L("이름표 저장 실패. 다시 시도해 주세요.", "Couldn't save the label. Try again."))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help(error)
            }
            .font(.system(size: 11))
            .padding(.horizontal, 12)
            .frame(minHeight: 14, alignment: .top)
        }
    }

    private var labelEditor: some View {
        let registered = !(model.saved?.label.isEmpty ?? true) && !editingLabel
        return HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: registered ? "tag.fill" : "tag")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                if registered, let saved = model.saved {
                    Button {
                        model.label = saved.label
                        editingLabel = true
                        DispatchQueue.main.async { labelFocused = true }
                    } label: {
                        Text(saved.label).lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.guideStep != nil)
                    .help(L("눌러서 이름표 변경", "Click to rename"))
                    .accessibilityHint(L("눌러서 이름표를 바꿉니다", "Click to change the label"))
                    Text(L("저장됨", "Saved"))
                        .font(.system(size: 9)).foregroundStyle(.secondary)
                        .opacity(showingLabelSaved ? 1 : 0)
                        .accessibilityHidden(!showingLabelSaved)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: showingLabelSaved)
                        .task(id: saved.token) {
                            showingLabelSaved = true
                            try? await Task.sleep(for: .milliseconds(1600))
                            guard !Task.isCancelled else { return }
                            showingLabelSaved = false
                        }
                        .onDisappear { showingLabelSaved = false }
                } else {
                    TextField(L("이름표 추가 · 선택", "Add label · optional"), text: $model.label)
                        .textFieldStyle(.plain)
                        .focused($labelFocused)
                        .accessibilityLabel(L("이름표, 선택 사항", "Label, optional"))
                        .onSubmit { saveLabel() }
                        .onChange(of: labelFocused) { _, focused in
                            if !focused { saveLabel() }
                        }
                        .onChange(of: model.label) {
                            guard !((NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false) else { return }
                            if model.label.count > 40 { model.label = String(model.label.prefix(40)) }
                        }
                        .help(L("입력 후 Enter를 누르거나 다른 곳을 누르면 저장됩니다", "Press Enter or click elsewhere to save"))
                }
            }
            .frame(height: 28)
            .overlay(alignment: .bottom) {
                if labelFocused && !registered {
                    Rectangle().fill(.primary.opacity(0.25)).frame(height: 1)
                }
            }
            InputAction(title: L("새 시크릿", "New secret"), icon: "plus", quiet: true, action: model.newSecret)
                .fixedSize()
                .disabled(model.guideStep != nil)
        }
        .font(.system(size: 11))
        .padding(.leading, 10)
        .padding(.trailing, 3)
        .frame(height: 32)
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 14, bottomTrailingRadius: 14)
                .fill(.primary.opacity(0.045))
                .padding(.top, -8)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: registered)
    }

    private func saveLabel() {
        guard !((NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false) else { return }
        if model.saveLabel() || (editingLabel && model.labelError == nil) {
            labelFocused = false
            editingLabel = false
        }
    }

    private var settingsPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 6) {
                FooterButton(systemName: "chevron.left", title: L("돌아가기", "Back")) { model.settingsOpen = false }
                    .padding(.leading, -6)
                Spacer()
                Text("Keymole \(Preferences.version)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            errorText
            SettingsGroup(title: L("보안", "Security")) {
                SettingToggle(
                    title: L("2차 승인", "Approval"),
                    detail: model.isApproving
                        ? L("인증을 기다리고 있습니다.", "Waiting for authentication.")
                        : L("새 시크릿을 쓸 때마다 Touch ID나 암호를 요구합니다. 끌 때도 인증합니다.", "Requires Touch ID or your password each time a new secret is used. Turning it off also requires authentication."),
                    isOn: Binding(get: { model.guardSecrets }, set: { model.setGuardSecrets($0) })
                )
                .disabled(model.isApproving)
                SettingsDivider()
                SettingChoice(title: L("참조 키 유효 시간", "Reference key lifetime"), detail: L("새로 발급하는 참조 키부터 적용합니다.", "Applies to newly issued reference keys.")) {
                    SegmentedChoice(options: RefStore.lifetimeOptions, selection: $lifetime) { Self.title(forLifetime: $0) }
                }
            }
            SettingsGroup(title: L("시크릿 생성", "Secret generation")) {
                SettingChoice(title: L("형식", "Format")) {
                    SegmentedChoice(options: SecretFormat.allCases, selection: $format) { $0.shortTitle }
                }
                SettingsDivider()
                SettingChoice(title: L("길이", "Length"), detail: L("생성되는 값은 \(SecretGenerator.length(format: format, bytes: bytes))자입니다.", "Generated values are \(SecretGenerator.length(format: format, bytes: bytes)) characters.")) {
                    SegmentedChoice(options: SecretGenerator.byteOptions, selection: $bytes) { L("\($0)바이트", "\($0) bytes") }
                }
            }
            SettingsGroup(title: L("언어", "Language")) {
                SegmentedChoice(options: AppLanguage.allCases, selection: Binding(
                    get: { AppLanguage(rawValue: language) ?? .system },
                    set: { AppLanguage.current = $0; language = $0.rawValue }
                )) { option in
                    switch option {
                    case .system: return L("시스템 설정", "System")
                    case .ko: return "한국어"
                    case .en: return "English"
                    }
                }
                .padding(12)
            }
            SettingsGroup(title: L("시스템", "System")) {
                Button(action: model.beginGuide) {
                    Label(L("사용법 다시 보기", "Show guide again"), systemImage: "questionmark.circle")
                        .font(.system(size: 12))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                SettingsDivider()
                SettingToggle(
                    title: L("로그인 시 실행", "Open at login"),
                    detail: L("Mac에 로그인하면 Keymole을 자동으로 실행합니다.", "Opens Keymole automatically when you log in to your Mac."),
                    isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })
                )
                SettingsDivider()
                CLIRow(installed: model.cliInstalled, install: model.installCLI)
                SettingsDivider()
                Button(action: model.quit) {
                    Label(L("Keymole 종료", "Quit Keymole"), systemImage: "power")
                        .font(.system(size: 12))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

            }
        }
    }

    private static func title(forLifetime seconds: TimeInterval) -> String {
        seconds >= 86400 ? L("\(Int(seconds / 86400))일", "\(Int(seconds / 86400))d") : L("\(Int(seconds / 3600))시간", "\(Int(seconds / 3600))h")
    }

    private var footer: some View {
        HStack {
            HistoryHeader(count: history.count, open: $model.historyOpen)
                .disabled(model.guideStep != nil)
            Spacer()
            Button {
                saveLabel()
                model.isRevealed = false
                model.settingsOpen = true
            } label: {
                Image(systemName: "gearshape").font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor(hovering: $settingsHovering)
            .help(L("설정", "Settings")).accessibilityLabel(L("설정", "Settings"))
        }
    }

}

private struct PanelBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

private struct SettingsGroup<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            VStack(alignment: .leading, spacing: 0) { content }
                .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private struct SettingsDivider: View {
    var inset: CGFloat = 12

    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

private struct SettingChoice<Content: View>: View {
    let title: String
    var detail: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.callout)
            content
            if let detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
    }
}

private struct CLIRow: View {
    let installed: Bool
    let install: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L("터미널 명령", "Terminal command"))
                    .font(.callout)
                Text(installed ? L("터미널에서 keymole 명령을 쓸 수 있습니다.", "The keymole command is available in Terminal.") : L("~/.local/bin에 keymole 명령을 설치합니다.", "Installs the keymole command in ~/.local/bin."))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if installed {
                Text(L("설치됨", "Installed"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.green)
            } else {
                Button(action: install) {
                    Text(L("설치", "Install"))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(.primary.opacity(hovering ? 0.14 : 0.08)))
                        .contentShape(Capsule())
                }
                .buttonStyle(InlinePressStyle())
                .pointingHandCursor(hovering: $hovering)
            }
        }
        .padding(12)
    }
}

private struct SecretField: View {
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
                         ? (hasCopiedPrompt ? L("프롬프트 복사 예시", "Prompt copy example") : L("저장 완료 예시", "Save example"))
                         : (hasCopiedPrompt ? L("프롬프트를 복사했습니다", "Prompt copied") : L("저장되었습니다", "Saved")))
                        .font(.system(size: 12))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    SecretInput(
                        placeholder: L("시크릿 값", "Secret value"), text: $text,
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
                    .help(isRevealed ? L("값 숨기기", "Hide value") : L("값 표시", "Show value"))
                    .accessibilityLabel(isRevealed ? L("시크릿 값 숨기기", "Hide secret value") : L("시크릿 값 표시", "Show secret value"))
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
                .help(saved ? L("프롬프트 복사", "Copy prompt") : L("시크릿 저장", "Save secret"))
                .accessibilityLabel(saved ? L("프롬프트 복사", "Copy prompt") : L("시크릿 저장", "Save secret"))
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

private struct InputAction: View {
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

private struct HistoryHeader: View {
    let count: Int
    @Binding var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(L("저장된 키", "Saved keys")).fontWeight(.semibold).foregroundStyle(.primary)
                Text("\(count)").monospacedDigit().foregroundStyle(.secondary)
                if count > 0 {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(open ? 90 : 0))
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: open)
                }
            }
            .font(.system(size: 11))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .pointingHandCursor(isEnabled: count > 0, hovering: $hovering)
        .accessibilityLabel(L("저장된 키 \(count)개", "\(count) saved keys"))
        .accessibilityValue(open ? L("펼쳐짐", "Expanded") : L("접힘", "Collapsed"))
    }
}

private struct HistoryList: View {
    private static let visibleRows = 4
    private static let scrollHeight: CGFloat = 182

    let refs: [SecretRef]

    var body: some View {
        if refs.isEmpty {
            EmptyView()
        } else if refs.count > Self.visibleRows {
            ScrollView { rows }
                .frame(height: Self.scrollHeight)
                .scrollIndicators(.automatic)
                .scrollIndicatorsFlash(onAppear: true)
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(spacing: 2) {
            ForEach(refs) { ref in
                HistoryRow(ref: ref)
            }
        }
    }
}

private struct HistoryRow: View {
    @EnvironmentObject private var model: RefViewModel
    let ref: SecretRef
    @State private var confirming = false
    @State private var resetTask: Task<Void, Never>?
    @State private var renaming = false
    @State private var draft = ""
    @FocusState private var draftFocused: Bool
    @State private var hovering = false

    private var remaining: String {
        let minutes = max(1, Int(ref.expiresAt.timeIntervalSinceNow / 60))
        if minutes >= 60 * 48 { return L("\(minutes / (60 * 24))일 남음", "\(minutes / (60 * 24))d left") }
        if minutes >= 60 { return L("\(minutes / 60)시간 남음", "\(minutes / 60)h left") }
        return L("\(minutes)분 남음", "\(minutes)m left")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if confirming {
                HStack {
                    Text(L("저장된 값과 참조 키를 삭제할까요?", "Delete the stored value and reference key?")).font(.system(size: 10)).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button(L("취소", "Cancel")) { resetTask?.cancel(); confirming = false }
                        .pointingHandCursor()
                    Button(L("삭제", "Delete"), role: .destructive) { resetTask?.cancel(); model.revoke(ref) }
                        .pointingHandCursor()
                }
                .font(.system(size: 11))
                .buttonStyle(.plain)
            }
            if model.revealedToken == ref.token, let value = model.revealedValue {
                VStack(alignment: .leading, spacing: 6) {
                    ScrollView {
                        Text(value)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 54)
                    HStack {
                        Text(L("30초 후 숨겨집니다", "Hides in 30 seconds"))
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                        Spacer()
                        FlashingIconButton(icon: "doc.on.doc", size: 26) { model.copyRevealedValue(ref) }
                            .help(L("실제 값 복사", "Copy real value")).accessibilityLabel(L("실제 값 복사", "Copy real value"))
                    }
                }
                .padding(8)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .frame(minHeight: 44)
        .background(.primary.opacity(hovering ? 0.05 : 0), in: RoundedRectangle(cornerRadius: 8))
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onChange(of: model.historyOpen) {
            if !model.historyOpen {
                resetTask?.cancel()
                confirming = false
            }
        }
    }

    private func commitRename() {
        guard renaming else { return }
        guard !((NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false) else { return }
        renaming = false
        model.rename(ref, to: draft)
    }

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    if ref.isGuarded {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.green)
                            .help(L("사용할 때 승인이 필요합니다", "Requires approval to use"))
                    }
                    if renaming {
                        TextField(L("이름표", "Label"), text: $draft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($draftFocused)
                            .accessibilityLabel(L("이름표", "Label"))
                            .onSubmit { commitRename() }
                            .onExitCommand { renaming = false }
                            .onChange(of: draftFocused) { _, focused in
                                if !focused { commitRename() }
                            }
                            .onChange(of: draft) {
                                if draft.count > 40 { draft = String(draft.prefix(40)) }
                            }
                    } else {
                        Text(ref.displayName)
                            .font(.system(size: 13))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                Text(remaining)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .help(ref.token)
            Spacer(minLength: 4)
            FlashingIconButton(icon: "doc.on.doc", size: 26) { model.copy(ref) }
                .help(L("프롬프트 복사", "Copy prompt"))
                .accessibilityLabel(L("\(ref.displayName) 프롬프트 복사", "Copy prompt for \(ref.displayName)"))
            Menu {
                Button(L("프롬프트 복사", "Copy prompt"), systemImage: "text.bubble") { model.copy(ref) }
                Button(L("이름표 변경", "Rename"), systemImage: "tag") {
                    draft = ref.label
                    renaming = true
                    DispatchQueue.main.async { draftFocused = true }
                }
                Button(model.revealedToken == ref.token ? L("값 숨기기", "Hide value") : L("값 보기 및 복사", "Show and copy value"),
                       systemImage: model.revealedToken == ref.token ? "eye.slash" : "eye") {
                    DispatchQueue.main.async { model.revealValue(ref) }
                }
                .disabled(model.isApproving)
                Divider()
                Button(confirming ? L("삭제 확인", "Confirm delete") : L("값 삭제…", "Delete value…"), systemImage: "trash", role: .destructive) {
                    if confirming {
                        resetTask?.cancel()
                        model.revoke(ref)
                    } else {
                        confirming = true
                        resetTask?.cancel()
                        resetTask = Task {
                            try? await Task.sleep(for: .seconds(5))
                            guard !Task.isCancelled else { return }
                            confirming = false
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .pointingHandCursor()
            .help(L("저장된 키 작업", "Saved key actions")).accessibilityLabel(L("저장된 키 작업", "Saved key actions"))
        }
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

private struct SettingToggle: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool
    @State private var hovering = false

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.callout)
                        .foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 7) {
                    Text(isOn ? L("켜짐", "On") : L("꺼짐", "Off"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isOn ? .green : .secondary)
                    ZStack(alignment: isOn ? .trailing : .leading) {
                        Capsule()
                            .fill(isOn ? Color.green : Color.primary.opacity(0.16))
                        Circle()
                            .fill(.white)
                            .padding(2)
                    }
                    .frame(width: 36, height: 20)
                }
            }
            .padding(12)
            .background(.primary.opacity(hovering ? 0.03 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(InlinePressStyle())
        .pointingHandCursor(hovering: $hovering)
        .animation(.easeOut(duration: 0.15), value: isOn)
        .animation(.easeOut(duration: 0.12), value: hovering)
        .accessibilityLabel(title)
        .accessibilityValue(isOn ? L("켜짐", "On") : L("꺼짐", "Off"))
        .accessibilityAddTraits(.isToggle)
    }
}

private struct SegmentedChoice<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                SegmentButton(title: title(option), selected: option == selection) { selection = option }
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8).fill(.primary.opacity(0.06)))
    }
}

private struct SegmentButton: View {
    let title: String
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(selected ? .semibold : .regular))
                .foregroundStyle(selected ? .primary : .secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.primary.opacity(selected ? 0.14 : (hovering ? 0.06 : 0)))
                )
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(InlinePressStyle())
        .pointingHandCursor(hovering: $hovering)
        .animation(.easeInOut(duration: 0.2), value: selected)
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}
