import Foundation

public enum CookieStore {
    private static let key = "vrchat.cookies"

    private struct Record: Codable {
        let name: String
        let value: String
        let domain: String
        let path: String
        let expiresDate: Date?
        let isSecure: Bool
        let isHTTPOnly: Bool
    }

    public static var isEmpty: Bool {
        (HTTPCookieStorage.shared.cookies ?? []).isEmpty
    }

    public static func save() {
        let cookies = HTTPCookieStorage.shared.cookies ?? []
        let records = cookies.map { cookie in
            Record(
                name: cookie.name,
                value: cookie.value,
                domain: cookie.domain,
                path: cookie.path,
                expiresDate: cookie.expiresDate,
                isSecure: cookie.isSecure,
                isHTTPOnly: cookie.isHTTPOnly
            )
        }

        guard let data = try? JSONEncoder().encode(records) else { return }
        try? KeychainStore.save(data, for: key)
    }

    public static func restore() {
        guard
            let data = try? KeychainStore.load(for: key),
            let records = try? JSONDecoder().decode([Record].self, from: data)
        else {
            return
        }

        for record in records {
            var properties: [HTTPCookiePropertyKey: Any] = [
                .name: record.name,
                .value: record.value,
                .domain: record.domain,
                .path: record.path
            ]

            if let expiresDate = record.expiresDate {
                properties[.expires] = expiresDate
            }
            if record.isSecure {
                properties[.secure] = "TRUE"
            }
            if record.isHTTPOnly {
                properties[HTTPCookiePropertyKey(rawValue: "HttpOnly")] = "TRUE"
            }

            if let cookie = HTTPCookie(properties: properties) {
                HTTPCookieStorage.shared.setCookie(cookie)
            }
        }
    }

    public static func clear() {
        KeychainStore.delete(for: key)
        HTTPCookieStorage.shared.cookies?.forEach { cookie in
            HTTPCookieStorage.shared.deleteCookie(cookie)
        }
    }
}
