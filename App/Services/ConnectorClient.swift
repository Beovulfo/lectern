import Foundation
import PlayerCore
import Security

/// Talks to the Lectern AI connector (connector/ in the repo), a small server that Claude and
/// ChatGPT call. Lectern only ever sends the playlists the person shares, as text; audio stays here.
struct ConnectorClient: Sendable {
    struct Credentials: Codable, Equatable, Sendable {
        let accountID: String
        let deviceSecret: String
    }

    struct PairingCode: Decodable, Sendable {
        let code: String
        let expiresIn: Int

        enum CodingKeys: String, CodingKey {
            case code
            case expiresIn = "expires_in"
        }

        /// "123 456", easier to read out and type.
        var spaced: String { "\(code.prefix(3)) \(code.suffix(3))" }
    }

    struct ShareResult: Decodable, Sendable {
        let usedBytes: Int
        let quotaBytes: Int

        enum CodingKeys: String, CodingKey {
            case usedBytes = "used_bytes"
            case quotaBytes = "quota_bytes"
        }
    }

    struct Status: Decodable, Sendable {
        let usedBytes: Int
        let quotaBytes: Int

        enum CodingKeys: String, CodingKey {
            case usedBytes = "used_bytes"
            case quotaBytes = "quota_bytes"
        }
    }

    /// A refusal the person can act on, with the server's own words ("Too big to share…").
    struct Refusal: LocalizedError {
        let status: Int
        let message: String
        var errorDescription: String? { message }
    }

    let baseURL: URL
    var credentials: Credentials?

    /// The address to paste into Claude or ChatGPT.
    var mcpURL: URL { baseURL.appending(path: "mcp") }

    // MARK: Account

    /// Turns the connector on: a new account, with no name or email.
    func createAccount() async throws -> Credentials {
        struct Created: Decodable {
            let accountID: String
            let deviceSecret: String

            enum CodingKeys: String, CodingKey {
                case accountID = "account_id"
                case deviceSecret = "device_secret"
            }
        }
        let created: Created = try await send("POST", "app/account", authorized: false)
        return Credentials(accountID: created.accountID, deviceSecret: created.deviceSecret)
    }

    func pairingCode() async throws -> PairingCode {
        try await send("POST", "app/pairing-code")
    }

    func deleteAccount() async throws {
        let _: Empty = try await send("DELETE", "app/account")
    }

    func status() async throws -> Status {
        try await send("GET", "app/status")
    }

    // MARK: Sharing

    func share(_ playlist: ConnectorPlaylistUpload, id: String) async throws -> ShareResult {
        try await send("PUT", "app/playlists/\(Self.pathComponent(id))", body: playlist)
    }

    func unshare(playlistID: String) async throws {
        let _: Empty = try await send("DELETE", "app/playlists/\(Self.pathComponent(playlistID))")
    }

    func changes() async throws -> [ConnectorChange] {
        struct Changes: Decodable { let changes: [ConnectorChange] }
        let result: Changes = try await send("GET", "app/changes")
        return result.changes
    }

    func acknowledge(_ applied: [ConnectorChange]) async throws {
        struct Applied: Encodable {
            struct Item: Encodable {
                let episodeID: String
                let version: Int

                enum CodingKeys: String, CodingKey {
                    case version
                    case episodeID = "episode_id"
                }
            }
            let applied: [Item]
        }
        guard !applied.isEmpty else { return }
        let body = Applied(applied: applied.map { .init(episodeID: $0.episodeID, version: $0.version) })
        let _: Empty = try await send("POST", "app/changes/ack", body: body)
    }

    // MARK: Requests

    private struct Empty: Decodable {}

    private static func pathComponent(_ id: String) -> String {
        id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? id
    }

    private func send<Response: Decodable, Body: Encodable>(_ method: String, _ path: String,
                                                            body: Body) async throws -> Response {
        try await perform(method, path, authorized: true, body: try JSONEncoder().encode(body))
    }

    private func send<Response: Decodable>(_ method: String, _ path: String,
                                           authorized: Bool = true) async throws -> Response {
        try await perform(method, path, authorized: authorized, body: nil)
    }

    private func perform<Response: Decodable>(_ method: String, _ path: String, authorized: Bool,
                                              body: Data?) async throws -> Response {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = method
        request.timeoutInterval = 30
        if authorized {
            guard let credentials else { throw Refusal(status: 401, message: "Turn the AI connector on first.") }
            request.setValue("Bearer \(credentials.accountID).\(credentials.deviceSecret)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            struct ServerError: Decodable {
                let error: String?
                let description: String?

                enum CodingKeys: String, CodingKey {
                    case error
                    case description = "error_description"
                }
            }
            let server = try? JSONDecoder().decode(ServerError.self, from: data)
            let message = server?.description ?? server?.error ?? "The AI connector didn't answer (\(status))."
            throw Refusal(status: status, message: status == 401
                ? "This iPhone isn't connected any more. Turn the AI connector on again."
                : message)
        }
        return try JSONDecoder().decode(Response.self, from: data.isEmpty ? Data("{}".utf8) : data)
    }
}

/// The account's credentials, in the Keychain: this device only, never in iCloud backups.
enum ConnectorKeychain {
    private static let service = "io.github.beovulfo.lectern.connector"
    private static let account = "credentials"

    static func load() -> ConnectorClient.Credentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(ConnectorClient.Credentials.self, from: data)
    }

    static func save(_ credentials: ConnectorClient.Credentials) {
        delete()
        guard let data = try? JSONEncoder().encode(credentials) else { return }
        let item: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data,
        ]
        SecItemAdd(item as CFDictionary, nil)
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
