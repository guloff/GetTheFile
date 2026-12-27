import Foundation
import Observation

enum ThemeMode: String, CaseIterable, Identifiable {
    case dark, light, system
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dark: return "Тёмная"
        case .light: return "Светлая"
        case .system: return "Как в системе"
        }
    }
}

/// Настройки приложения — в UserDefaults, без Связки ключей (секретов здесь нет).
@MainActor
@Observable
final class AppSettings {
    private let d = UserDefaults.standard

    var downloadDirectory: String { didSet { d.set(downloadDirectory, forKey: "downloadDirectory") } }
    var playlistSubfolder: Bool { didSet { d.set(playlistSubfolder, forKey: "playlistSubfolder") } }
    /// Высота по умолчанию; 0 — максимальная.
    var defaultHeight: Int { didSet { d.set(defaultHeight, forKey: "defaultHeight") } }
    var defaultFormat: OutputFormat { didSet { d.set(defaultFormat.rawValue, forKey: "defaultFormat") } }
    var audioBitrate: Int { didSet { d.set(audioBitrate, forKey: "audioBitrate") } }
    var quickTimeCompatible: Bool { didSet { d.set(quickTimeCompatible, forKey: "quickTimeCompatible") } }
    var maxConcurrent: Int { didSet { d.set(maxConcurrent, forKey: "maxConcurrent") } }
    /// Потоков на одну загрузку: куски файла по HTTP Range, сегменты HLS, фрагменты DASH у yt-dlp.
    var threadsPerDownload: Int { didSet { d.set(threadsPerDownload, forKey: "threadsPerDownload") } }
    var notifyOnFinish: Bool { didSet { d.set(notifyOnFinish, forKey: "notifyOnFinish") } }
    var autoUpdateEngine: Bool { didSet { d.set(autoUpdateEngine, forKey: "autoUpdateEngine") } }
    /// Принимать команды ИИ-агентов, подключённых по MCP.
    var agentAccess: Bool { didSet { d.set(agentAccess, forKey: "agentAccess") } }
    var theme: ThemeMode { didSet { d.set(theme.rawValue, forKey: "theme") } }

    init() {
        // Приложение раньше называлось «YouTube DL» — переносим его настройки один раз
        if d.object(forKey: "migratedLegacyDefaults") == nil, let legacy = UserDefaults(suiteName: "com.rustamguloff.youtubedl") {
            for key in ["downloadDirectory", "playlistSubfolder", "defaultHeight", "defaultFormat", "audioBitrate",
                        "quickTimeCompatible", "maxConcurrent", "notifyOnFinish", "autoUpdateEngine", "theme",
                        "engineUpdatedAt"] {
                if let value = legacy.object(forKey: key), d.object(forKey: key) == nil { d.set(value, forKey: key) }
            }
            d.set(true, forKey: "migratedLegacyDefaults")
        }
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() + "/Downloads")
        downloadDirectory = d.string(forKey: "downloadDirectory") ?? downloads
        playlistSubfolder = d.object(forKey: "playlistSubfolder") as? Bool ?? true
        defaultHeight = d.object(forKey: "defaultHeight") as? Int ?? 1080
        defaultFormat = OutputFormat(rawValue: d.string(forKey: "defaultFormat") ?? "") ?? .mp4
        audioBitrate = d.object(forKey: "audioBitrate") as? Int ?? 192
        quickTimeCompatible = d.object(forKey: "quickTimeCompatible") as? Bool ?? true
        maxConcurrent = d.object(forKey: "maxConcurrent") as? Int ?? 2
        threadsPerDownload = d.object(forKey: "threadsPerDownload") as? Int ?? 8
        notifyOnFinish = d.object(forKey: "notifyOnFinish") as? Bool ?? true
        autoUpdateEngine = d.object(forKey: "autoUpdateEngine") as? Bool ?? true
        agentAccess = d.object(forKey: "agentAccess") as? Bool ?? true
        theme = ThemeMode(rawValue: d.string(forKey: "theme") ?? "") ?? .dark
    }

    var downloadFolderName: String {
        let name = (downloadDirectory as NSString).lastPathComponent
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
        return downloadDirectory == downloads ? "Загрузки" : name
    }

    static let heightOptions: [(Int, String)] = [
        (0, "Максимальное"), (2160, "4K (2160p)"), (1440, "2K (1440p)"),
        (1080, "Full HD (1080p)"), (720, "HD (720p)"), (480, "SD (480p)"), (360, "360p"),
    ]
}
