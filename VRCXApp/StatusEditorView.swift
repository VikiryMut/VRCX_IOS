import SwiftUI

struct StatusEditorView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss

    @State private var status = "active"
    @State private var statusDescription = ""
    @State private var isSaving = false

    private let statuses = ["join me", "active", "ask me", "busy", "offline"]

    var body: some View {
        NavigationStack {
            Form {
                Section("状态") {
                    Picker("状态", selection: $status) {
                        ForEach(statuses, id: \.self) { value in
                            Text(value).tag(value)
                        }
                    }

                    TextField("状态描述", text: $statusDescription)
                }

                if let error = session.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Text("VRChat 对状态描述有长度和内容限制；保存失败时请换短一点的内容。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("更改状态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        Task {
                            isSaving = true
                            await session.updateStatus(status: status, description: statusDescription)
                            isSaving = false
                            if session.errorMessage == nil {
                                dismiss()
                            }
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .onAppear {
                status = session.currentUser?.status ?? "active"
                statusDescription = session.currentUser?.statusDescription ?? ""
            }
        }
    }
}
