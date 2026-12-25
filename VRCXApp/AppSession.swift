import Combine
import Foundation
import VRCXCore

@MainActor
final class AppSession: ObservableObject {
    enum AuthState: Equatable {
        case loggedOut
        case loggingIn
        case needsTwoFactor([String])
        case authenticated
    }

    @Published var authState: AuthState = .loggedOut
    @Published var currentUser: VRChatUser?
    @Published var friends: [VRChatUser] = []
    @Published var worlds: [World] = []
    @Published var favoriteWorlds: [World] = []
    @Published var friendWorldNames: [String: String] = [:]
    @Published var memos: [String: String] = [:]
    @Published var notifications: [VRCNotification] = []
    @Published var feed: [FeedItem] = []
    @Published var isLoading = false
    @Published var isLoadingMoreWorlds = false
    @Published var hasMoreWorlds = false
    @Published var errorMessage: String?
    @Published var twoFactorMethods: [String] = []

    private var lastWorldQuery = ""

    private let api = VRChatAPI()
    private let pipeline = PipelineClient()
    private var pipelineTask: Task<Void, Never>?
    private var didRestore = false
    private var onlineFriendIDs: Set<String> = []
    private var activeFriendIDs: Set<String> = []
    private var offlineFriendIDs: Set<String> = []
    private var pendingWorldIDs: Set<String> = []

    init() {
        CookieStore.restore()
        if !CookieStore.isEmpty {
            loadCache()
        }
    }

    private func loadCache() {
        if let user = CacheStore.loadCurrentUser() {
            currentUser = user
            applyPresence(user)
            authState = .authenticated
        }
        if let cachedFriends = CacheStore.loadFriends() {
            friends = cachedFriends
            applyFriendStates()
            rebuildFeed()
        }
        if let cachedWorlds = CacheStore.loadWorlds() {
            worlds = cachedWorlds
        }
        if let cachedFavoriteWorlds = CacheStore.loadFavoriteWorlds() {
            favoriteWorlds = cachedFavoriteWorlds
        }
        if let cachedWorldNames = CacheStore.loadFriendWorldNames() {
            friendWorldNames = cachedWorldNames
        }
        if let cachedMemos = CacheStore.loadMemos() {
            memos = cachedMemos
        }
        if let cachedNotifications = CacheStore.loadNotifications() {
            notifications = cachedNotifications
        }
    }

    func restore() async {
        guard !didRestore else { return }
        didRestore = true
        guard !CookieStore.isEmpty else { return }

        do {
            let user = try await api.currentUser()
            currentUser = user
            CacheStore.saveCurrentUser(user)
            applyPresence(user)
            authState = .authenticated
            await loadFriends()
            startPipeline()
        } catch let error as VRChatAPIError {
            switch error {
            case .twoFactorRequired(let methods):
                twoFactorMethods = methods
                authState = .needsTwoFactor(methods)
            case .unauthorized:
                CookieStore.clear()
                resetAccountData()
                authState = .loggedOut
            case .http(let status, _) where status == 401:
                CookieStore.clear()
                resetAccountData()
                authState = .loggedOut
            default:
                if currentUser == nil {
                    authState = .loggedOut
                }
                errorMessage = error.localizedDescription
            }
        } catch {
            if currentUser == nil {
                authState = .loggedOut
            }
            errorMessage = error.localizedDescription
        }
    }

    func login(username: String, password: String) async {
        authState = .loggingIn
        errorMessage = nil
        twoFactorMethods = []

        do {
            let user = try await api.login(username: username, password: password)
            resetAccountData()
            currentUser = user
            CacheStore.saveCurrentUser(user)
            applyPresence(user)
            authState = .authenticated
            await loadFriends()
            startPipeline()
        } catch let error as VRChatAPIError {
            if case .twoFactorRequired(let methods) = error {
                twoFactorMethods = methods
                authState = .needsTwoFactor(methods)
            } else {
                authState = .loggedOut
                errorMessage = error.localizedDescription
            }
        } catch {
            authState = .loggedOut
            errorMessage = error.localizedDescription
        }
    }

    func verifyTOTP(_ code: String) async {
        await verifyTwoFactor(code: code, method: "totp")
    }

    func verifyTwoFactor(code: String, method: String) async {
        errorMessage = nil

        do {
            let user: VRChatUser
            switch method {
            case "emailOtp":
                user = try await api.verifyEmailOTP(code: code)
            case "otp":
                user = try await api.verifyRecoveryCode(code: code)
            default:
                user = try await api.verifyTOTP(code: code)
            }

            resetAccountData()
            currentUser = user
            CacheStore.saveCurrentUser(user)
            applyPresence(user)
            authState = .authenticated
            await loadFriends()
            startPipeline()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadFriends() async {
        isLoading = true
        defer { isLoading = false }

        do {
            // `/auth/user` 里的 onlineFriends/activeFriends 是好友状态的初始来源；
            // 下拉刷新时也重新取一次，避免登录响应里的状态数组过期。
            if let user = try? await api.currentUser() {
                currentUser = user
                CacheStore.saveCurrentUser(user)
                applyPresence(user)
            }
            friends = try await api.allFriends()
            applyFriendStates()
            rebuildFeed()
            CacheStore.saveFriends(friends)
            await refreshFriendWorldNames()
        } catch let error as VRChatAPIError {
            if case .unauthorized = error {
                CookieStore.clear()
                resetAccountData()
                authState = .loggedOut
            } else if case .http(let status, _) = error, status == 401 {
                CookieStore.clear()
                resetAccountData()
                authState = .loggedOut
            } else {
                errorMessage = error.localizedDescription
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func searchWorlds(_ query: String) async {
        isLoading = true
        defer { isLoading = false }

        lastWorldQuery = query
        do {
            let page = try await api.searchWorlds(query)
            worlds = page
            hasMoreWorlds = page.count >= 50
            CacheStore.saveWorlds(worlds)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadMoreWorlds() async {
        guard hasMoreWorlds, !isLoadingMoreWorlds else { return }

        isLoadingMoreWorlds = true
        defer { isLoadingMoreWorlds = false }

        do {
            let page = try await api.searchWorlds(lastWorldQuery, offset: worlds.count)
            let existingIDs = Set(worlds.map(\.id))
            let newWorlds = page.filter { !existingIDs.contains($0.id) }
            worlds.append(contentsOf: newWorlds)
            hasMoreWorlds = page.count >= 50 && !newWorlds.isEmpty
            CacheStore.saveWorlds(worlds)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func memo(for userId: String) -> String {
        memos[userId] ?? ""
    }

    func setMemo(_ text: String, for userId: String) {
        if text.isEmpty {
            memos.removeValue(forKey: userId)
        } else {
            memos[userId] = text
        }
        CacheStore.saveMemos(memos)
    }

    func isFavorite(_ world: World) -> Bool {
        favoriteWorlds.contains { $0.id == world.id }
    }

    func toggleFavorite(_ world: World) {
        if let index = favoriteWorlds.firstIndex(where: { $0.id == world.id }) {
            favoriteWorlds.remove(at: index)
        } else {
            favoriteWorlds.append(world)
        }
        CacheStore.saveFavoriteWorlds(favoriteWorlds)
    }

    func loadWorld(id: String) async -> World? {
        do {
            return try await api.world(id: id)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func loadInstance(location: String) async -> Instance? {
        do {
            return try await api.instance(location: location)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func updateStatus(status: String, description: String) async {
        errorMessage = nil
        do {
            let user = try await api.updateStatus(status: status, description: description)
            currentUser = user
            CacheStore.saveCurrentUser(user)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadNotifications() async {
        do {
            notifications = try await api.notifications()
            CacheStore.saveNotifications(notifications)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func markNotificationSeen(_ notification: VRCNotification) async {
        do {
            try await api.markNotificationSeen(id: notification.id)
            if let index = notifications.firstIndex(where: { $0.id == notification.id }) {
                notifications[index].seen = true
            }
            CacheStore.saveNotifications(notifications)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func acceptFriendRequest(_ notification: VRCNotification) async {
        do {
            try await api.acceptFriendRequest(notificationId: notification.id)
            notifications.removeAll { $0.id == notification.id }
            CacheStore.saveNotifications(notifications)
            await loadFriends()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func hideNotification(_ notification: VRCNotification) async {
        do {
            try await api.hideNotification(notificationId: notification.id)
            notifications.removeAll { $0.id == notification.id }
            CacheStore.saveNotifications(notifications)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unfriend(_ friend: VRChatUser) async {
        do {
            try await api.deleteFriend(id: friend.id)
            friends.removeAll { $0.id == friend.id }
            rebuildFeed()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func sendInvite(to friend: VRChatUser) async {
        guard
            let location = currentUser?.location,
            location != "offline",
            location != "private"
        else {
            errorMessage = "你当前不在可邀请的实例中。"
            return
        }

        errorMessage = nil
        do {
            try await api.sendInvite(userId: friend.id, instanceId: location)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func mutualFriends(userId: String) async -> [VRChatUser] {
        do {
            return try await api.mutualFriends(userId: userId)
        } catch {
            return []
        }
    }

    func logout() {
        pipelineTask?.cancel()
        pipelineTask = nil

        let pipeline = self.pipeline
        Task { await pipeline.disconnect() }

        CookieStore.clear()
        resetAccountData()
        errorMessage = nil
        twoFactorMethods = []
        authState = .loggedOut
    }

    private func resetAccountData() {
        pipelineTask?.cancel()
        pipelineTask = nil
        let pipeline = self.pipeline
        Task { await pipeline.disconnect() }

        currentUser = nil
        friends = []
        worlds = []
        favoriteWorlds = []
        friendWorldNames = [:]
        memos = [:]
        notifications = []
        feed = []
        hasMoreWorlds = false
        lastWorldQuery = ""
        onlineFriendIDs = []
        activeFriendIDs = []
        offlineFriendIDs = []
        pendingWorldIDs = []
        CacheStore.clear()
    }

    private func startPipeline() {
        pipelineTask?.cancel()
        let api = self.api
        let pipeline = self.pipeline
        pipelineTask = Task { [weak self] in
            guard let token = try? await api.authToken() else { return }

            let stream = await pipeline.events(token: token)
            for await event in stream {
                await self?.handle(event)
            }
        }
    }

    private func handle(_ event: PipelineEvent) {
        switch event {
        case .friendOnline(let friendEvent), .friendLocation(let friendEvent):
            updateFriend(friendEvent, state: "online")
        case .friendActive(let friendEvent):
            updateFriend(friendEvent, state: "active")
        case .friendOffline(let friendEvent):
            updateFriend(friendEvent, state: "offline")
        case .friendUpdate(let user), .friendAdd(let user):
            upsert(user)
        case .friendDelete(let userId):
            friends.removeAll { $0.id == userId }
        case .notification(let notification):
            feed.insert(
                FeedItem(
                    type: .notification,
                    userId: notification.senderUserId ?? "",
                    displayName: notification.senderUsername ?? "通知",
                    detail: notification.message ?? notification.type
                ),
                at: 0
            )
        case .unknown(_):
            break
        }
    }

    private func updateFriend(_ event: FriendEvent, state: String) {
        guard let index = friends.firstIndex(where: { $0.id == event.userId }) else {
            return
        }

        if let user = event.user {
            var updated = user
            updated.state = state
            if updated.location == nil {
                updated.location = event.location
            }
            friends[index] = updated
        } else {
            friends[index].state = state
            if let location = event.location {
                friends[index].location = location
            }
            if let worldId = event.worldId {
                friends[index].worldId = worldId
            }
            if let platform = event.platform {
                friends[index].platform = platform
            }
        }

        let name = friends[index].displayName
        feed.insert(
            FeedItem(
                type: state == "offline" ? .offline : .online,
                userId: event.userId,
                displayName: name,
                detail: event.location ?? state
            ),
            at: 0
        )
        Task { await refreshFriendWorldNames() }
    }

    private func upsert(_ user: VRChatUser) {
        if let index = friends.firstIndex(where: { $0.id == user.id }) {
            friends[index] = user
        } else {
            friends.append(user)
        }
    }

    private func applyPresence(_ user: VRChatUser) {
        onlineFriendIDs = Set(user.onlineFriends ?? [])
        activeFriendIDs = Set(user.activeFriends ?? [])
        offlineFriendIDs = Set(user.offlineFriends ?? [])
    }

    private func applyFriendStates() {
        friends = friends.map { friend in
            var updated = friend
            if activeFriendIDs.contains(friend.id) {
                updated.state = "active"
            } else if onlineFriendIDs.contains(friend.id) {
                updated.state = "online"
            } else if offlineFriendIDs.contains(friend.id) {
                updated.state = "offline"
            }
            return updated
        }
    }

    private func worldID(from location: String?) -> String? {
        guard let location, !location.isEmpty else { return nil }
        let parts = location.split(separator: ":", maxSplits: 1).map(String.init)
        guard let worldID = parts.first, worldID.hasPrefix("wrld_") else { return nil }
        if parts.count > 1, parts[1] == "offline" { return nil }
        return worldID
    }

    func friendWorldName(for friend: VRChatUser) -> String? {
        guard let parsedWorldID = worldID(from: friend.location) else { return nil }
        if let name = friendWorldNames[parsedWorldID], !name.isEmpty {
            return name
        }
        return worlds.first(where: { $0.id == parsedWorldID })?.name
            ?? favoriteWorlds.first(where: { $0.id == parsedWorldID })?.name
    }

    /// VRChat 的 `active` 表示网页/移动端在线，`online` 表示已在游戏客户端中。
    func friendPresenceText(for friend: VRChatUser) -> String {
        switch friend.state?.lowercased() {
        case "active":
            switch friend.platform?.lowercased() {
            case "ios", "android":
                return "手机在线"
            default:
                return "网页在线"
            }
        case "online":
            if let name = friendWorldName(for: friend) {
                return "游戏中 · \(name)"
            }
            return "游戏中"
        case "offline":
            return "离线"
        default:
            if friend.isOnline {
                if let name = friendWorldName(for: friend) {
                    return "游戏中 · \(name)"
                }
                return "在线"
            }
            return "离线"
        }
    }

    /// 只为“游戏中”且位置带 worldId 的好友解析世界名，结果会缓存。
    private func refreshFriendWorldNames() async {
        let ids = Set(friends.compactMap { worldID(from: $0.location) })
        let known = Set(friendWorldNames.keys)
        let missing = ids.subtracting(known).subtracting(pendingWorldIDs)
        guard !missing.isEmpty else { return }

        pendingWorldIDs.formUnion(missing)
        let api = self.api
        await withTaskGroup(of: (String, String?).self) { group in
            for id in missing {
                group.addTask {
                    let world = try? await api.world(id: id)
                    return (id, world?.name)
                }
            }
            for await (id, name) in group {
                pendingWorldIDs.remove(id)
                if let name, !name.isEmpty {
                    friendWorldNames[id] = name
                }
            }
        }
        CacheStore.saveFriendWorldNames(friendWorldNames)
    }

    private func rebuildFeed() {
        feed = friends.compactMap { friend in
            guard let location = friend.location, location != "offline" else {
                return nil
            }
            return FeedItem(
                type: .location,
                userId: friend.id,
                displayName: friend.displayName,
                detail: location
            )
        }
    }
}

struct FeedItem: Identifiable, Hashable {
    enum Kind: String {
        case online
        case offline
        case location
        case notification
    }

    let id = UUID()
    let type: Kind
    let userId: String
    let displayName: String
    let detail: String
    let date = Date()
}
