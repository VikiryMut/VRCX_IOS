import SwiftUI

struct FeedView: View {
    @EnvironmentObject private var session: AppSession

    var body: some View {
        NavigationStack {
            List(session.feed) { item in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: icon(for: item.type))
                        .foregroundStyle(color(for: item.type))
                        .frame(width: 22)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.displayName)
                            .font(.subheadline.bold())

                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    Text(item.date, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            .navigationTitle("动态")
            .overlay {
                if session.feed.isEmpty {
                    EmptyStateView(
                        title: "还没有动态",
                        systemImage: "bolt",
                        message: "好友上线、换世界时会显示在这里"
                    )
                }
            }
        }
    }

    private func icon(for type: FeedItem.Kind) -> String {
        switch type {
        case .online:
            return "arrow.up.circle.fill"
        case .offline:
            return "arrow.down.circle.fill"
        case .location:
            return "location.fill"
        case .notification:
            return "bell.fill"
        }
    }

    private func color(for type: FeedItem.Kind) -> Color {
        switch type {
        case .online:
            return .green
        case .offline:
            return .secondary
        case .location:
            return .blue
        case .notification:
            return .orange
        }
    }
}
