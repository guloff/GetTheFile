import AppKit
import SwiftUI

/// Один исполняемый файл — две роли: приложение с окном и, с ключом `--mcp`, MCP-сервер для ИИ-агентов.
@main
enum Launcher {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains(MCPServer.launchArgument) {
            MCPServer().run()
        } else {
            GetTheFileApp.main()
        }
    }
}

struct GetTheFileApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var state = AppState.shared

    init() {
        #if DEBUG
        Snapshot.runIfRequested()
        SelfTest.runIfRequested()
        #endif
    }

    var body: some Scene {
        Window("GetTheFile", id: "main") {
            RootView()
                .environment(state)
                .frame(minWidth: 1180, minHeight: 760)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 920)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appSettings) {
                Button("Настройки…") { state.page = .settings }
                    .keyboardShortcut(",", modifiers: .command)
            }
            CommandMenu("Загрузки") {
                Button("Вставить ссылки") { state.pasteFromClipboard() }
                    .keyboardShortcut("v", modifiers: [.command, .shift])
                Button("Открыть файл со ссылками…") { state.chooseLinksFile() }
                    .keyboardShortcut("o", modifiers: .command)
                Divider()
                Button("Приостановить все") { state.downloads.pauseAll() }
                Button("Продолжить все") { state.downloads.resumeAll() }
                Divider()
                Button("Проверка окружения…") { state.showSetup = true }
                Button("Открыть папку загрузок") { state.openDownloadFolder() }
                    .keyboardShortcut("d", modifiers: [.command, .shift])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { AppState.shared.agents.start() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// Выход при идущих загрузках: предупреждаем и останавливаем процессы движка
    /// (иначе они продолжили бы качать без окна). Продолжатся при следующем запуске.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        MainActor.assumeIsolated {
            let downloads = AppState.shared.downloads
            if downloads.activeCount > 0 {
                let alert = NSAlert()
                alert.messageText = "Идут загрузки"
                alert.informativeText = "Загрузки будут приостановлены и продолжатся с того же места при следующем запуске."
                alert.addButton(withTitle: "Выйти")
                alert.addButton(withTitle: "Отмена")
                if alert.runModal() != .alertFirstButtonReturn { return .terminateCancel }
            }
            downloads.suspendForQuit()
            return .terminateNow
        }
    }
}
