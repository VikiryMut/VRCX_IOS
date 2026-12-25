import Foundation
import VRCXCore

/// 轻量离线缓存：App 重启或断网时先展示上次的好友/世界/通知。
enum CacheStore {
    private static let currentUserKey = "cache.currentUser"
    private static let friendsKey = "cache.friends"
    private static let worldsKey = "cache.worlds"
    private static let notificationsKey = "cache.notifications"
    private static let favoriteWorldsKey = "cache.favoriteWorlds"
    private static let friendWorldNamesKey = "cache.friendWorldNames"
    private static let memosKey = "cache.memos"

    static func loadCurrentUser() -> VRChatUser? {
        load(VRChatUser.self, key: currentUserKey)
    }

    static func saveCurrentUser(_ user: VRChatUser) {
        save(user, key: currentUserKey)
    }

    static func loadFriends() -> [VRChatUser]? {
        load([VRChatUser].self, key: friendsKey)
    }

    static func saveFriends(_ friends: [VRChatUser]) {
        save(friends, key: friendsKey)
    }

    static func loadWorlds() -> [World]? {
        load([World].self, key: worldsKey)
    }

    static func saveWorlds(_ worlds: [World]) {
        save(worlds, key: worldsKey)
    }

    static func loadNotifications() -> [VRCNotification]? {
        load([VRCNotification].self, key: notificationsKey)
    }

    static func saveNotifications(_ notifications: [VRCNotification]) {
        save(notifications, key: notificationsKey)
    }

    static func loadFavoriteWorlds() -> [World]? {
        load([World].self, key: favoriteWorldsKey)
    }

    static func saveFavoriteWorlds(_ worlds: [World]) {
        save(worlds, key: favoriteWorldsKey)
    }

    static func loadFriendWorldNames() -> [String: String]? {
        load([String: String].self, key: friendWorldNamesKey)
    }

    static func saveFriendWorldNames(_ names: [String: String]) {
        save(names, key: friendWorldNamesKey)
    }

    static func loadMemos() -> [String: String]? {
        load([String: String].self, key: memosKey)
    }

    static func saveMemos(_ memos: [String: String]) {
        save(memos, key: memosKey)
    }

    static func clear() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: currentUserKey)
        defaults.removeObject(forKey: friendsKey)
        defaults.removeObject(forKey: worldsKey)
        defaults.removeObject(forKey: notificationsKey)
        defaults.removeObject(forKey: favoriteWorldsKey)
        defaults.removeObject(forKey: friendWorldNamesKey)
        defaults.removeObject(forKey: memosKey)
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder.vrcx.decode(T.self, from: data)
    }

    private static func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else {
            return
        }
        UserDefaults.standard.set(data, forKey: key)
    }
}
