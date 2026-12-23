import SwiftUI
import UIKit
import VRCXCore

struct WorldsView: View {
    private enum Scope: String, CaseIterable, Hashable {
        case search = "搜索"
        case favorites = "收藏"
    }

    @EnvironmentObject private var session: AppSession
    @State private var query = ""
    @State private var scope: Scope = .search

    private var displayedWorlds: [World] {
        scope == .search ? session.worlds : session.favoriteWorlds
    }

    var body: some View {
        NavigationStack {
            List(displayedWorlds) { world in
                NavigationLink(value: world) {
                    WorldRow(world: world)
                }
            }
            .navigationTitle("世界")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("范围", selection: $scope) {
                        ForEach(Scope.allCases, id: \.self) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                }
            }
            .searchable(text: $query, prompt: "搜索世界")
            .onSubmit(of: .search) {
                guard scope == .search else { return }
                Task {
                    await session.searchWorlds(query)
                }
            }
            .refreshable {
                guard scope == .search else { return }
                await session.searchWorlds(query)
            }
            .task {
                if session.worlds.isEmpty && scope == .search {
                    await session.searchWorlds("")
                }
            }
            .navigationDestination(for: World.self) { world in
                WorldDetailView(world: world)
            }
            .overlay {
                if displayedWorlds.isEmpty && session.isLoading {
                    ProgressView()
                } else if displayedWorlds.isEmpty {
                    EmptyStateView(
                        title: scope == .search ? "没有结果" : "还没有收藏",
                        systemImage: scope == .search ? "globe" : "star",
                        message: scope == .search ? "换个关键词试试" : "在世界详情里点星标收藏"
                    )
                }
            }
            .safeAreaInset(edge: .bottom) {
                if scope == .search && session.hasMoreWorlds {
                    Button {
                        Task {
                            await session.loadMoreWorlds()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if session.isLoadingMoreWorlds {
                                ProgressView()
                            }
                            Text("加载更多世界")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.horizontal)
                    .padding(.bottom, 4)
                    .background(.ultraThinMaterial)
                }
            }
        }
    }
}

struct WorldRow: View {
    let world: World

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: world.thumbnailImageUrl ?? world.imageUrl ?? "")) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                default:
                    Color.secondary.opacity(0.15)
                }
            }
            .frame(width: 64, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(world.name)
                    .font(.headline)
                    .lineLimit(1)

                Text(world.authorName ?? "未知作者")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let capacity = world.capacity {
                    Text("容量 \(capacity)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct WorldDetailView: View {
    @EnvironmentObject private var session: AppSession
    let world: World

    @State private var detail: World?

    private var display: World {
        detail ?? world
    }

    var body: some View {
        List {
            Section {
                AsyncImage(url: URL(string: display.imageUrl ?? display.thumbnailImageUrl ?? "")) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Color.secondary.opacity(0.15)
                    }
                }
                .frame(height: 200)
                .clipped()
                .listRowInsets(EdgeInsets())
            }

            Section {
                Text(display.name)
                    .font(.title2.bold())

                if let author = display.authorName {
                    Text("作者：\(author)")
                        .foregroundStyle(.secondary)
                }
                if let capacity = display.capacity {
                    Text("容量：\(capacity)")
                }
                if let favorites = display.favorites {
                    Text("收藏：\(favorites)")
                }
            }

            if let description = display.description, !description.isEmpty {
                Section("简介") {
                    Text(description)
                }
            }

            if let tags = display.tags, !tags.isEmpty {
                Section("标签") {
                    Text(tags.joined(separator: " · "))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                if let url = URL(string: "https://vrchat.com/home/world/\(display.id)") {
                    Link("在 VRChat 网站打开", destination: url)
                }

                Button("复制世界 ID") {
                    UIPasteboard.general.string = display.id
                }
            }
        }
        .navigationTitle(display.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    session.toggleFavorite(display)
                } label: {
                    Image(systemName: session.isFavorite(display) ? "star.fill" : "star")
                }
                .accessibilityLabel(Text(session.isFavorite(display) ? "取消收藏" : "收藏"))
            }
        }
        .task {
            if detail == nil {
                detail = await session.loadWorld(id: world.id)
            }
        }
    }
}
