import SwiftUI
import UIKit
import VRCXCore

struct FriendsView: View {
    @EnvironmentObject private var session: AppSession
    @State private var query = ""

    private var filtered: [VRChatUser] {
        guard !query.isEmpty else { return session.friends }
        return session.friends.filter {
            $0.displayName.localizedCaseInsensitiveContains(query)
        }
    }

    private var online: [VRChatUser] {
        filtered.filter { $0.isOnline }
    }

    private var offline: [VRChatUser] {
        filtered.filter { !$0.isOnline }
    }

    var body: some View {
        NavigationStack {
            List {
                if !online.isEmpty {
                    Section("在线 \(online.count)") {
                        ForEach(online) { friend in
                            NavigationLink(value: friend) {
                                FriendRow(friend: friend)
                            }
                        }
                    }
                }

                if !offline.isEmpty {
                    Section("离线 \(offline.count)") {
                        ForEach(offline) { friend in
                            NavigationLink(value: friend) {
                                FriendRow(friend: friend)
                            }
                        }
                    }
                }
            }
            .navigationTitle("好友")
            .searchable(text: $query, prompt: "搜索好友")
            .refreshable {
                await session.loadFriends()
            }
            .navigationDestination(for: VRChatUser.self) { friend in
                FriendDetailView(friend: friend)
            }
            .overlay {
                if session.friends.isEmpty && session.isLoading {
                    ProgressView()
                } else if session.friends.isEmpty, let error = session.errorMessage {
                    EmptyStateView(
                        title: "加载好友失败",
                        systemImage: "exclamationmark.triangle",
                        message: error
                    )
                } else if session.friends.isEmpty {
                    EmptyStateView(
                        title: "还没有好友",
                        systemImage: "person.2",
                        message: "登录后会自动同步好友列表"
                    )
                }
            }
        }
    }
}

struct FriendRow: View {
    @EnvironmentObject private var session: AppSession
    let friend: VRChatUser

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(urlString: friend.currentAvatarThumbnailImageUrl, size: 44)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(friend.displayName)
                        .font(.headline)
                    if friend.isOnline {
                        Circle()
                            .fill(.green)
                            .frame(width: 7, height: 7)
                    }
                }

                Text(session.friendPresenceText(for: friend))
                    .font(.caption)
                    .foregroundStyle(friend.isOnline ? .green : .secondary)
                    .lineLimit(1)

                if let description = friend.statusDescription, !description.isEmpty {
                    Text(description)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct AvatarView: View {
    let urlString: String?
    let size: CGFloat

    var body: some View {
        Group {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Color.secondary.opacity(0.15)
                    }
                }
            } else {
                Color.secondary.opacity(0.15)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }
}

struct FriendDetailView: View {
    @EnvironmentObject private var session: AppSession
    let friend: VRChatUser

    @State private var showUnfriendConfirm = false
    @State private var mutuals: [VRChatUser] = []
    @State private var memo = ""

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    AvatarView(urlString: friend.currentAvatarThumbnailImageUrl, size: 72)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(friend.displayName)
                            .font(.title2.bold())

                        Text(session.friendPresenceText(for: friend))
                            .foregroundStyle(friend.isOnline ? .green : .secondary)

                        if let description = friend.statusDescription, !description.isEmpty {
                            Text(description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }

                        if let worldName = session.friendWorldName(for: friend) {
                            Text("世界：\(worldName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            if let bio = friend.bio, !bio.isEmpty {
                Section("简介") {
                    Text(bio)
                }
            }

            Section("备注") {
                TextEditor(text: $memo)
                    .frame(minHeight: 70)

                Button("保存备注") {
                    session.setMemo(memo, for: friend.id)
                }
            }

            if !mutuals.isEmpty {
                Section("共同好友 \(mutuals.count)") {
                    ForEach(Array(mutuals.prefix(10))) { user in
                        NavigationLink(value: user) {
                            HStack(spacing: 10) {
                                AvatarView(urlString: user.currentAvatarThumbnailImageUrl, size: 32)
                                Text(user.displayName)
                            }
                        }
                    }
                }
            }

            Section("账号") {
                LabeledContent("用户 ID", value: friend.id)
                if let platform = friend.platform {
                    LabeledContent("平台", value: platform)
                }
                if let lastSeen = friend.lastSeen {
                    LabeledContent("最后在线", value: lastSeen)
                }
                if let joined = friend.dateJoined {
                    LabeledContent("加入时间", value: joined)
                }
            }

            Section {
                if let location = friend.location,
                   location != "offline",
                   location != "private",
                   location.contains(":") {
                    NavigationLink("查看当前实例") {
                        InstanceDetailView(location: location)
                    }
                }

                Button("邀请到我所在实例") {
                    Task {
                        await session.sendInvite(to: friend)
                    }
                }

                Button("复制用户 ID") {
                    UIPasteboard.general.string = friend.id
                }

                Button("删除好友", role: .destructive) {
                    showUnfriendConfirm = true
                }
            }
        }
        .navigationTitle(friend.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "确定删除好友？",
            isPresented: $showUnfriendConfirm,
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) {
                Task {
                    await session.unfriend(friend)
                }
            }
            Button("取消", role: .cancel) {}
        }
        .task {
            memo = session.memo(for: friend.id)
            mutuals = await session.mutualFriends(userId: friend.id)
        }
    }
}
