import Foundation

public actor VRChatAPI {
    public static let baseURL = URL(string: "https://api.vrchat.cloud/api/1/")!

    private let session: URLSession
    private let decoder: JSONDecoder
    private let rateLimiter = RateLimiter(minimumInterval: 0.2)
    private var currentUserId: String?

    public init() {
        let configuration = URLSessionConfiguration.default
        configuration.httpCookieStorage = HTTPCookieStorage.shared
        configuration.httpShouldSetCookies = true
        configuration.httpCookieAcceptPolicy = .always
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60

        self.session = URLSession(configuration: configuration)
        self.decoder = .vrcx
    }

    public func currentUser() async throws -> VRChatUser {
        let data = try await requestData("auth/user")
        let user = try decodeUser(data)
        currentUserId = user.id
        CookieStore.save()
        return user
    }

    public func login(username: String, password: String) async throws -> VRChatUser {
        CookieStore.clear()
        let basic = Data("\(username):\(password)".utf8).base64EncodedString()
        let data = try await requestData("auth/user", basicAuth: basic)
        let user = try decodeUser(data)
        currentUserId = user.id
        CookieStore.save()
        return user
    }

    public func verifyTOTP(code: String) async throws -> VRChatUser {
        try await verifyTwoFactor(path: "auth/twofactorauth/totp/verify", code: code)
    }

    public func verifyEmailOTP(code: String) async throws -> VRChatUser {
        try await verifyTwoFactor(path: "auth/twofactorauth/emailotp/verify", code: code)
    }

    public func verifyRecoveryCode(code: String) async throws -> VRChatUser {
        try await verifyTwoFactor(path: "auth/twofactorauth/otp/verify", code: code)
    }

    private func verifyTwoFactor(path: String, code: String) async throws -> VRChatUser {
        let body = try JSONEncoder().encode(["code": code])
        let _: VerifyResponse = try await request(path, method: "POST", body: body)
        return try await currentUser()
    }

    public func authToken() async throws -> String {
        struct AuthToken: Decodable {
            let ok: Bool
            let token: String
        }
        let response: AuthToken = try await request("auth")
        return response.token
    }

    public func friends() async throws -> [VRChatUser] {
        try await allFriends()
    }

    /// VRChat 的好友接口每页最多 100 条，这里自动翻页，避免好友数超过 100 时被截断。
    public func allFriends() async throws -> [VRChatUser] {
        let pageSize = 100
        var offset = 0
        var result: [VRChatUser] = []

        while true {
            let page: [VRChatUser] = try await request(
                "auth/user/friends",
                query: [
                    URLQueryItem(name: "offline", value: "true"),
                    URLQueryItem(name: "n", value: "\(pageSize)"),
                    URLQueryItem(name: "offset", value: "\(offset)")
                ]
            )

            let existingIDs = Set(result.map(\.id))
            let newCount = page.filter { !existingIDs.contains($0.id) }.count
            result.append(contentsOf: page)

            if page.count < pageSize {
                break
            }

            // 防止接口忽略 offset 时陷入重复拉取。
            if newCount == 0 {
                break
            }

            offset += pageSize
            if offset > 5000 {
                break
            }
        }

        return result
    }

    public func searchWorlds(_ query: String, offset: Int = 0, count: Int = 50) async throws -> [World] {
        var items = [
            URLQueryItem(name: "n", value: "\(count)"),
            URLQueryItem(name: "offset", value: "\(offset)")
        ]
        if !query.isEmpty {
            items.append(URLQueryItem(name: "search", value: query))
        }
        return try await request("worlds", query: items)
    }

    public func world(id: String) async throws -> World {
        try await request("worlds/\(id)")
    }

    public func instance(worldId: String, instanceId: String) async throws -> Instance {
        try await instance(location: "\(worldId):\(instanceId)")
    }

    public func instance(location: String) async throws -> Instance {
        try await request("instances/\(location)")
    }

    public func notifications() async throws -> [VRCNotification] {
        try await request(
            "auth/user/notifications",
            query: [URLQueryItem(name: "n", value: "100")]
        )
    }

    public func markNotificationSeen(id: String) async throws {
        let _: EmptyResponse = try await request(
            "auth/user/notifications/\(id)/see",
            method: "PUT"
        )
    }

    public func acceptFriendRequest(notificationId: String) async throws {
        let _: EmptyResponse = try await request(
            "auth/user/notifications/\(notificationId)/accept",
            method: "PUT"
        )
    }

    public func hideNotification(notificationId: String) async throws {
        let _: EmptyResponse = try await request(
            "auth/user/notifications/\(notificationId)/hide",
            method: "PUT"
        )
    }

    public func deleteFriend(id: String) async throws {
        let _: EmptyResponse = try await request(
            "auth/user/friends/\(id)",
            method: "DELETE"
        )
    }

    public func sendFriendRequest(id: String) async throws {
        let _: EmptyResponse = try await request(
            "user/\(id)/friendRequest",
            method: "POST"
        )
    }

    public func sendInvite(userId: String, instanceId: String) async throws {
        let body = try JSONEncoder().encode(["instanceId": instanceId])
        let _: EmptyResponse = try await request(
            "invite/\(userId)",
            method: "POST",
            body: body
        )
    }

    public func mutualFriends(userId: String) async throws -> [VRChatUser] {
        try await request("users/\(userId)/mutuals/friends")
    }

    public func updateStatus(status: String, description: String) async throws -> VRChatUser {
        guard let currentUserId else {
            throw VRChatAPIError.unauthorized
        }
        let body = try JSONEncoder().encode([
            "status": status,
            "statusDescription": description
        ])
        return try await request("users/\(currentUserId)", method: "PUT", body: body)
    }

    private func decodeUser(_ data: Data) throws -> VRChatUser {
        if
            let twoFactor = try? decoder.decode(TwoFactorResponse.self, from: data),
            let methods = twoFactor.requiresTwoFactorAuth,
            !methods.isEmpty
        {
            throw VRChatAPIError.twoFactorRequired(methods)
        }

        do {
            return try decoder.decode(VRChatUser.self, from: data)
        } catch {
            throw VRChatAPIError.decoding(String(describing: error))
        }
    }

    private func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil,
        basicAuth: String? = nil
    ) async throws -> T {
        let data = try await requestData(
            path,
            method: method,
            query: query,
            body: body,
            basicAuth: basicAuth
        )

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw VRChatAPIError.decoding(String(describing: error))
        }
    }

    private func requestData(
        _ path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil,
        basicAuth: String? = nil
    ) async throws -> Data {
        await rateLimiter.wait()

        guard let relativeURL = URL(string: path, relativeTo: Self.baseURL) else {
            throw VRChatAPIError.invalidURL
        }

        let absoluteURL = relativeURL.absoluteURL

        guard var components = URLComponents(url: absoluteURL, resolvingAgainstBaseURL: false) else {
            throw VRChatAPIError.invalidURL
        }

        if !query.isEmpty {
            components.queryItems = query
        }

        guard let url = components.url else {
            throw VRChatAPIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(
            "VRCX-iOS/0.1.0 (https://github.com/; contact@example.com)",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let basicAuth {
            request.setValue("Basic \(basicAuth)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw VRChatAPIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw VRChatAPIError.network("Invalid response")
        }

        switch http.statusCode {
        case 200..<300:
            return data
        case 401:
            if
                let twoFactor = try? decoder.decode(TwoFactorResponse.self, from: data),
                let methods = twoFactor.requiresTwoFactorAuth,
                !methods.isEmpty
            {
                throw VRChatAPIError.twoFactorRequired(methods)
            }

            if let message = (try? decoder.decode(APIErrorBody.self, from: data))?.error?.message,
               !message.isEmpty {
                throw VRChatAPIError.http(status: 401, message: message)
            }

            throw VRChatAPIError.unauthorized
        case 429:
            let retryAfter: TimeInterval?
            if let value = http.value(forHTTPHeaderField: "Retry-After") {
                retryAfter = Double(value)
            } else {
                retryAfter = nil
            }
            throw VRChatAPIError.rateLimited(retryAfter: retryAfter)
        default:
            let message = (try? decoder.decode(APIErrorBody.self, from: data))?.error?.message
            throw VRChatAPIError.http(status: http.statusCode, message: message)
        }
    }
}

actor RateLimiter {
    private let minimumInterval: TimeInterval
    private var lastRequest: Date = .distantPast

    init(minimumInterval: TimeInterval) {
        self.minimumInterval = minimumInterval
    }

    func wait() async {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastRequest)
        if elapsed < minimumInterval {
            let nanoseconds = UInt64((minimumInterval - elapsed) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
        }
        lastRequest = Date()
    }
}
