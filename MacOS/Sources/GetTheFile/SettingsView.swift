import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    @State private var confirmReinstall = false

    var body: some View {
        @Bindable var settings = state.settings
        let engine = state.engine
        AppScroll {
            VStack(alignment: .leading, spacing: 18) {
                Text("Настройки").font(.system(size: 24, weight: .bold)).foregroundStyle(p.text)

                section("Загрузки", symbol: "arrow.down.to.line") {
                    row("Папка загрузок", detail: settings.downloadDirectory) {
                        Button("Изменить…") { state.chooseDownloadFolder() }
                        Button("Открыть") { state.openDownloadFolder() }
                    }
                    divider
                    row("Плейлисты — в отдельную папку", detail: "Папка с названием плейлиста внутри папки загрузок") {
                        Toggle("", isOn: $settings.playlistSubfolder).toggleStyle(.switch).labelsHidden()
                    }
                    divider
                    row("Одновременных загрузок", detail: "Остальные ждут в очереди") {
                        Stepper(value: $settings.maxConcurrent, in: 1...4) {
                            Text("\(settings.maxConcurrent)").font(.system(size: 14, weight: .semibold).monospacedDigit())
                                .foregroundStyle(p.text).frame(width: 24)
                        }
                        .onChange(of: settings.maxConcurrent) { _, _ in state.downloads.schedule() }
                    }
                    divider
                    row("Потоков на одну загрузку",
                        detail: "Файл качается кусками параллельно — быстрее на медленных серверах. Действует и на сегменты .m3u8. Применяется к следующим запускам.") {
                        Stepper(value: $settings.threadsPerDownload, in: 1...16) {
                            Text("\(settings.threadsPerDownload)").font(.system(size: 14, weight: .semibold).monospacedDigit())
                                .foregroundStyle(p.text).frame(width: 24)
                        }
                    }
                    divider
                    row("Уведомлять о завершении", detail: "Когда окно приложения не активно") {
                        Toggle("", isOn: $settings.notifyOnFinish).toggleStyle(.switch).labelsHidden()
                    }
                }

                section("Качество и формат", symbol: "slider.horizontal.3") {
                    row("Качество по умолчанию", detail: "Подставляется после разбора ссылки") {
                        Picker("", selection: $settings.defaultHeight) {
                            ForEach(AppSettings.heightOptions, id: \.0) { Text($0.1).tag($0.0) }
                        }
                        .labelsHidden().frame(width: 190)
                    }
                    divider
                    row("Формат по умолчанию", detail: nil) {
                        Picker("", selection: $settings.defaultFormat) {
                            ForEach(OutputFormat.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 260)
                    }
                    divider
                    row("Битрейт MP3 / M4A", detail: nil) {
                        Picker("", selection: $settings.audioBitrate) {
                            ForEach([128, 192, 256, 320], id: \.self) { Text("\($0) kbps").tag($0) }
                        }
                        .labelsHidden().frame(width: 130)
                    }
                    divider
                    row("Совместимость с QuickTime", detail: "MP4 в H.264 + AAC, если такой вариант есть при том же разрешении. 4K и 2K у YouTube бывают только в VP9/AV1.") {
                        Toggle("", isOn: $settings.quickTimeCompatible).toggleStyle(.switch).labelsHidden()
                    }
                }

                section("Оформление", symbol: "paintpalette") {
                    row("Тема", detail: nil) {
                        Picker("", selection: $settings.theme) {
                            ForEach(ThemeMode.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented).labelsHidden().frame(width: 320)
                    }
                }

                section("ИИ-агенты", symbol: "sparkles") {
                    row("Доступ для агентов (MCP)",
                        detail: "Claude, Codex, Cursor и другие смогут разбирать ссылки, качать и управлять очередью. Работает только на этом Mac; закрытое приложение запустится само.") {
                        Toggle("", isOn: $settings.agentAccess).toggleStyle(.switch).labelsHidden()
                    }
                    divider
                    row("Claude Code", detail: "Команда для Терминала") {
                        Button("Скопировать команду") { copyAgentSetup(AgentSetup.claudeCodeCommand) }
                    }
                    divider
                    row("Codex", detail: "Команда для Терминала") {
                        Button("Скопировать команду") { copyAgentSetup(AgentSetup.codexCommand) }
                    }
                    divider
                    row("Claude Desktop, Cursor и другие", detail: "Вставьте в файл настроек MCP этого приложения. Если переместите GetTheFile, скопируйте заново.") {
                        Button("Скопировать JSON") { copyAgentSetup(AgentSetup.jsonConfig) }
                    }
                }

                section("Движок", symbol: "bolt") {
                    row("yt-dlp", detail: engineStatus) {
                        if let msg = engine.updateMessage {
                            Text(msg).font(.system(size: 12)).foregroundStyle(Brand.green)
                        }
                        Button(engine.isUpdating ? "Обновляю…" : "Обновить") { Task { await engine.update() } }
                            .disabled(!engine.isReady || engine.isUpdating || state.downloads.runningCount > 0)
                    }
                    divider
                    row("Обновлять автоматически", detail: "При запуске, не чаще раза в 12 часов — YouTube часто меняется") {
                        Toggle("", isOn: $settings.autoUpdateEngine).toggleStyle(.switch).labelsHidden()
                    }
                    divider
                    row("Python", detail: engine.pythonVersion.map { "\($0) — собственное окружение приложения" } ?? "—") { EmptyView() }
                    divider
                    row("ffmpeg", detail: engine.ffmpegPath ?? "Не найден — нужен для склейки видео и звука, MP3 и HLS") {
                        if engine.ffmpegPath == nil {
                            Button("Установить…") { state.showSetup = true }
                        } else {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.green)
                        }
                    }
                    divider
                    row("JS-движок для YouTube", detail: engine.denoPath ?? "Не найден (deno/node) — часть форматов YouTube может пропасть") {
                        if engine.denoPath != nil {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.green)
                        }
                    }
                    divider
                    row("Проверка окружения", detail: "Python, ffmpeg, JS-движок и yt-dlp: что есть и что доставить одной кнопкой") {
                        Button("Открыть…") { state.showSetup = true }
                    }
                    divider
                    row("Окружение движка", detail: engine.supportDir.path) {
                        Button("Показать") { NSWorkspace.shared.open(engine.supportDir) }
                        Button("Переустановить…") { confirmReinstall = true }
                            .disabled(state.downloads.runningCount > 0)
                    }
                }

                section("О приложении", symbol: "info.circle") {
                    row("GetTheFile \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")",
                        detail: "Видео и аудио через yt-dlp, плейлисты, списки ссылок и HLS-потоки по ссылке .m3u8. Проверено вживую: YouTube, VK, Rutube, Дзен, TikTok, Dailymotion, Twitch, Reddit, Одноклассники, Bilibili, Coub, публичные посты Instagram. Часть сайтов отдаёт видео только после входа в аккаунт (например, Vimeo, X/Twitter) — без этого не скачать; сайты с DRM (Netflix и т. п.) не поддерживаются. Скачивайте только то, на что у вас есть права.") {
                        Button("Список сайтов") {
                            NSWorkspace.shared.open(URL(string: "https://github.com/yt-dlp/yt-dlp/blob/master/supportedsites.md")!)
                        }
                    }
                }
            }
            .padding(.bottom, 30)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .confirmationDialog("Переустановить движок?", isPresented: $confirmReinstall) {
            Button("Переустановить") { Task { await engine.install() } }
        } message: {
            Text("Окружение Python с yt-dlp будет создано заново. Это займёт около минуты; загрузки и история не пострадают.")
        }
    }

    private func copyAgentSetup(_ text: String) {
        AppState.copy(text)
        state.showToast("Скопировано")
    }

    private var engineStatus: String {
        switch state.engine.status {
        case .ready: return "Версия \(state.engine.ytdlpVersion ?? "?")"
        case .checking: return "Проверка…"
        case .needsSetup: return "Не всё установлено — откройте «Проверку окружения»"
        case .installing(let m): return m
        case .failed(let m): return m
        }
    }

    private var divider: some View {
        Rectangle().fill(p.stroke).frame(height: 1)
    }

    private func section<C: View>(_ title: String, symbol: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.text)
            VStack(alignment: .leading, spacing: 12) { content() }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(radius: 18)
    }

    private func row<T: View>(_ title: String, detail: String?, @ViewBuilder trailing: () -> T) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14)).foregroundStyle(p.text)
                if let detail {
                    Text(detail).font(.system(size: 12)).foregroundStyle(p.text2)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            Spacer(minLength: 20)
            HStack(spacing: 8) { trailing() }
        }
    }
}
