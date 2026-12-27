import AppKit
import Foundation
import Observation
import UniformTypeIdentifiers

enum Page: String, CaseIterable, Identifiable {
    case home, downloads, playlists, history, settings
    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Главная"
        case .downloads: return "Скачивания"
        case .playlists: return "Плейлисты"
        case .history: return "История"
        case .settings: return "Настройки"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .downloads: return "arrow.down.to.line"
        case .playlists: return "list.bullet.rectangle"
        case .history: return "clock"
        case .settings: return "gearshape"
        }
    }
}

/// Состояние окна: ввод ссылки, разведка, выбранные качество/формат, плейлист или пакет ссылок.
@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    let settings: AppSettings
    let engine: EngineManager
    let downloads: DownloadManager
    /// Команды ИИ-агентов, подключённых по MCP.
    @ObservationIgnored private(set) lazy var agents = AgentService(state: self)

    var page: Page = .home
    var urlText = "" { didSet { urlChanged(oldValue) } }

    var isInspecting = false
    var inspectError: String?
    var video: VideoInfo?
    var selectedQualityID = 1080
    var selectedFormat: OutputFormat = .mp4
    /// HLS: заголовки для сервера и имя файла (у .m3u8 названия видео нет — предлагаем по ссылке).
    var hlsHeaders = HLSHeaders()
    var videoName = ""

    var batch: Batch?
    var batchSelection: Set<Int> = []
    var batchHeight = 1080
    var batchFormat: OutputFormat = .mp4

    var toast: String?
    /// Экран «Проверка окружения»: сам при первом запуске и когда чего-то не хватает; вручную — из настроек.
    var showSetup = false

    private var inspectToken = UUID()
    private var inspectedURL: String?
    private var autoInspectTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    private init() {
        settings = AppSettings()
        engine = EngineManager()
        downloads = DownloadManager(engine: engine, settings: settings)
        selectedFormat = settings.defaultFormat
        batchFormat = settings.defaultFormat
        batchHeight = settings.defaultHeight
    }

    func start() async {
        await engine.bootstrap(allowUpdate: false)
        if !UserDefaults.standard.bool(forKey: "setupCompleted") { showSetup = true }
        downloads.schedule()
        if settings.autoUpdateEngine, downloads.activeCount == 0 {
            await engine.update(silent: true)
        }
    }

    // MARK: Ввод

    /// Вставили одиночную ссылку — разведываем сразу, не дожидаясь кнопки.
    private func urlChanged(_ old: String) {
        autoInspectTask?.cancel()
        let urls = LinkParser.urls(in: urlText)
        guard urls.count == 1, urls[0] != inspectedURL, engine.isReady else { return }
        autoInspectTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            self?.inspect(urls[0], thenDownload: false)
        }
    }

    /// Кнопка «Скачать» (thenDownload) и Enter в поле ссылки.
    func submit(download: Bool) {
        let raw = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else {
            inspectError = "Вставьте ссылку на видео, плейлист или файл."
            return
        }
        if let path = LinkParser.filePath(from: raw) {
            openFile(path)
            return
        }
        var urls = LinkParser.urls(in: raw)
        // «site.com/v/master.m3u8» — забыли схему, дописываем сами (как m3u8dl)
        if urls.isEmpty, !raw.contains(" "), raw.range(of: #"^[\w.-]+\.[a-z]{2,}/"#, options: .regularExpression) != nil {
            urls = ["https://" + raw]
        }
        if urls.isEmpty {
            inspectError = "Это не похоже ни на ссылку, ни на путь к файлу со ссылками."
            return
        }
        if urls.count > 1 {
            openBatch(title: "Вставленные ссылки", source: .pasted, urls: urls)
            return
        }
        if download, let video, inspectedURL == urls[0], !isInspecting {
            downloadVideo(video)
        } else if !(isInspecting && inspectedURL == urls[0]) {
            inspect(urls[0], thenDownload: download)
        }
    }

    func inspect(_ url: String, thenDownload: Bool) {
        guard engine.isReady else {
            inspectError = "Движок ещё готовится — подождите несколько секунд."
            return
        }
        autoInspectTask?.cancel()
        let token = UUID()
        inspectToken = token
        inspectedURL = url
        isInspecting = true
        inspectError = nil
        video = nil
        page = page == .playlists ? .playlists : .home

        Task {
            do {
                // Заголовки нужны и HLS, и файловым серверам; yt-dlp их не использует
                let result = try await engine.inspect(url, headers: hlsHeaders.isEmpty ? nil : hlsHeaders)
                guard token == inspectToken else { return }
                isInspecting = false
                switch result {
                case .video(let info):
                    video = info
                    videoName = info.isHLS || info.isFile ? info.title : ""
                    selectedFormat = info.supportedFormat(settings.defaultFormat)
                    selectedQualityID = info.preferredQuality(limit: settings.defaultHeight)?.id ?? 0
                    if page == .playlists { page = .home }
                    if thenDownload { downloadVideo(info) }
                case .playlist(let batch):
                    setBatch(batch)
                    page = .playlists
                }
            } catch {
                guard token == inspectToken else { return }
                isInspecting = false
                inspectError = error.localizedDescription
                inspectedURL = nil
            }
        }
    }

    /// Перечитать ссылку с новыми заголовками (кнопка «Применить» в окне заголовков).
    func reinspect() {
        guard let url = inspectedURL ?? LinkParser.urls(in: urlText).first ?? LinkParser.filePath(from: urlText) else { return }
        inspect(url, thenDownload: false)
    }

    func clearInput() {
        urlText = ""
        video = nil
        inspectError = nil
        inspectedURL = nil
        isInspecting = false
        inspectToken = UUID()
    }

    func pasteFromClipboard() {
        if let text = NSPasteboard.general.string(forType: .string) {
            urlText = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if LinkParser.urls(in: urlText).count != 1 { submit(download: false) }
        }
    }

    // MARK: Скачивание

    func downloadVideo(_ info: VideoInfo) {
        let quality = info.qualities.first { $0.id == selectedQualityID }
        downloads.enqueue([info.downloadItem(format: selectedFormat, quality: quality,
                                             directory: settings.downloadDirectory, name: videoName, headers: hlsHeaders)])
        showToast("Добавлено в загрузки")
    }

    // MARK: Плейлисты и списки ссылок

    /// Файл: .m3u8 — это HLS-плейлист для скачивания, всё остальное — список ссылок.
    func openFile(_ path: String) {
        if LinkParser.isHLS(path) {
            page = .home
            urlText = path
            inspect(path, thenDownload: false)
        } else {
            openLinksFile(path)
        }
    }

    func openLinksFile(_ path: String) {
        let links = LinkParser.links(fromFile: path)
        guard !links.isEmpty else {
            inspectError = "В файле не нашлось ни одной ссылки: \((path as NSString).lastPathComponent)"
            return
        }
        urlText = ""
        openBatch(title: (path as NSString).lastPathComponent, source: .file(path), urls: links)
    }

    func chooseLinksFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.plainText, .text, UTType(filenameExtension: "md") ?? .plainText,
                                     UTType(filenameExtension: "m3u8") ?? .plainText, .m3uPlaylist]
        panel.allowsMultipleSelection = false
        panel.message = "Текстовый файл со ссылками (по одной в строке) или плейлист .m3u8"
        if panel.runModal() == .OK, let url = panel.url { openFile(url.path) }
    }

    private func openBatch(title: String, source: Batch.Source, urls: [String]) {
        setBatch(Batch(links: urls, title: title, source: source))
        inspectError = nil
        page = .playlists
    }

    private func setBatch(_ batch: Batch) {
        self.batch = batch
        batchSelection = Set(batch.entries.indices)   // как в CLI: по умолчанию — всё
        batchHeight = settings.defaultHeight
        batchFormat = settings.defaultFormat
    }

    func closeBatch() {
        batch = nil
        batchSelection = []
    }

    func applySelection(_ text: String) {
        guard let batch else { return }
        batchSelection = Set(LinkParser.selection(text, count: batch.entries.count))
    }

    func downloadBatch() {
        guard let batch, !batchSelection.isEmpty else { return }
        let dir = batch.directory(in: settings.downloadDirectory, playlistSubfolder: settings.playlistSubfolder)
        let items = batch.downloadItems(at: batchSelection.sorted(), format: batchFormat, height: batchHeight, directory: dir)
        downloads.enqueue(items)
        showToast("В очереди: \(items.count) шт.")
        page = .downloads
    }

    // MARK: Перетаскивание

    func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        if url.isFileURL { self.openFile(url.path) }
                    }
                }
                return true
            }
            if provider.canLoadObject(ofClass: URL.self) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        self.urlText = url.absoluteString
                        self.submit(download: false)
                    }
                }
                return true
            }
            if provider.canLoadObject(ofClass: String.self) {
                _ = provider.loadObject(ofClass: String.self) { text, _ in
                    guard let text else { return }
                    Task { @MainActor in
                        self.urlText = text.trimmingCharacters(in: .whitespacesAndNewlines)
                        self.submit(download: false)
                    }
                }
                return true
            }
        }
        return false
    }

    // MARK: Прочее

    func redownload(_ entry: HistoryEntry) {
        page = .home
        urlText = entry.url
        inspect(entry.url, thenDownload: false)
    }

    func finishSetup() {
        UserDefaults.standard.set(true, forKey: "setupCompleted")
        showSetup = false
        downloads.schedule()
    }

    func installMissing() {
        Task {
            await engine.installMissing()
            downloads.schedule()
        }
    }

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.4))
            if !Task.isCancelled { toast = nil }
        }
    }

    func openDownloadFolder() {
        let url = URL(fileURLWithPath: settings.downloadDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    func chooseDownloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: settings.downloadDirectory)
        panel.prompt = "Выбрать"
        if panel.runModal() == .OK, let url = panel.url { settings.downloadDirectory = url.path }
    }

    static func reveal(_ path: String?) {
        guard let path else { return }
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: (path as NSString).deletingLastPathComponent))
        }
    }

    static func open(_ path: String?) {
        guard let path, FileManager.default.fileExists(atPath: path) else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    static func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
