import Foundation

/// Исполняет команды агентов над той же очередью, движком и настройками, что и окно приложения.
@MainActor
final class AgentService {
    private typealias JSON = [String: Any]

    /// Запуск приложения и обновление yt-dlp обычно укладываются; дольше — просим агента повторить.
    private static let engineTimeout: TimeInterval = 45

    private unowned let state: AppState
    private var downloads: DownloadManager { state.downloads }
    private var settings: AppSettings { state.settings }

    init(state: AppState) {
        self.state = state
    }

    /// Начать принимать команды. Соединения принимаем и при выключенном доступе, чтобы агент получил понятный отказ.
    func start() {
        do {
            try AgentChannel.listen { [weak self] request in
                await self?.answer(request) ?? Data()
            }
        } catch {
            NSLog("GetTheFile agents: cannot listen: %@", error.localizedDescription)
        }
    }

    private func answer(_ request: Data) async -> Data {
        // Окно может быть в фоне: без этого App Nap растягивает ожидания
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                             reason: "Команда агента")
        defer { ProcessInfo.processInfo.endActivity(activity) }
        do {
            guard let message = try JSONSerialization.jsonObject(with: request) as? JSON,
                  let name = message["tool"] as? String, let tool = AgentTool(rawValue: name) else {
                throw EngineError.message("This version of GetTheFile does not know the tool. Ask the user to restart the app.")
            }
            guard settings.agentAccess else {
                throw EngineError.message("Agent access is turned off. The user can turn it on in GetTheFile → Settings → AI agents.")
            }
            let result = try await run(tool, AgentArguments(message["arguments"] as? JSON ?? [:]))
            return encodeJSON(["result": result])
        } catch {
            return encodeJSON(["error": error.localizedDescription])
        }
    }

    private func run(_ tool: AgentTool, _ arguments: AgentArguments) async throws -> JSON {
        switch tool {
        case .inspectLink: return try await inspectLink(arguments)
        case .download: return try await download(arguments)
        case .downloadLinks: return try await downloadLinks(arguments)
        case .listDownloads: return try listDownloads(arguments)
        case .getDownload: return try await getDownload(arguments)
        case .pauseDownloads: return try pauseDownloads(arguments)
        case .resumeDownloads: return try resumeDownloads(arguments)
        case .cancelDownloads: return try cancelDownloads(arguments)
        case .listHistory: return try listHistory(arguments)
        case .getStatus: return status()
        }
    }

    // MARK: Ссылки

    private func inspectLink(_ arguments: AgentArguments) async throws -> JSON {
        let url = try arguments.link(), headers = try arguments.headers(), page = try arguments.page()
        switch try await inspect(url, headers: headers) {
        case .video(let info): return AgentJSON.video(info)
        case .playlist(let batch): return AgentJSON.playlist(batch, offset: page.offset, limit: page.limit)
        }
    }

    private func download(_ arguments: AgentArguments) async throws -> JSON {
        // Все аргументы проверяем до сети: разведка может идти минуту
        let url = try arguments.link(), headers = try arguments.headers(), directory = try arguments.directory()
        let format = try outputFormat(arguments), height = try maxHeight(arguments)
        let selection = try arguments.string("items"), name = try arguments.string("filename")

        let items: [DownloadItem]
        switch try await inspect(url, headers: headers) {
        case .video(let info):
            guard selection == nil else { throw EngineError.message("`items` works only with playlists; this link is a single download.") }
            guard name == nil || info.isFile || info.isHLS else {
                throw EngineError.message("`filename` works only with direct files and .m3u8; the name of this video comes from the site.")
            }
            items = [info.downloadItem(format: info.supportedFormat(format), quality: info.preferredQuality(limit: height),
                                       directory: directory ?? settings.downloadDirectory, name: name ?? "", headers: headers)]
        case .playlist(let batch):
            guard name == nil else { throw EngineError.message("`filename` does not work with playlists.") }
            guard let selection else {
                throw EngineError.message("This is a playlist with \(batch.entries.count) entries. Pass `items`, e.g. \"1,3,5-7\" or \"all\"; "
                    + "inspect_link shows the entries.")
            }
            let indices = LinkParser.selection(selection, count: batch.entries.count)
            guard !indices.isEmpty else {
                throw EngineError.message("`items` = \"\(selection)\" selects nothing; the playlist has entries 1–\(batch.entries.count).")
            }
            items = batch.downloadItems(at: indices, format: format, height: height,
                                        directory: directory ?? batch.directory(in: settings.downloadDirectory,
                                                                                playlistSubfolder: settings.playlistSubfolder))
        }
        return try enqueue(items)
    }

    private func downloadLinks(_ arguments: AgentArguments) async throws -> JSON {
        let links = try arguments.links(), directory = try arguments.directory()
        let format = try outputFormat(arguments), height = try maxHeight(arguments)
        try await waitForEngine()
        let batch = Batch(links: links, title: "", source: .pasted)
        return try enqueue(batch.downloadItems(at: Array(links.indices), format: format, height: height,
                                               directory: directory ?? settings.downloadDirectory))
    }

    private func enqueue(_ items: [DownloadItem]) throws -> JSON {
        // Пока шла разведка, пользователь мог остановить агента — тогда не качаем
        try Task.checkCancellation()
        downloads.enqueue(items)
        state.showToast(items.count == 1 ? "Агент добавил загрузку" : "Агент добавил загрузки: \(items.count)")
        return ["downloads": items.map { AgentJSON.download(current($0.id) ?? $0) }]
    }

    private func inspect(_ url: String, headers: HLSHeaders) async throws -> InspectResult {
        try await waitForEngine()
        return try await state.engine.inspect(url, headers: headers.isEmpty ? nil : headers)
    }

    /// Приложение могло только что запуститься: ждём проверку окружения и обновление yt-dlp
    /// (во время обновления файлы движка заменяются, и запуск с ними упадёт).
    private func waitForEngine() async throws {
        let deadline = Date().addingTimeInterval(Self.engineTimeout)
        while Date() < deadline {
            switch state.engine.status {
            case .ready where !state.engine.isUpdating:
                return
            case .needsSetup, .failed:
                throw EngineError.message("GetTheFile needs components that are not installed yet. Ask the user to open the app "
                    + "and press the install button on the environment check screen.")
            case .ready, .checking, .installing:
                try await Task.sleep(for: .milliseconds(200))
            }
        }
        throw EngineError.message("GetTheFile is still preparing its download engine. Try again in half a minute.")
    }

    private func outputFormat(_ arguments: AgentArguments) throws -> OutputFormat {
        try arguments.choice("format", OutputFormat.self) ?? settings.defaultFormat
    }

    private func maxHeight(_ arguments: AgentArguments) throws -> Int {
        try arguments.integer("max_height", in: 0...10_000) ?? settings.defaultHeight
    }

    // MARK: Очередь

    private func listDownloads(_ arguments: AgentArguments) throws -> JSON {
        let status = try arguments.choice("status", DownloadStatus.self), page = try arguments.page()
        let found = downloads.items.filter { status == nil || $0.status == status }
        return ["total": found.count,
                "downloads": found.dropFirst(page.offset).prefix(page.limit).map(AgentJSON.download)]
    }

    private func getDownload(_ arguments: AgentArguments) async throws -> JSON {
        let id = try arguments.identifier()
        let deadline = Date().addingTimeInterval(TimeInterval(try arguments.integer("wait_seconds", in: 0...AgentTool.maxWaitSeconds) ?? 0))
        while true {
            let item = try existing(id)
            guard item.status.isActive, Date() < deadline else { return AgentJSON.download(item) }
            try await Task.sleep(for: .milliseconds(300))
        }
    }

    private func pauseDownloads(_ arguments: AgentArguments) throws -> JSON {
        let ids = try arguments.identifiers() ?? downloads.items.filter { $0.status.isActive }.map(\.id)
        return try change(ids, downloads.pause)
    }

    private func resumeDownloads(_ arguments: AgentArguments) throws -> JSON {
        let ids = try arguments.identifiers() ?? downloads.items.filter { $0.status == .paused }.map(\.id)
        return try change(ids, downloads.resume)
    }

    private func cancelDownloads(_ arguments: AgentArguments) throws -> JSON {
        guard let ids = try arguments.identifiers() else { throw EngineError.message("Argument `ids` is required.") }
        let items = try ids.map(existing)
        ids.forEach(downloads.cancel)
        return ["removed": items.map { ["id": $0.id.uuidString, "title": $0.title] }]
    }

    /// Сначала убеждаемся, что все id верны: иначе половина команды выполнится, а агент увидит ошибку.
    private func change(_ ids: [UUID], _ action: (UUID) -> Void) throws -> JSON {
        _ = try ids.map(existing)
        ids.forEach(action)
        return ["downloads": try ids.map { AgentJSON.download(try existing($0)) }]
    }

    private func current(_ id: UUID) -> DownloadItem? {
        downloads.items.first { $0.id == id }
    }

    private func existing(_ id: UUID) throws -> DownloadItem {
        guard let item = current(id) else {
            throw EngineError.message("No download with id \(id.uuidString) in the queue. See list_downloads or list_history.")
        }
        return item
    }

    // MARK: История и состояние

    private func listHistory(_ arguments: AgentArguments) throws -> JSON {
        let page = try arguments.page(), query = try arguments.string("query")
        let found = downloads.history.filter { entry in
            guard let query else { return true }
            return [entry.title, entry.url, entry.filePath ?? ""].contains { $0.localizedCaseInsensitiveContains(query) }
        }
        return ["total": found.count,
                "entries": found.dropFirst(page.offset).prefix(page.limit).map(AgentJSON.history)]
    }

    private func status() -> JSON {
        AgentJSON.compact([
            "app_version": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String,
            "engine": engineState,
            "yt_dlp_version": state.engine.ytdlpVersion,
            "download_directory": settings.downloadDirectory,
            "default_format": settings.defaultFormat.rawValue,
            "default_max_height": settings.defaultHeight,
            "max_concurrent_downloads": settings.maxConcurrent,
            "running": downloads.runningCount,
            "queued": downloads.activeCount - downloads.runningCount,
        ])
    }

    private var engineState: String {
        switch state.engine.status {
        case .ready: return state.engine.isUpdating ? "updating" : "ready"
        case .checking: return "checking"
        case .installing: return "installing"
        case .needsSetup, .failed: return "needs_setup"
        }
    }
}

/// Как модели приложения выглядят для агента: только нужные поля, без cookies и временных файлов.
enum AgentJSON {
    static func compact(_ values: [String: Any?]) -> [String: Any] {
        values.compactMapValues { $0 }
    }

    static func video(_ info: VideoInfo) -> [String: Any] {
        compact([
            "kind": info.isFile ? "file" : info.isHLS ? "hls" : "video",
            "title": info.title,
            "url": info.url,
            "uploader": info.uploader,
            "duration_seconds": info.duration,
            "is_live": info.isLive,
            "qualities": info.isFile ? nil : info.qualities.map { quality in
                compact(["height": quality.height, "label": quality.label, "size_bytes": quality.size, "fps": quality.fps])
            },
            "audio_size_bytes": info.audioSize,
            "size_bytes": info.size,
            "mime": info.mime,
            "resumable": info.resumable,
        ])
    }

    static func playlist(_ batch: Batch, offset: Int, limit: Int) -> [String: Any] {
        let entries = batch.entries.enumerated().dropFirst(offset).prefix(limit).map { i, entry in
            compact(["item": i + 1, "title": entry.title, "url": entry.url, "duration_seconds": entry.duration])
        }
        return compact(["kind": "playlist", "title": batch.title, "uploader": batch.uploader, "url": batch.url,
                        "total": batch.entries.count, "entries": entries])
    }

    static func download(_ item: DownloadItem) -> [String: Any] {
        compact([
            "id": item.id.uuidString,
            "title": item.title,
            "url": item.url,
            "status": item.status.rawValue,
            "format": item.isFile ? "file" : item.format.rawValue,
            "max_height": item.isFile || item.format.isAudio ? nil : item.height,
            "directory": item.directory,
            "progress_percent": Int(item.progress * 100),
            "downloaded_bytes": item.downloadedBytes,
            "total_bytes": item.fileSize ?? (item.totalBytes > 0 ? item.totalBytes : item.expectedSize),
            "speed_bytes_per_second": item.speed.map { Int($0) },
            "eta_seconds": item.eta.map { Int($0) },
            "file_path": item.filePath,
            "error": item.error,
            "playlist": item.playlistTitle,
        ])
    }

    static func history(_ entry: HistoryEntry) -> [String: Any] {
        compact([
            "title": entry.title,
            "url": entry.url,
            "quality": entry.qualityLabel,
            "file_path": entry.filePath,
            "file_exists": entry.filePath.map(FileManager.default.fileExists(atPath:)),
            "size_bytes": entry.fileSize,
            "finished_at": entry.date.formatted(.iso8601),
        ])
    }
}
