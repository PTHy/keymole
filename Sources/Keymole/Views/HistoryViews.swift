import KeymoleCore
import SwiftUI

struct HistoryHeader: View {
    let count: Int
    @Binding var open: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hovering = false

    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(L("저장된 키", "Saved keys", "保存済みキー", "已保存的密钥")).fontWeight(.semibold).foregroundStyle(.primary)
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
        .accessibilityLabel(L("저장된 키 \(count)개", "\(count) saved keys", "保存済みキー \(count) 個", "\(count) 个已保存的密钥"))
        .accessibilityValue(open ? L("펼쳐짐", "Expanded", "展開済み", "已展开") : L("접힘", "Collapsed", "折りたたみ済み", "已折叠"))
    }
}

struct HistoryList: View {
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

struct HistoryRow: View {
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
        if minutes >= 60 * 48 { return L("\(minutes / (60 * 24))일 남음", "\(minutes / (60 * 24))d left", "残り \(minutes / (60 * 24)) 日", "剩余 \(minutes / (60 * 24)) 天") }
        if minutes >= 60 { return L("\(minutes / 60)시간 남음", "\(minutes / 60)h left", "残り \(minutes / 60) 時間", "剩余 \(minutes / 60) 小时") }
        return L("\(minutes)분 남음", "\(minutes)m left", "残り \(minutes) 分", "剩余 \(minutes) 分钟")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if confirming {
                HStack {
                    Text(L("저장된 값과 참조 키를 삭제할까요?", "Delete the stored value and reference key?", "保存した値と参照キーを削除しますか？", "删除保存的值和引用密钥？")).font(.system(size: 10)).foregroundStyle(.secondary)
                    Spacer(minLength: 4)
                    Button(L("취소", "Cancel", "キャンセル", "取消")) { resetTask?.cancel(); confirming = false }
                        .pointingHandCursor()
                    Button(L("삭제", "Delete", "削除", "删除"), role: .destructive) { resetTask?.cancel(); model.revoke(ref) }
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
                        Text(L("30초 후 숨겨집니다", "Hides in 30 seconds", "30 秒後に非表示になります", "30 秒后隐藏"))
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                        Spacer()
                        FlashingIconButton(icon: "doc.on.doc", size: 26) { model.copyRevealedValue(ref) }
                            .help(L("실제 값 복사", "Copy real value", "実際の値をコピー", "复制实际值")).accessibilityLabel(L("실제 값 복사", "Copy real value", "実際の値をコピー", "复制实际值"))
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
                            .help(L("사용할 때 승인이 필요합니다", "Requires approval to use", "使用時に認証が必要です", "使用时需要认证"))
                    }
                    if renaming {
                        TextField(L("이름표", "Label", "ラベル", "标签"), text: $draft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($draftFocused)
                            .accessibilityLabel(L("이름표", "Label", "ラベル", "标签"))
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
                .help(L("프롬프트 복사", "Copy prompt", "プロンプトをコピー", "复制提示词"))
                .accessibilityLabel(L("\(ref.displayName) 프롬프트 복사", "Copy prompt for \(ref.displayName)", "\(ref.displayName) のプロンプトをコピー", "复制 \(ref.displayName) 的提示词"))
            Menu {
                Button(L("프롬프트 복사", "Copy prompt", "プロンプトをコピー", "复制提示词"), systemImage: "text.bubble") { model.copy(ref) }
                Button(L("이름표 변경", "Rename", "ラベルを変更", "重命名"), systemImage: "tag") {
                    draft = ref.label
                    renaming = true
                    DispatchQueue.main.async { draftFocused = true }
                }
                Button(model.revealedToken == ref.token ? L("값 숨기기", "Hide value", "値を隠す", "隐藏值") : L("값 보기 및 복사", "Show and copy value", "値を表示してコピー", "显示并复制值"),
                       systemImage: model.revealedToken == ref.token ? "eye.slash" : "eye") {
                    DispatchQueue.main.async { model.revealValue(ref) }
                }
                .disabled(model.isApproving)
                Divider()
                Button(confirming ? L("삭제 확인", "Confirm delete", "削除を確認", "确认删除") : L("값 삭제…", "Delete value…", "値を削除…", "删除值…"), systemImage: "trash", role: .destructive) {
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
            .help(L("저장된 키 작업", "Saved key actions", "保存済みキーの操作", "已保存密钥的操作")).accessibilityLabel(L("저장된 키 작업", "Saved key actions", "保存済みキーの操作", "已保存密钥的操作"))
        }
    }
}
