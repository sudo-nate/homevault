import Foundation
import HomeVaultKit

/// What can go wrong talking to Home Assistant. Each case carries the
/// sentence the New Devices empty state and Settings show, so the app
/// never shows a raw error or an alert.
enum HomeAssistantError: Error, Sendable {
    case invalidHost
    case unreachable
    case unauthorized
    case timeout
    case unexpected(String)

    var reason: String {
        switch self {
        case .invalidHost:
            "That Home Assistant host does not look like a host. Try homeassistant.local:8123."
        case .unreachable:
            "Could not reach Home Assistant. Check the host and that Home Assistant is running on your network."
        case .unauthorized:
            "Home Assistant rejected the token. Create a new long-lived access token in Home Assistant and paste it in Settings."
        case .timeout:
            "Home Assistant did not answer in time. Try again."
        case .unexpected(let detail):
            "Home Assistant answered in a way the app did not expect (\(detail))."
        }
    }
}

/// Talks to Home Assistant's WebSocket API and nothing else. The REST
/// device registry is not available on this Home Assistant version, so
/// discovery lists the device, area, and entity registries over the socket
/// and hands the decoded records to `HomeAssistantMapper`.
final class HomeAssistantClient: Sendable {
    struct ConnectionInfo: Sendable {
        let devices: Int
        let areas: Int
        let entities: Int
    }

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    /// The full discovery run: authenticate, list the three registries.
    func fetchSnapshot(host: String, token: String) async throws -> HomeAssistantSnapshot {
        guard let url = HomeAssistantURL.webSocketURL(host: host) else {
            throw HomeAssistantError.invalidHost
        }
        return try await withTimeout(seconds: 20) {
            let socket = try await Self.connect(url: url, token: token, session: self.session)
            defer { socket.cancel(with: .normalClosure, reason: nil) }
            let devices = try await Self.list(HADevice.self, id: 1, type: "config/device_registry/list", on: socket)
            let areas = try await Self.list(HAArea.self, id: 2, type: "config/area_registry/list", on: socket)
            let entities = try await Self.list(HAEntity.self, id: 3, type: "config/entity_registry/list", on: socket)
            return HomeAssistantSnapshot(devices: devices, areas: areas, entities: entities)
        }
    }

    /// A Settings check: authenticate and count what came back.
    func testConnection(host: String, token: String) async throws -> ConnectionInfo {
        let snapshot = try await fetchSnapshot(host: host, token: token)
        return ConnectionInfo(devices: snapshot.devices.count, areas: snapshot.areas.count,
                              entities: snapshot.entities.count)
    }

    // MARK: - WebSocket

    private static func connect(url: URL, token: String, session: URLSession) async throws -> URLSessionWebSocketTask {
        let socket = session.webSocketTask(with: url)
        socket.resume()
        do {
            let first = try await socket.receive()
            guard case .string(let text) = first,
                  let data = text.data(using: .utf8),
                  let hello = try? JSONDecoder().decode(HelloMessage.self, from: data),
                  hello.type == "auth_required" else {
                throw HomeAssistantError.unexpected("no auth request")
            }
            try await send(["type": "auth", "access_token": token], on: socket)
            let second = try await socket.receive()
            guard case .string(let authText) = second,
                  let authData = authText.data(using: .utf8),
                  let auth = try? JSONDecoder().decode(AuthMessage.self, from: authData) else {
                throw HomeAssistantError.unexpected("no auth answer")
            }
            switch auth.type {
            case "auth_ok": return socket
            case "auth_invalid": throw HomeAssistantError.unauthorized
            default: throw HomeAssistantError.unexpected("auth \(auth.type)")
            }
        } catch let error as HomeAssistantError {
            socket.cancel(with: .abnormalClosure, reason: nil)
            throw error
        } catch {
            socket.cancel(with: .abnormalClosure, reason: nil)
            throw HomeAssistantError.unreachable
        }
    }

    private static func list<T: Decodable>(_ type: T.Type, id: Int, type messageType: String,
                                           on socket: URLSessionWebSocketTask) async throws -> [T] {
        try await send(["type": messageType, "id": id], on: socket)
        while true {
            let message = try await socket.receive()
            guard case .string(let text) = message,
                  let data = text.data(using: .utf8),
                  let envelope = try? JSONDecoder().decode(ResultEnvelope<T>.self, from: data) else {
                continue
            }
            guard envelope.id == id else { continue }
            if let result = envelope.result { return result }
            if envelope.success == false {
                throw HomeAssistantError.unexpected(envelope.error?.message ?? messageType)
            }
        }
    }

    private static func send(_ object: [String: Any], on socket: URLSessionWebSocketTask) async throws {
        let data = try JSONSerialization.data(withJSONObject: object)
        guard let text = String(data: data, encoding: .utf8) else {
            throw HomeAssistantError.unexpected("could not encode request")
        }
        try await socket.send(.string(text))
    }

    private struct HelloMessage: Decodable {
        let type: String
    }

    private struct AuthMessage: Decodable {
        let type: String
    }

    private struct ResultEnvelope<T: Decodable>: Decodable {
        let id: Int?
        let type: String?
        let success: Bool?
        let result: [T]?
        let error: EnvelopeError?
    }

    private struct EnvelopeError: Decodable {
        let message: String?
    }
}

private func withTimeout<T: Sendable>(seconds: Double, _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: .seconds(seconds))
            throw HomeAssistantError.timeout
        }
        guard let result = try await group.next() else { throw HomeAssistantError.timeout }
        group.cancelAll()
        return result
    }
}
