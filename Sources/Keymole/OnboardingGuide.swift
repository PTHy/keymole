import SwiftUI

enum GuideStep: Int, CaseIterable {
    case input, save, label, prompt, paste, approval, reopen

    var message: String {
        switch self {
        case .input: return "실제 API 키 대신\n참조 키를 AI에게 전달하세요."
        case .save: return "저장하면 이 Mac의\n키체인에 안전하게 보관됩니다."
        case .label: return "이름표로 키를 구분하세요.\nEnter나 포커스를 옮기면 저장됩니다."
        case .prompt: return "오른쪽 프롬프트 아이콘을 누르면\n참조 키와 사용법이 복사됩니다."
        case .paste: return "복사한 프롬프트를\n사용 중인 AI 채팅에 붙여 넣으세요."
        case .approval: return "승인 창이 뜨면\n실행할 작업을 확인하세요."
        case .reopen: return "다시 필요할 땐 메뉴 막대의\n두더지 아이콘에서 열어 사용하세요."
        }
    }

    var tip: CGFloat {
        switch self {
        case .save, .prompt: return 266
        case .label: return 60
        default: return 144
        }
    }
}

struct OnboardingCoach: View {
    let step: GuideStep
    let nextTitle: String
    let canAdvance: Bool
    let previous: () -> Void
    let next: () -> Void
    let skip: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("사용법 · \(step.rawValue + 1) / \(GuideStep.allCases.count)")
                    .foregroundStyle(.secondary)
                Spacer()
                Button("건너뛰기", action: skip)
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
                Button("이전", action: previous)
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
        .padding(.top, 10)
        .background {
            CoachBubble(tip: step.tip)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
        }
        .overlay {
            CoachBubble(tip: step.tip)
                .strokeBorder(.primary.opacity(0.1), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: step)
        .accessibilityElement(children: .contain)
    }
}

private struct CoachBubble: InsettableShape {
    var tip: CGFloat
    var insetAmount: CGFloat = 0

    var animatableData: CGFloat {
        get { tip }
        set { tip = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let top = rect.minY + 10
        let radius: CGFloat = 16
        let tip = min(max(rect.minX + 26, self.tip), rect.maxX - 26)
        return Path { path in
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
    }

    func inset(by amount: CGFloat) -> some InsettableShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}
