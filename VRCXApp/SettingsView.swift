import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var session: AppSession
    @State private var showStatusEditor = false

    var body: some View {
        NavigationStack {
            List {
                if let user = session.currentUser {
                    Section {
                        HStack(spacing: 12) {
                            AvatarView(urlString: user.currentAvatarThumbnailImageUrl, size: 52)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.displayName)
                                    .font(.headline)
                                Text(user.status ?? "offline")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("账号") {
                    Button("更改状态") {
                        showStatusEditor = true
                    }

                    Button("退出登录", role: .destructive) {
                        session.logout()
                    }
                }

                Section("关于") {
                    LabeledContent(
                        "版本",
                        value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
                    )

                    Text("非官方 VRChat 客户端，仅使用官方 API。VRCX 代码遵循 MIT 许可证。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showStatusEditor) {
                StatusEditorView()
            }
        }
    }
}
