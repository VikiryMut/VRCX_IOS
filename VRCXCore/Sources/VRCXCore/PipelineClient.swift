import Foundation

public struct FriendEvent: Codable, Sendable {
    public let userId: String
    public let location: String?
    public let worldId: String?
    public let platform: String?
    public let user: VRChatUser?
}

public enum PipelineEvent: Sendable {
    case friendOnline(FriendEvent)
    case friendOffline(FriendEvent)
    case friendActive(FriendEvent)
    case friendLocation(FriendEvent)
    case friendUpdate(VRChatUser)
    case friendAdd(VRChatUser)
    case friendDelete(userId: String)
    case notification(VRCNotification)
    case unknown(type: String)
}

public actor PipelineClient {
    private var task: URLSessionWebSocketTask?
    private var continuation: AsyncStream<PipelineEvent>.Continuation?
    private var pingTask: Task<Void, Never>?
    private let decoder = JSONDecoder.vrcx

    public init() {}

    public func events(token: String) -> AsyncStream<PipelineEvent> {
        pingTask?.cancel()
        pingTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        self.continuation?.finish()

        let (stream, continuation) = AsyncStream<PipelineEvent>.makeStream()
        self.continuation = continuation
        connect(token: token)
        return stream
    }

    private func connect(token: String) {
        guard
            let encoded = token.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: "wss://pipeline.vrchat.cloud/?auth=\(encoded)")
        else {
            return
        }

        let socket = URLSession.shared.webSocketTask(with: url)
        task = socket
        socket.resume()

        receiveLoop()

        pingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                await self?.ping()
            }
        }
    }

    private func ping() {
        task?.sendPing { _ in }
    }

    private func receiveLoop() {
        guard let socket = task else { return }

        Task { [weak self] in
            do {
                while !Task.isCancelled {
                    let message = try await socket.receive()
                    if case .string(let text) = message {
                        await self?.handle(text)
                    }
                }
            } catch {
                await self?.finish()
            }
        }
    }

    private func finish() {
        continuation?.finish()
    }

    private func handle(_ text: String) {
        guard
            let data = text.data(using: .utf8),
            let envelope = try? decoder.decode(Envelope.self, from: data),
            let content = envelope.content,
            let contentData = content.data(using: .utf8)
        else {
            return
        }

        switch envelope.type {
        case "friend-online":
            if let event = try? decoder.decode(FriendEvent.self, from: contentData) {
                continuation?.yield(.friendOnline(event))
            }
        case "friend-offline":
            if let event = try? decoder.decode(FriendEvent.self, from: contentData) {
                continuation?.yield(.friendOffline(event))
            }
        case "friend-active":
            if let event = try? decoder.decode(FriendEvent.self, from: contentData) {
                continuation?.yield(.friendActive(event))
            }
        case "friend-location":
            if let event = try? decoder.decode(FriendEvent.self, from: contentData) {
                continuation?.yield(.friendLocation(event))
            }
        case "friend-update", "friend-add":
            if let event = try? decoder.decode(FriendEvent.self, from: contentData),
               let user = event.user {
                if envelope.type == "friend-add" {
                    continuation?.yield(.friendAdd(user))
                } else {
                    continuation?.yield(.friendUpdate(user))
                }
            }
        case "friend-delete":
            if let event = try? decoder.decode(DeleteEvent.self, from: contentData) {
                continuation?.yield(.friendDelete(userId: event.userId))
            }
        case "notification":
            if let notification = try? decoder.decode(VRCNotification.self, from: contentData) {
                continuation?.yield(.notification(notification))
            }
        default:
            continuation?.yield(.unknown(type: envelope.type))
        }
    }

    public func disconnect() {
        pingTask?.cancel()
        pingTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        continuation?.finish()
        continuation = nil
    }
}

private struct Envelope: Decodable {
    let type: String
    let content: String?
}

private struct DeleteEvent: Decodable {
    let userId: String
}
