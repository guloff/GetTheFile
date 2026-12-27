import Foundation

/// Локальный канал между MCP-процессом (`GetTheFile --mcp`) и приложением: Unix-сокет в папке данных.
/// Сетевых портов нет, файл сокета доступен только текущему пользователю.
/// Одно соединение — один вызов: строка JSON туда, строка JSON обратно.
enum AgentChannel {
    static var socketPath: String {
        EngineManager.currentSupportDir.appendingPathComponent("agent.sock").path
    }

    /// nil — приложение не запущено (сокета нет или его никто не слушает).
    static func connect() throws -> LineSocket? {
        let fd = try makeSocket()
        let result = try withAddress { Darwin.connect(fd, $0, $1) }
        if result == 0 { return LineSocket(fd: fd) }
        let code = errno
        close(fd)
        if code == ENOENT || code == ECONNREFUSED { return nil }
        throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }

    /// Слушать команды. Обработчик получает строку запроса и возвращает строку ответа;
    /// если агент отключился, не дождавшись, его задача отменяется.
    static func listen(handler: @escaping @Sendable (Data) async -> Data) throws {
        let fd = try makeSocket()
        unlink(socketPath)   // остался от прошлого запуска
        guard try withAddress({ Darwin.bind(fd, $0, $1) }) == 0,
              chmod(socketPath, 0o600) == 0,
              Darwin.listen(fd, 16) == 0 else {
            let code = errno
            close(fd)
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
        Thread.detachNewThread {
            while true {
                let client = accept(fd, nil, nil)
                if client >= 0 {
                    let socket = LineSocket(fd: client)
                    Thread.detachNewThread { serve(socket, handler: handler) }
                } else if errno != EINTR, errno != ECONNABORTED {
                    // Например, кончились дескрипторы: ждём, а не крутим цикл вхолостую
                    NSLog("GetTheFile agents: accept failed, errno %d", errno)
                    Thread.sleep(forTimeInterval: 1)
                }
            }
        }
    }

    private static func serve(_ socket: LineSocket, handler: @escaping @Sendable (Data) async -> Data) {
        defer { socket.close() }
        guard let request = socket.readLine() else { return }
        let finished = DispatchSemaphore(value: 0)
        let task = Task.detached {
            socket.writeLine(await handler(request))
            finished.signal()
        }
        // Клиент больше ничего не пишет: чтение вернётся, когда он закроет соединение
        _ = socket.readLine()
        task.cancel()
        finished.wait()
    }

    private static func makeSocket() throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return fd
    }

    private static func withAddress<T>(_ body: (UnsafePointer<sockaddr>, socklen_t) -> T) throws -> T {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let path = Array(socketPath.utf8)
        guard path.count < MemoryLayout.size(ofValue: address.sun_path) else { throw POSIXError(.ENAMETOOLONG) }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path) }
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                body($0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }
}

/// Сокет с построчным обменом.
/// @unchecked Sendable: `buffer` трогает только читающий поток, `fd` и `isClosed` — под `lock`;
/// закрывает сокет читающий поток, когда чтение и запись закончены.
final class LineSocket: @unchecked Sendable {
    private let fd: Int32
    private var buffer = Data()
    private let lock = NSLock()
    private var isClosed = false

    init(fd: Int32) {
        self.fd = fd
        // Запись в закрытый другой стороной сокет должна вернуть ошибку, а не убить процесс сигналом
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    /// Следующая строка без перевода строки; nil — соединение закрыто.
    func readLine() -> Data? {
        var chunk = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            if let newline = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<newline])
                buffer.removeSubrange(buffer.startIndex...newline)
                return line
            }
            let count = read(fd, &chunk, chunk.count)
            if count > 0 {
                buffer.append(contentsOf: chunk[0..<count])
            } else if count == 0 || errno != EINTR {
                return nil
            }
        }
    }

    /// false — другая сторона уже отключилась.
    @discardableResult
    func writeLine(_ line: Data) -> Bool {
        (line + [0x0A]).withUnsafeBytes { bytes in
            var sent = 0
            while sent < bytes.count {
                let count = write(fd, bytes.baseAddress! + sent, bytes.count - sent)
                if count > 0 {
                    sent += count
                } else if errno != EINTR {
                    return false
                }
            }
            return true
        }
    }

    /// Оборвать обмен из другого потока: ожидающий `readLine` вернёт nil.
    func interrupt() {
        lock.lock()
        defer { lock.unlock() }
        if !isClosed { shutdown(fd, SHUT_RDWR) }
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        guard !isClosed else { return }
        isClosed = true
        Darwin.close(fd)
    }
}
