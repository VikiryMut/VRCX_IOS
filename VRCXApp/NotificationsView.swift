import SwiftUI
import VRCXCore

struct NotificationsView: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        NavigationStack {
            List(session.notifications) { notification in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(notification.senderUsername ?? notification.type)
                            .font(.headline)
                        if notification.seen != true {
                            Circle()
                                .fill(.blue)
                                .frame(width: 7, height: 7)
                        }
                    }

                    if let message = notification.message, !message.isEmpty {
                        Text(message)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if let createdAt = notification.createdAt {
                        Text(createdAt)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    Task {
                        await session.markNotificationSeen(notification)
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    if notification.type == "friendRequest" {
                        Button("接受") {
                            Task {
                                await session.acceptFriendRequest(notification)
                            }
                        }
                        .tint(.green)

                        Button("忽略", role: .destructive) {
                            Task {
                                await session.hideNotification(notification)
                            }
                        }
                    } else {
                        Button("隐藏", role: .destructive) {
                            Task {
                                await session.hideNotification(notification)
                            }
                        }
                    }
                }
            }
            .navigationTitle("通知")
            .refreshable {
                await session.loadNotifications()
            }
            .task {
                if session.notifications.isEmpty {
                    await session.loadNotifications()
                }
            }
            .overlay {
                if session.notifications.isEmpty {
                    EmptyStateView(
                        title: "没有通知",
                        systemImage: "bell",
                        message: "好友请求、邀请和群组公告会显示在这里"
                    )
                }
            }
        }
    }
}
