import KeymoleCore
import SwiftUI

enum GuideStep: Int, CaseIterable {
    case input, save, label, prompt, paste, approval, reopen

    var message: String {
        switch self {
        case .input: return L("API 키를 입력하거나\n‘예시 넣기’를 눌러 시작하세요.", "Enter an API key, or click\n‘Use example’ to get started.", "API キーを入力するか、\n「サンプルを入力」を押してください。", "输入 API 密钥，或点击\n“填入示例”开始。")
        case .save: return L("입력창 오른쪽 저장 버튼을 누르세요.\n키는 이 Mac의 키체인에 보관됩니다.", "Click the save button on the right.\nThe key is kept in this Mac’s Keychain.", "入力欄の右の保存ボタンを押してください。\nキーはこの Mac のキーチェーンに保存されます。", "点击输入框右侧的保存按钮。\n密钥将保存在此 Mac 的钥匙串中。")
        case .label: return L("필요하면 아래에 이름표를 적고\nEnter를 누르거나 다른 곳을 눌러 저장하세요.", "Add a label below if you like,\nthen press Enter or click elsewhere to save.", "必要なら下にラベルを入力し、\nEnter または別の場所をクリックして保存します。", "可在下方填写标签，\n按 Enter 或点击其他位置保存。")
        case .prompt: return L("오른쪽 프롬프트 버튼을 눌러\nAI에게 보낼 내용을 복사하세요.", "Click the prompt button on the right\nto copy what you’ll send to the AI.", "右のプロンプトボタンを押して、\nAI に送る内容をコピーしてください。", "点击右侧的提示词按钮，\n复制要发送给 AI 的内容。")
        case .paste: return L("AI 채팅에 붙여 넣고\n이 키로 할 작업을 요청하세요.", "Paste it into your AI chat and\nask for the task that needs this key.", "AI チャットに貼り付けて、\nこのキーを使う作業を依頼してください。", "粘贴到 AI 聊天中，\n说明需要使用此密钥的任务。")
        case .approval: return L("키를 사용할 때 승인 창이 뜨면,\n요청한 키·작업인지 확인한 뒤 인증하세요.", "When an approval prompt appears, check\nthe key and task before you authenticate.", "認証画面が表示されたらキーと作業を確認し、\n認証してください。", "出现认证提示时，请先确认\n密钥和操作，再进行认证。")
        case .reopen: return L("다시 사용할 때는 메뉴 막대의\nKeymole 아이콘을 눌러 여세요.", "To use it again, click the Keymole\nicon in the menu bar.", "次回はメニューバーの\nKeymole アイコンを押して開きます。", "下次使用时，点击菜单栏中的\nKeymole 图标即可打开。")
        }
    }
}

enum GuideTarget: Hashable {
    case input, action, label
    static let coordinateSpace = "keymolePanel"
}

enum GuideEdge {
    case top, left, right
}

struct OnboardingCoach: View {
    let step: GuideStep
    var edge: GuideEdge = .top
    var tip: CGFloat = 144
    let nextTitle: String
    let canAdvance: Bool
    let previous: () -> Void
    let next: () -> Void
    let skip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("사용 예시", "Example", "使用例", "使用示例") + " · \(step.rawValue + 1) / \(GuideStep.allCases.count)")
                    .foregroundStyle(.secondary)
                Spacer()
                Button(L("건너뛰기", "Skip", "スキップ", "跳过"), action: skip)
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
                    .pointingHandCursor()
            }
            .font(.system(size: 10))

            Text(step.message)
                .font(.system(size: 12, weight: .medium))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(height: 38, alignment: .leading)
                .id(step)
                .transition(.opacity)

            HStack {
                Button(L("이전", "Back", "戻る", "返回"), action: previous)
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .disabled(step == .input)
                Spacer()
                Button(action: next) {
                    HStack(spacing: 5) {
                        Text(nextTitle)
                        Image(systemName: step == .reopen ? "checkmark" : "arrow.right")
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .foregroundStyle(Color(nsColor: .windowBackgroundColor))
                    .background(.primary.opacity(canAdvance ? 0.88 : 0.3), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(QuietIconPressStyle())
                .disabled(!canAdvance)
            }
            .font(.system(size: 11, weight: .medium))
        }
        .padding(14)
        .padding(.top, edge == .top ? 10 : 0)
        .padding(.leading, edge == .left ? 10 : 0)
        .padding(.trailing, edge == .right ? 10 : 0)
        .background {
            CoachBubble(tip: tip, edge: edge)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
        }
        .overlay {
            CoachBubble(tip: tip, edge: edge)
                .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: step)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: tip)
        .accessibilityElement(children: .contain)
    }
}

private struct CoachBubble: InsettableShape {
    var tip: CGFloat
    var edge: GuideEdge
    var insetAmount: CGFloat = 0

    var animatableData: CGFloat {
        get { tip }
        set { tip = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let bounds = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let rect = CGRect(origin: .zero, size: edge == .top ? bounds.size : CGSize(width: bounds.height, height: bounds.width))
        let position = edge == .left ? rect.width - tip : tip
        let top = rect.minY + 10
        let radius: CGFloat = 16
        let tip = min(max(rect.minX + 26, position), rect.maxX - 26)
        let path = Path { path in
            path.move(to: CGPoint(x: rect.minX + radius, y: top))
            path.addLine(to: CGPoint(x: tip - 10, y: top))
            path.addQuadCurve(to: CGPoint(x: tip, y: rect.minY), control: CGPoint(x: tip - 3, y: top))
            path.addQuadCurve(to: CGPoint(x: tip + 10, y: top), control: CGPoint(x: tip + 3, y: top))
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: top))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: top + radius), control: CGPoint(x: rect.maxX, y: top))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: rect.maxX - radius, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - radius), control: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: top + radius))
            path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: top), control: CGPoint(x: rect.minX, y: top))
            path.closeSubpath()
        }
        switch edge {
        case .top:
            return path.offsetBy(dx: bounds.minX, dy: bounds.minY)
        case .right:
            return path.applying(CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: bounds.maxX, ty: bounds.minY))
        case .left:
            return path.applying(CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: bounds.minX, ty: bounds.maxY))
        }
    }

    func inset(by amount: CGFloat) -> some InsettableShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}
