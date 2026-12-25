import Foundation

public struct VRChatUser: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var displayName: String
    public var bio: String?
    public var bioLinks: [String]?
    public var currentAvatarImageUrl: String?
    public var currentAvatarThumbnailImageUrl: String?
    public var status: String?
    public var statusDescription: String?
    public var location: String?
    public var worldId: String?
    public var instanceId: String?
    public var platform: String?
    public var lastPlatform: String?
    public var tags: [String]?
    public var isFriend: Bool?
    public var state: String?
    public var lastSeen: String?
    public var dateJoined: String?
    public var onlineFriends: [String]?
    public var activeFriends: [String]?
    public var offlineFriends: [String]?
}

public extension VRChatUser {
    var isOnline: Bool {
        if state == "active" || state == "online" { return true }
        if let state, state == "offline" { return false }
        guard let location else { return false }
        return location != "offline"
    }

    var subtitle: String {
        if let statusDescription, !statusDescription.isEmpty {
            return statusDescription
        }
        if let status, !status.isEmpty {
            return status
        }
        return isOnline ? "Online" : "Offline"
    }
}

public struct World: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var authorName: String?
    public var capacity: Int?
    public var imageUrl: String?
    public var thumbnailImageUrl: String?
    public var description: String?
    public var tags: [String]?
    public var publicationDate: String?
    public var updatedAt: String?
    public var visits: Int?
    public var favorites: Int?
    public var releaseStatus: String?
}

public struct Instance: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var worldId: String
    public var instanceId: String
    public var name: String?
    public var type: String?
    public var region: String?
    public var ownerId: String?
    public var groupId: String?
    public var nUsers: Int?
    public var capacity: Int?
    public var full: Bool?
    public var active: Bool?
}

public struct VRCNotification: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var type: String
    public var senderUserId: String?
    public var senderUsername: String?
    public var message: String?
    public var seen: Bool?
    public var createdAt: String?
}

public enum VRChatAPIError: LocalizedError, Sendable {
    case unauthorized
    case twoFactorRequired([String])
    case rateLimited(retryAfter: TimeInterval?)
    case http(status: Int, message: String?)
    case decoding(String)
    case network(String)
    case invalidURL

    public var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "登录已失效，请重新登录。"
        case .twoFactorRequired:
            return "需要两步验证。"
        case .rateLimited(let retryAfter):
            if let retryAfter {
                return "请求过于频繁，请 \(Int(retryAfter)) 秒后重试。"
            }
            return "请求过于频繁，请稍后再试。"
        case .http(let status, let message):
            return "VRChat API 错误（\(status)）：\(message ?? "未知错误")"
        case .decoding(let message):
            return "数据解析失败：\(message)"
        case .network(let message):
            return "网络错误：\(message)"
        case .invalidURL:
            return "无效的请求地址。"
        }
    }
}

public extension JSONDecoder {
    static var vrcx: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}

struct TwoFactorResponse: Decodable {
    let requiresTwoFactorAuth: [String]?
}

struct APIErrorBody: Decodable {
    struct Detail: Decodable {
        let message: String?
    }
    let error: Detail?
}

struct EmptyResponse: Decodable {}
struct VerifyResponse: Decodable {
    let verified: Bool?
}
