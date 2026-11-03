import KeyholeCore
import SwiftUI

struct MenuView: View {
    @EnvironmentObject private var store: EntryStore
    @AppStorage("copyStyle") private var copyStyle: CopyStyle = .commandAndGuidance
    @State private var namespace = ""
    @State private var name = ""
    @State private var value = ""
    @State private var pendingDelete: EnvchainEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            addForm
            Divider()
            entryList
            if let message = store.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(store.isError ? .red : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            settings
        }
        .padding(14)
        .frame(width: 360)
        .onAppear { store.reload() }
        .confirmationDialog(
            "이 항목을 키체인에서 삭제할까요?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { entry in
            Button("\(entry.namespace) / \(entry.name) 삭제", role: .destructive) {
                store.delete(entry)
            }
        }
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("새 시크릿").font(.headline)
            TextField("네임스페이스 (예: openai)", text: $namespace)
            TextField("환경변수 이름 (예: OPENAI_API_KEY)", text: $name)
            SecureField("값", text: $value)
                .onSubmit(save)
            HStack {
                if store.envchainPath == nil {
                    Text("envchain 미설치: brew install envchain")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                Spacer()
                Button("저장", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(namespace.isEmpty || name.isEmpty || value.isEmpty)
            }
        }
        .textFieldStyle(.roundedBorder)
    }

    private var entryList: some View {
        Group {
            if store.entries.isEmpty {
                Text("저장된 항목이 없습니다").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(store.grouped, id: \.namespace) { group in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(group.namespace)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                ForEach(group.entries) { entry in
                                    row(entry)
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
        }
    }

    private func row(_ entry: EnvchainEntry) -> some View {
        HStack {
            Text(entry.name)
                .font(.system(.body, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer()
            Button {
                store.copy(entry, style: copyStyle)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .help("envchain 참조 복사")
            Button {
                pendingDelete = entry
            } label: {
                Image(systemName: "trash")
            }
            .help("삭제")
        }
        .buttonStyle(.borderless)
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("복사 형식", selection: $copyStyle) {
                ForEach(CopyStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            Toggle("로그인 시 실행", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.setLaunchAtLogin($0) }
            ))
            HStack {
                Spacer()
                Button("종료") { NSApplication.shared.terminate(nil) }
            }
        }
    }

    private func save() {
        guard !namespace.isEmpty, !name.isEmpty, !value.isEmpty else { return }
        let ok = store.save(
            namespace: namespace.trimmingCharacters(in: .whitespaces),
            name: name.trimmingCharacters(in: .whitespaces),
            value: value
        )
        value = ""
        if ok { name = "" }
    }
}
