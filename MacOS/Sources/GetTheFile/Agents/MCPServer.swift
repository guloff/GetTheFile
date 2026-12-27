import Foundation

/// MCP-сервер по stdio: `GetTheFile --mcp`. Его запускает клиент агента (Claude, Codex, Cursor…).
/// Сам отвечает на вопросы протокола, а вызовы инструментов передаёт приложению через `AgentChannel`;
/// если приложение закрыто, запускает его в фоне при первом вызове.
///
/// Понимает оба поколения протокола: с рукопожатием `initialize` (до 2025-11-25)
/// и без него, с версией в `_meta` каждого запроса (с 2026-07-28).
///
/// @unchecked Sendable: `pending` и stdout защищены `lock`, остальное неизменяемо.
final class MCPServer: @unchecked Sendable {
    static let launchArgument = "--mcp"

    private typealias JSON = [String: Any]

    private static let modernVersions = ["2026-07-28"]
    private static let handshakeVersions = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]
    private static let metaPrefix = "io.modelcontextprotocol/"
    private static let appLaunchTimeout: TimeInterval = 20

    private struct RPCError: Error {
        let code: Int
        let message: String
        var data: JSON?

        static func invalidParams(_ message: String) -> RPCError { RPCError(code: -32602, message: message) }
    }

    /// Вызов, на который ещё не ответили. Сокет появляется, когда установлена связь с приложением.
    private final class PendingCall {
        var socket: LineSocket?
    }

    private let lock = NSLock()
    private var pending: [String: PendingCall] = [:]

    private let serverInfo: JSON = [
        "name": "getthefile",
        "title": "GetTheFile",
        "version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev",
    ]

    /// Работает, пока клиент не закроет stdin.
    func run() {
        while let line = readLine(strippingNewline: true) {
            if !line.isEmpty { receive(Data(line.utf8)) }
        }
    }

    // MARK: Протокол

    private func receive(_ line: Data) {
        guard let parsed = try? JSONSerialization.jsonObject(with: line) else {
            send(["id": NSNull(), "error": ["code": -32700, "message": "Parse error"]])
            return
        }
        guard let message = parsed as? JSON else {
            send(["id": NSNull(), "error": ["code": -32600, "message": "Expected a single JSON-RPC object"]])
            return
        }
        guard let method = message["method"] as? String else { return }   // ответы нам не адресованы
        let params = message["params"] as? JSON ?? [:]

        guard let id = message["id"], !(id is NSNull) else {
            if method == "notifications/cancelled", let cancelled = params["requestId"] { cancel(cancelled) }
            return
        }
        do {
            let isModern = try checkVersion(params, method: method)
            if method == "tools/call" {
                try startCall(id: id, params: params, isModern: isModern)
            } else {
                reply(id, result: try respond(to: method, params: params, isModern: isModern), isModern: isModern)
            }
        } catch let error as RPCError {
            var body: JSON = ["code": error.code, "message": error.message]
            body["data"] = error.data
            send(["id": id, "error": body])
        } catch {
            send(["id": id, "error": ["code": -32603, "message": error.localizedDescription]])
        }
    }

    /// true — запрос нового поколения (версия указана в `_meta`).
    private func checkVersion(_ params: JSON, method: String) throws -> Bool {
        let meta = params["_meta"] as? JSON ?? [:]
        guard let version = meta[Self.metaPrefix + "protocolVersion"] as? String else {
            if method == "server/discover" {
                throw RPCError.invalidParams("Missing _meta \(Self.metaPrefix)protocolVersion")
            }
            return false
        }
        guard Self.modernVersions.contains(version) else {
            throw RPCError(code: -32022, message: "Unsupported protocol version",
                           data: ["supported": Self.modernVersions, "requested": version])
        }
        guard meta[Self.metaPrefix + "clientCapabilities"] is JSON else {
            throw RPCError.invalidParams("Missing _meta \(Self.metaPrefix)clientCapabilities")
        }
        return true
    }

    private func respond(to method: String, params: JSON, isModern: Bool) throws -> JSON {
        switch method {
        case "initialize" where !isModern:
            let requested = params["protocolVersion"] as? String ?? ""
            return ["protocolVersion": Self.handshakeVersions.contains(requested) ? requested : Self.handshakeVersions[0],
                    "capabilities": ["tools": JSON()],
                    "serverInfo": serverInfo,
                    "instructions": AgentTool.instructions]
        case "ping" where !isModern:
            return [:]
        case "server/discover":
            return ["supportedVersions": Self.modernVersions,
                    "capabilities": ["tools": JSON()],
                    "instructions": AgentTool.instructions,
                    "ttlMs": 3_600_000, "cacheScope": "public"]
        case "tools/list":
            var result: JSON = ["tools": AgentTool.allCases.map(\.definition)]
            if isModern {
                result["ttlMs"] = 3_600_000
                result["cacheScope"] = "public"
            }
            return result
        default:
            throw RPCError(code: -32601, message: "Method not found: \(method)")
        }
    }

    private func reply(_ id: Any, result: JSON, isModern: Bool) {
        var result = result
        if isModern {
            result["resultType"] = "complete"
            result["_meta"] = [Self.metaPrefix + "serverInfo": serverInfo]
        }
        send(["id": id, "result": result])
    }

    private func send(_ message: JSON) {
        var message = message
        message["jsonrpc"] = "2.0"
        lock.lock()
        defer { lock.unlock() }
        FileHandle.standardOutput.write(encodeJSON(message) + [0x0A])
    }

    // MARK: Вызов инструмента

    /// Каждый вызов — в своём потоке: разведка ссылки не должна задерживать остальные запросы.
    private func startCall(id: Any, params: JSON, isModern: Bool) throws {
        guard let name = params["name"] as? String, AgentTool(rawValue: name) != nil else {
            throw RPCError.invalidParams("Unknown tool: \(params["name"] ?? "")")
        }
        let request = encodeJSON(["tool": name, "arguments": params["arguments"] as? JSON ?? [:]])
        let key = Self.key(id)
        let call = PendingCall()
        lock.lock()
        pending[key] = call
        lock.unlock()

        Thread.detachNewThread { [self] in
            let result = callResult { try askApp(request, call: call, key: key) }
            // Отменённый вызов уже убран из списка — на него отвечать нельзя
            lock.lock()
            let isWanted = pending.removeValue(forKey: key) != nil
            lock.unlock()
            if isWanted { reply(id, result: result, isModern: isModern) }
        }
    }

    /// Ошибка инструмента — это результат с `isError`: так её увидит модель и сможет исправиться.
    private func callResult(_ ask: () throws -> JSON) -> JSON {
        do {
            let value = try ask()
            return ["content": [["type": "text", "text": String(decoding: encodeJSON(value), as: UTF8.self)]],
                    "structuredContent": value,
                    "isError": false]
        } catch {
            return ["content": [["type": "text", "text": error.localizedDescription]], "isError": true]
        }
    }

    private func askApp(_ request: Data, call: PendingCall, key: String) throws -> JSON {
        let socket = try connectLaunchingApp()
        defer { socket.close() }
        lock.lock()
        let isCancelled = pending[key] == nil
        call.socket = socket
        lock.unlock()
        guard !isCancelled else { throw CancellationError() }

        guard socket.writeLine(request), let line = socket.readLine(),
              let answer = try JSONSerialization.jsonObject(with: line) as? JSON else {
            throw EngineError.message("GetTheFile was closed before it answered. Call the tool again to restart it.")
        }
        if let error = answer["error"] as? String { throw EngineError.message(error) }
        return answer["result"] as? JSON ?? [:]
    }

    private func cancel(_ id: Any) {
        lock.lock()
        let socket = pending.removeValue(forKey: Self.key(id))?.socket
        lock.unlock()
        socket?.interrupt()
    }

    /// В JSON-RPC 1 и "1" — разные идентификаторы.
    private static func key(_ id: Any) -> String {
        id is String ? "s:\(id)" : "n:\(id)"
    }

    // MARK: Связь с приложением

    private func connectLaunchingApp() throws -> LineSocket {
        if let socket = try AgentChannel.connect() { return socket }
        try launchApp()
        let deadline = Date().addingTimeInterval(Self.appLaunchTimeout)
        while Date() < deadline {
            if let socket = try AgentChannel.connect() { return socket }
            Thread.sleep(forTimeInterval: 0.2)
        }
        throw EngineError.message("GetTheFile did not start listening. Ask the user to quit and reopen the app; "
            + "if an older version is running, it must be updated.")
    }

    private func launchApp() throws {
        let bundle = Bundle.main.bundleURL
        guard bundle.pathExtension == "app" else {
            throw EngineError.message("GetTheFile is not running. Start the app and call the tool again.")
        }
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        open.arguments = ["-g", bundle.path]   // -g: не отбирать фокус у пользователя
        // stdout этого процесса — канал MCP, посторонний вывод его сломает
        open.standardInput = FileHandle.nullDevice
        open.standardOutput = FileHandle.nullDevice
        open.standardError = FileHandle.nullDevice
        try open.run()
        open.waitUntilExit()
        guard open.terminationStatus == 0 else {
            throw EngineError.message("macOS could not open \(bundle.path). Ask the user to start GetTheFile manually.")
        }
    }
}

/// JSON в одну строку. Сюда попадают только словари, собранные из JSON-типов.
func encodeJSON(_ object: [String: Any]) -> Data {
    do {
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    } catch {
        preconditionFailure("Не JSON: \(error)")
    }
}
