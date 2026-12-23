import SwiftUI

struct RootView: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        Group {
            switch session.authState {
            case .authenticated:
                MainTabView()
            case .needsTwoFactor(_):
                TwoFactorView()
            default:
                LoginView()
            }
        }
        .task {
            await session.restore()
        }
    }
}
