import KeymoleCore
import SwiftUI

struct SettingsGroup<Content: View>: View {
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

struct SettingsDivider: View {
    var inset: CGFloat = 12

    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.08))
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

struct SettingChoice<Content: View>: View {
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

struct CLIRow: View {
    let installed: Bool
    let install: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L("터미널 명령", "Terminal command", "ターミナルコマンド", "终端命令"))
                    .font(.callout)
                Text(installed ? L("터미널에서 keymole 명령을 쓸 수 있습니다.", "The keymole command is available in Terminal.", "ターミナルで keymole コマンドを使えます。", "可在终端中使用 keymole 命令。") : L("~/.local/bin에 keymole 명령을 설치합니다.", "Installs the keymole command in ~/.local/bin.", "~/.local/bin に keymole コマンドをインストールします。", "将 keymole 命令安装到 ~/.local/bin。"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if installed {
                Text(L("설치됨", "Installed", "インストール済み", "已安装"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.green)
            } else {
                Button(action: install) {
                    Text(L("설치", "Install", "インストール", "安装"))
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

struct LLMIntegrationRow: View {
    let installed: Bool
    let install: () -> Void
    @State private var hovering = false
    @State private var showingInfo = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 2) {
                        Text(L("LLM 연동", "LLM integration", "LLM 連携", "LLM 集成"))
                            .font(.callout)
                        Button { showingInfo.toggle() } label: {
                            Image(systemName: showingInfo ? "info.circle.fill" : "info.circle")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .frame(width: 20, height: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help(L("LLM 연동 설명", "About LLM integration", "LLM 連携について", "关于 LLM 集成"))
                        .accessibilityLabel(L("LLM 연동 설명", "About LLM integration", "LLM 連携について", "关于 LLM 集成"))
                    }
                    Text(installed ? L("LLM이 필요할 때 시크릿 입력 창을 띄웁니다.", "LLMs ask for secrets in a secure window.", "LLM が必要なときに入力画面を開きます。", "LLM 会在需要时打开密钥输入窗口。") : L("Claude Code·Codex에 스킬을 설치합니다.", "Adds a skill to Claude Code and Codex.", "Claude Code・Codex にスキルを追加します。", "为 Claude Code 和 Codex 安装技能。"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if installed {
                    Text(L("설치됨", "Installed", "インストール済み", "已安装"))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
                } else {
                    Button(action: install) {
                        Text(L("설치", "Install", "インストール", "安装"))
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
            if showingInfo { info }
        }
        .padding(12)
    }

    var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L(
                "LLM이 시크릿이 필요하면 keymole handoff를 실행합니다. 화면에 입력 창이 뜨고, 입력한 값은 Keychain에만 저장됩니다. LLM은 참조 키와 사용 지침만 받습니다.",
                "When an LLM needs a secret, it runs keymole handoff. A secure window opens on your screen and the value goes only to Keychain. The LLM receives just a reference key and instructions.",
                "LLM がシークレットを必要とすると keymole handoff を実行します。画面に入力欄が開き、値はキーチェーンにのみ保存されます。LLM には参照キーと使用手順だけが渡されます。",
                "LLM 需要密钥时会运行 keymole handoff。屏幕上会打开安全输入窗口，输入值仅保存在钥匙串中。LLM 只会收到引用密钥和使用说明。"
            ))
            .font(.caption)
            Text(L(
                "스킬은 ~/.agents/skills/keymole에 설치되고 ~/.claude/skills에 링크됩니다. 직접 만든 같은 이름의 스킬은 덮어쓰지 않습니다.",
                "The skill goes in ~/.agents/skills/keymole and is linked from ~/.claude/skills. An existing skill you made with the same name is left untouched.",
                "スキルは ~/.agents/skills/keymole に保存し、~/.claude/skills にリンクを作成します。同名のユーザー作成スキルは上書きしません。",
                "技能保存在 ~/.agents/skills/keymole，并在 ~/.claude/skills 中创建链接。不会覆盖您创建的同名技能。"
            ))
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
    }
}

struct SettingToggle: View {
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
                    Text(isOn ? L("켜짐", "On", "オン", "开启") : L("꺼짐", "Off", "オフ", "关闭"))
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
        .accessibilityValue(isOn ? L("켜짐", "On", "オン", "开启") : L("꺼짐", "Off", "オフ", "关闭"))
        .accessibilityAddTraits(.isToggle)
    }
}

struct SegmentedChoice<Value: Hashable>: View {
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

struct SegmentButton: View {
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
