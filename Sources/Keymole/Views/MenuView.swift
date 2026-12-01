import KeymoleCore
import SwiftUI

struct MenuView: View {
    var onCollapsedHeightChange: (CGFloat) -> Void = { _ in }
    var onContentHeightChange: (CGFloat) -> Void = { _ in }
    var onGuideTargetChange: (GuideTarget, CGRect) -> Void = { _, _ in }
    @EnvironmentObject private var model: RefViewModel
    @AppStorage("generatorFormat") private var format: SecretFormat = .hex
    @AppStorage("generatorBytes") private var bytes = 32
    @AppStorage(Preferences.lifetimeKey) private var lifetime = Preferences.defaultLifetime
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
                    Label(L("2차 승인이 꺼져 있어 새 시크릿은 승인 없이 쓰입니다.", "Approval is off, so new secrets are used without approval.", "追加認証が無効です。新しいシークレットは認証なしで使用されます。", "二次认证已关闭，新密钥无需认证即可使用。"), systemImage: "exclamationmark.triangle.fill")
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
                        Label(L("값 생성", "Generate", "値を生成", "生成值"), systemImage: "arrow.clockwise")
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
                Text(model.labelError == nil ? error : L("이름표 저장 실패. 다시 시도해 주세요.", "Couldn't save the label. Try again.", "ラベルを保存できませんでした。もう一度お試しください。", "无法保存标签，请重试。"))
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
                    .pointingHandCursor()
                    .help(L("눌러서 이름표 변경", "Click to rename", "クリックしてラベルを変更", "点击以重命名"))
                    .accessibilityHint(L("눌러서 이름표를 바꿉니다", "Click to change the label", "クリックしてラベルを変更します", "点击以更改标签"))
                    Text(L("저장됨", "Saved", "保存済み", "已保存"))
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
                    TextField(L("이름표 추가 · 선택", "Add label · optional", "ラベルを追加（任意）", "添加标签（可选）"), text: $model.label)
                        .textFieldStyle(.plain)
                        .focused($labelFocused)
                        .accessibilityLabel(L("이름표, 선택 사항", "Label, optional", "ラベル（任意）", "标签（可选）"))
                        .onSubmit { saveLabel() }
                        .onChange(of: labelFocused) { _, focused in
                            if !focused { saveLabel() }
                        }
                        .onChange(of: model.label) {
                            guard !((NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() ?? false) else { return }
                            if model.label.count > 40 { model.label = String(model.label.prefix(40)) }
                        }
                        .help(L("입력 후 Enter를 누르거나 다른 곳을 누르면 저장됩니다", "Press Enter or click elsewhere to save", "Enter または別の場所をクリックして保存します", "按 Enter 或点击其他位置保存"))
                }
            }
            .frame(height: 28)
            .overlay(alignment: .bottom) {
                if labelFocused && !registered {
                    Rectangle().fill(.primary.opacity(0.25)).frame(height: 1)
                }
            }
            InputAction(title: L("새 시크릿", "New secret", "新しいシークレット", "新密钥"), icon: "plus", quiet: true, action: model.newSecret)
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
                FooterButton(systemName: "chevron.left", title: L("돌아가기", "Back", "戻る", "返回")) { model.settingsOpen = false }
                    .padding(.leading, -6)
                Spacer()
                Text("Keymole \(Preferences.version)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            errorText
            SettingsGroup(title: L("보안", "Security", "セキュリティ", "安全")) {
                SettingToggle(
                    title: L("2차 승인", "Approval", "追加認証", "二次认证"),
                    detail: model.isApproving
                        ? L("인증을 기다리고 있습니다.", "Waiting for authentication.", "認証を待っています。", "正在等待认证。")
                        : L("새 시크릿을 쓸 때마다 Touch ID나 암호를 요구합니다. 끌 때도 인증합니다.", "Requires Touch ID or your password each time a new secret is used. Turning it off also requires authentication.", "新しいシークレットの使用時に Touch ID またはパスワードが必要です。無効にする際も認証します。", "每次使用新密钥时都需要 Touch ID 或密码。关闭时也需要认证。"),
                    isOn: Binding(get: { model.guardSecrets }, set: { model.setGuardSecrets($0) })
                )
                .disabled(model.isApproving)
                SettingsDivider()
                SettingChoice(title: L("참조 키 유효 시간", "Reference key lifetime", "参照キーの有効期間", "引用密钥有效期"), detail: L("새로 발급하는 참조 키부터 적용합니다.", "Applies to newly issued reference keys.", "新しく発行する参照キーから適用します。", "仅对新创建的引用密钥生效。")) {
                    SegmentedChoice(options: RefStore.lifetimeOptions, selection: $lifetime) { Self.title(forLifetime: $0) }
                }
            }
            SettingsGroup(title: L("시크릿 생성", "Secret generation", "シークレット生成", "密钥生成")) {
                HStack {
                    Text(L("형식", "Format", "形式", "格式"))
                    Spacer()
                    Picker(L("형식", "Format", "形式", "格式"), selection: $format) {
                        ForEach(SecretFormat.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(width: 112)
                    .pointingHandCursor()
                }
                .font(.callout)
                .padding(12)
                SettingsDivider()
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(L("길이", "Length", "長さ", "长度"))
                        Spacer()
                        Picker(L("길이", "Length", "長さ", "长度"), selection: $bytes) {
                            ForEach(SecretGenerator.byteOptions, id: \.self) { option in
                                Text(L("\(option)바이트", "\(option) bytes", "\(option) バイト", "\(option) 字节")).tag(option)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .controlSize(.small)
                        .frame(width: 112)
                        .pointingHandCursor()
                    }
                    .font(.callout)
                    Text(L("생성되는 값은 \(SecretGenerator.length(format: format, bytes: bytes))자입니다.", "Generated values are \(SecretGenerator.length(format: format, bytes: bytes)) characters.", "生成される値は \(SecretGenerator.length(format: format, bytes: bytes)) 文字です。", "生成的值为 \(SecretGenerator.length(format: format, bytes: bytes)) 个字符。"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
            }
            SettingsGroup(title: L("언어", "Language", "言語", "语言")) {
                HStack {
                    Text(L("표시 언어", "Display language", "表示言語", "显示语言"))
                    Spacer()
                    Picker(L("표시 언어", "Display language", "表示言語", "显示语言"), selection: Binding(
                        get: { AppLanguage(rawValue: language) ?? .system },
                        set: { AppLanguage.current = $0; language = $0.rawValue }
                    )) {
                        ForEach(AppLanguage.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .frame(width: 128)
                    .pointingHandCursor()
                }
                .font(.callout)
                .padding(12)
            }
            SettingsGroup(title: L("시스템", "System", "システム設定", "系统设置")) {
                Button(action: model.beginGuide) {
                    Label(L("사용법 다시 보기", "Show guide again", "使い方をもう一度見る", "重新查看指南"), systemImage: "questionmark.circle")
                        .font(.system(size: 12))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                SettingsDivider()
                SettingToggle(
                    title: L("로그인 시 실행", "Open at login", "ログイン時に起動", "登录时启动"),
                    detail: L("Mac에 로그인하면 Keymole을 자동으로 실행합니다.", "Opens Keymole automatically when you log in to your Mac.", "Mac へのログイン時に Keymole を自動起動します。", "登录 Mac 时自动启动 Keymole。"),
                    isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) })
                )
                SettingsDivider()
                CLIRow(installed: model.cliInstalled, install: model.installCLI)
                SettingsDivider()
                LLMIntegrationRow(installed: model.llmInstalled, install: model.installLLMIntegration)
                SettingsDivider()
                Button(action: model.quit) {
                    Label(L("Keymole 종료", "Quit Keymole", "Keymole を終了", "退出 Keymole"), systemImage: "power")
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
        seconds >= 86400 ? L("\(Int(seconds / 86400))일", "\(Int(seconds / 86400))d", "\(Int(seconds / 86400)) 日", "\(Int(seconds / 86400)) 天") : L("\(Int(seconds / 3600))시간", "\(Int(seconds / 3600))h", "\(Int(seconds / 3600)) 時間", "\(Int(seconds / 3600)) 小时")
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
            .help(L("설정", "Settings", "設定", "设置")).accessibilityLabel(L("설정", "Settings", "設定", "设置"))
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
