import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var session: AppSession

    private var unreadCount: Int {
        session.notifications.filter { $0.seen != true }.count
    }

    var body: some View {
        TabView {
            FriendsView()
                .tabItem {
                    Label("好友", systemImage: "person.2.fill")
                }

            WorldsView()
                .tabItem {
                    Label("世界", systemImage: "globe")
                }

            NotificationsView()
                .tabItem {
                    Label("通知", systemImage: "bell.fill")
                }
                .badge(unreadCount)

            FeedView()
                .tabItem {
                    Label("动态", systemImage: "bolt.fill")
                }

            SettingsView()
                .tabItem {
                    Label("我的", systemImage: "person.crop.circle.fill")
                }
        }
        .alert(
            "出错了",
            isPresented: Binding(
                get: { session.errorMessage != nil },
                set: { if !$0 { session.errorMessage = nil } }
            )
        ) {
            Button("好") {
                session.errorMessage = nil
            }
        } message: {
            Text(session.errorMessage ?? "")
        }
    }
}
