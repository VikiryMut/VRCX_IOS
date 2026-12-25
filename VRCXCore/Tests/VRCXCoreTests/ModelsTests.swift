import XCTest
@testable import VRCXCore

final class ModelsTests: XCTestCase {
    func testDecodeUser() throws {
        let json = """
        {
          "id": "usr_1",
          "displayName": "Test User",
          "last_platform": "standalonewindows",
          "currentAvatarThumbnailImageUrl": "https://example.com/a.png",
          "location": "wrld_1:123",
          "state": "online"
        }
        """

        let user = try JSONDecoder.vrcx.decode(VRChatUser.self, from: Data(json.utf8))

        XCTAssertEqual(user.id, "usr_1")
        XCTAssertEqual(user.displayName, "Test User")
        XCTAssertEqual(user.lastPlatform ?? "", "standalonewindows")
        XCTAssertTrue(user.isOnline)
    }

    func testDecodeWorld() throws {
        let json = """
        {
          "id": "wrld_1",
          "name": "Test World",
          "authorName": "Author",
          "capacity": 32,
          "favorites": 10,
          "updated_at": "2026-01-01T00:00:00.000Z"
        }
        """

        let world = try JSONDecoder.vrcx.decode(World.self, from: Data(json.utf8))

        XCTAssertEqual(world.id, "wrld_1")
        XCTAssertEqual(world.capacity, 32)
        XCTAssertEqual(world.updatedAt ?? "", "2026-01-01T00:00:00.000Z")
    }

    func testDecodePresenceArrays() throws {
        let json = """
        {
          "id": "usr_me",
          "displayName": "Me",
          "onlineFriends": ["usr_1", "usr_2"],
          "activeFriends": ["usr_3"],
          "offlineFriends": ["usr_4"]
        }
        """

        let user = try JSONDecoder.vrcx.decode(VRChatUser.self, from: Data(json.utf8))

        XCTAssertEqual(user.onlineFriends ?? [], ["usr_1", "usr_2"])
        XCTAssertEqual(user.activeFriends ?? [], ["usr_3"])
        XCTAssertEqual(user.offlineFriends ?? [], ["usr_4"])
    }

    func testOnlineStateWithoutLocation() throws {
        for state in ["online", "active"] {
            let json = """
            {
              "id": "usr_\(state)",
              "displayName": "\(state)",
              "state": "\(state)",
              "location": "offline"
            }
            """
            let user = try JSONDecoder.vrcx.decode(VRChatUser.self, from: Data(json.utf8))
            XCTAssertTrue(user.isOnline, "\(state) should count as online")
        }

        let offlineJSON = """
        {
          "id": "usr_offline",
          "displayName": "Offline",
          "state": "offline",
          "location": "offline"
        }
        """
        let offline = try JSONDecoder.vrcx.decode(VRChatUser.self, from: Data(offlineJSON.utf8))
        XCTAssertFalse(offline.isOnline)
    }

    func testDecodeInstance() throws {
        let json = """
        {
          "id": "wrld_1:123",
          "worldId": "wrld_1",
          "instanceId": "123",
          "type": "public",
          "region": "us",
          "n_users": 12,
          "capacity": 32,
          "full": false
        }
        """

        let instance = try JSONDecoder.vrcx.decode(Instance.self, from: Data(json.utf8))

        XCTAssertEqual(instance.worldId, "wrld_1")
        XCTAssertEqual(instance.nUsers, 12)
        XCTAssertFalse(instance.full ?? true)
    }

    func testDecodeNotification() throws {
        let json = """
        {
          "id": "not_1",
          "type": "friendRequest",
          "senderUserId": "usr_2",
          "senderUsername": "Friend",
          "message": "hello",
          "seen": false,
          "created_at": "2026-01-01T00:00:00.000Z"
        }
        """

        let notification = try JSONDecoder.vrcx.decode(VRCNotification.self, from: Data(json.utf8))

        XCTAssertEqual(notification.type, "friendRequest")
        XCTAssertEqual(notification.senderUserId, "usr_2")
        XCTAssertEqual(notification.createdAt ?? "", "2026-01-01T00:00:00.000Z")
    }
}
