import SwiftUI
import UniformTypeIdentifiers

struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(\.colorScheme) private var systemScheme
    @State private var dropTargeted = false

    private var palette: Palette {
        switch state.settings.theme {
        case .dark: return .dark
        case .light: return .light
        case .system: return systemScheme == .dark ? .dark : .light
        }
    }

    private var preferredScheme: ColorScheme? {
        switch state.settings.theme {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
            VStack(spacing: 18) {
                TopBar()
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(.horizontal, 22)
            .padding(.top, 22)
            .padding(.bottom, 0)
        }
        .background(WindowBackground())
        .ignoresSafeArea()
        .overlay { SetupOverlay() }
        .overlay(alignment: .bottom) { ToastView() }
        .overlay {
            if dropTargeted {
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Brand.accent, style: StrokeStyle(lineWidth: 3, dash: [10, 8]))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .onDrop(of: [.fileURL, .url, .plainText], isTargeted: $dropTargeted) { state.handleDrop($0) }
        .environment(\.palette, palette)
        .preferredColorScheme(preferredScheme)
        .tint(Brand.indigo)
        .task { await state.start() }
    }

    @ViewBuilder private var content: some View {
        switch state.page {
        case .home: HomeView()
        case .downloads: DownloadsView()
        case .playlists: PlaylistsView()
        case .history: HistoryView()
        case .settings: SettingsView()
        }
    }
}

/// Фон окна: глубокий градиент и размытые неоновые пятна.
struct WindowBackground: View {
    @Environment(\.palette) private var p

    var body: some View {
        ZStack {
            LinearGradient(colors: [p.bgTop, p.bgBottom], startPoint: .top, endPoint: .bottom)
            Circle()
                .fill(Brand.violet.opacity(0.16 * p.glowOpacity))
                .frame(width: 620, height: 620)
                .blur(radius: 140)
                .offset(x: 420, y: -330)
            Circle()
                .fill(Brand.blue.opacity(0.12 * p.glowOpacity))
                .frame(width: 560, height: 560)
                .blur(radius: 150)
                .offset(x: -380, y: 360)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Боковая панель

struct Sidebar: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                BrandLogo(size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text("GetTheFile").font(.system(size: 19, weight: .bold)).foregroundStyle(p.text)
                    Text("Видео с разных сайтов").font(.system(size: 12)).foregroundStyle(p.text2)
                        .lineLimit(1).fixedSize()
                }
            }
            .padding(.top, 52)
            .padding(.horizontal, 18)
            .padding(.bottom, 30)

            VStack(spacing: 6) {
                ForEach(Page.allCases) { page in
                    NavItem(page: page, badge: badge(for: page))
                }
            }
            .padding(.horizontal, 14)

            Spacer(minLength: 20)

            EngineCard()
                .padding(.horizontal, 14)
                .padding(.bottom, 18)
        }
        .frame(width: 252)
        .frame(maxHeight: .infinity)
        .background(p.sidebar.opacity(p.isDark ? 0.82 : 0.9))
        .overlay(alignment: .trailing) { Rectangle().fill(p.stroke).frame(width: 1) }
    }

    private func badge(for page: Page) -> Int? {
        switch page {
        case .downloads:
            let n = state.downloads.activeCount
            return n > 0 ? n : nil
        case .playlists:
            return state.batch.map { $0.entries.count }
        default:
            return nil
        }
    }
}

struct NavItem: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let page: Page
    let badge: Int?
    @State private var hover = false

    private var selected: Bool { state.page == page }

    var body: some View {
        Button { state.page = page } label: {
            HStack(spacing: 14) {
                Image(systemName: page.symbol)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 24)
                Text(page.title).font(.system(size: 15, weight: selected ? .semibold : .regular))
                Spacer()
                if let badge {
                    Text("\(badge)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(selected ? .white : p.text)
                        .frame(minWidth: 24, minHeight: 24)
                        .padding(.horizontal, badge > 9 ? 4 : 0)
                        .background(Capsule().fill(selected ? Color.white.opacity(0.22) : (p.isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.07))))
                }
            }
            .foregroundStyle(selected ? .white : p.text)
            .padding(.horizontal, 16)
            .frame(height: 50)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? AnyShapeStyle(LinearGradient(colors: [Brand.blue, Brand.indigo.opacity(0.85)],
                                                                    startPoint: .leading, endPoint: .trailing))
                                   : AnyShapeStyle(hover ? p.card : Color.clear))
            )
            .shadow(color: selected ? Brand.blue.opacity(0.35) : .clear, radius: 14, y: 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

/// Карточка внизу панели: состояние движка вместо «Премиума» из референса.
struct EngineCard: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        let engine = state.engine
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "bolt.fill")
                .font(.system(size: 24))
                .foregroundStyle(Brand.accentDiagonal)
            Text("Быстро. Удобно.\nБез рекламы.")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.text)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                switch engine.status {
                case .ready:
                    Text("Движок yt-dlp \(engine.ytdlpVersion ?? "")")
                        + Text(engine.missingComponents.isEmpty ? " · всё на месте" : "\nНе хватает: " + engine.missingComponents.map(\.title).joined(separator: ", "))
                case .checking: Text("Проверяю окружение…")
                case .needsSetup: Text("Не всё установлено")
                case .installing: Text("Устанавливаю…")
                case .failed: Text("Движок не готов")
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(engine.missingComponents.isEmpty ? p.text2 : Brand.amber)
            .fixedSize(horizontal: false, vertical: true)
            .onTapGesture { state.showSetup = true }

            if let msg = engine.updateMessage {
                Text(msg).font(.system(size: 11)).foregroundStyle(Brand.green)
            }

            Button {
                Task { await engine.update() }
            } label: {
                HStack(spacing: 8) {
                    if engine.isUpdating {
                        ProgressView().controlSize(.small).scaleEffect(0.7)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 12, weight: .semibold))
                    }
                    Text(engine.isUpdating ? "Обновляю…" : "Обновить движок").font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(p.text)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 10).strokeBorder(p.strokeStrong, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!engine.isReady || engine.isUpdating || state.downloads.runningCount > 0)
            .help(state.downloads.runningCount > 0 ? "Дождитесь окончания загрузок" : "Обновить yt-dlp до последней версии")
            .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(radius: 16, fill: p.panel.opacity(0.9))
    }
}

// MARK: - Верхняя панель

struct TopBar: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            URLField()
            GradientButton(title: state.hasLinkPack ? "Скачать (\(state.linkPackCount))" : "Скачать", height: 50,
                           disabled: !state.engine.isReady || (state.hasLinkPack && state.linkPackCount == 0)) {
                state.submit(download: true)
            }
            .help(state.hasLinkPack ? "Скачать отмеченные ссылки с выбранными качеством и форматом"
                                    : "Скачать видео с выбранными качеством и форматом")

            HStack(spacing: 6) {
                PlainIconButton(symbol: "folder", help: "Открыть папку загрузок") { state.openDownloadFolder() }
                PlainIconButton(symbol: "gearshape", help: "Настройки") { state.page = .settings }
                PlainIconButton(symbol: p.isDark ? "sun.max" : "moon", help: "Сменить тему") {
                    state.settings.theme = p.isDark ? .light : .dark
                }
                Avatar()
            }
            .padding(.leading, 18)
            .frame(height: 50)
        }
        .padding(.top, 8)
    }
}

struct URLField: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    @FocusState private var focused: Bool
    @State private var showHeaders = false

    var body: some View {
        @Bindable var state = state
        HStack(spacing: 14) {
            Image(systemName: "link")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(p.text2)
            TextField("", text: $state.urlText, prompt: Text("Вставьте одну или несколько ссылок: видео, .m3u8, файлы…").foregroundStyle(p.text3),
                      axis: .vertical)
                .lineLimit(1...6)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .foregroundStyle(p.text)
                .focused($focused)
                .onKeyPress(.return, phases: .down) { handleReturn($0) }
                .onSubmit { state.submit(download: false) }
            if state.isInspecting {
                ProgressView().controlSize(.small)
            }
            if state.hasLinkPack {
                Text(Fmt.links(state.inputLinks.count))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Brand.blue)
                    .fixedSize()
            } else if LinkParser.isHLS(state.urlText) || state.video?.isHLS == true || state.video?.isFile == true {
                Button { showHeaders.toggle() } label: {
                    Label(state.hlsHeaders.isEmpty ? "Заголовки" : "Заголовки ✓", systemImage: "key.horizontal")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(state.hlsHeaders.isEmpty ? p.text2 : Brand.green)
                }
                .buttonStyle(.plain)
                .help("Referer и Cookie для серверов, которые отдают 403")
                .popover(isPresented: $showHeaders, arrowEdge: .bottom) {
                    HLSHeadersPopover().environment(state)
                }
            }
            if state.urlText.isEmpty {
                Button { state.pasteFromClipboard() } label: {
                    Label("Вставить", systemImage: "doc.on.clipboard")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.text2)
                }
                .buttonStyle(.plain)
                .help("Вставить ссылку или список ссылок из буфера обмена (⇧⌘V)")
            } else {
                Button { state.clearInput() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(p.text3)
                }
                .buttonStyle(.plain)
                .help("Очистить")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .frame(minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.field.opacity(p.isDark ? 0.9 : 1)))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(focused ? AnyShapeStyle(Brand.accent) : AnyShapeStyle(p.strokeStrong), lineWidth: focused ? 1.5 : 1)
        )
        .onAppear { focused = true }
    }

    /// Enter после ссылки — новая строка, чтобы вставлять ссылки по одной; разбор идёт сам, без Enter.
    /// Enter на пустой строке или без ссылок — обычная отправка поля, ⌘↩ — «Скачать».
    private func handleReturn(_ press: KeyPress) -> KeyPress.Result {
        if press.modifiers.contains(.command) {
            state.submit(download: true)
            return .handled
        }
        guard press.modifiers.isEmpty, !state.inputLinks.isEmpty, !state.urlText.hasSuffix("\n"),
              let editor = NSApp.currentEvent?.window?.firstResponder as? NSTextView else { return .ignored }
        editor.insertNewlineIgnoringFieldEditor(nil)
        return .handled
    }
}

/// Инициалы пользователя Mac в кружке — вместо фото из референса.
struct Avatar: View {
    private let initials: String = {
        let parts = NSFullUserName().split(separator: " ").prefix(2)
        let s = parts.compactMap { $0.first.map(String.init) }.joined()
        return s.isEmpty ? "🙂" : s.uppercased()
    }()

    var body: some View {
        Text(initials)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Circle().fill(Brand.accentDiagonal))
            .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
            .help(NSFullUserName())
    }
}

// MARK: - Оверлеи

struct ToastView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        Group {
            if let toast = state.toast {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.green)
                    Text(toast).font(.system(size: 14, weight: .medium)).foregroundStyle(p.text)
                    Button("Открыть") { state.page = .downloads; state.toast = nil }
                        .buttonStyle(.plain)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Brand.blue)
                }
                .padding(.horizontal, 20)
                .frame(height: 46)
                .background(Capsule().fill(p.card))
                .overlay(Capsule().strokeBorder(p.strokeStrong, lineWidth: 1))
                .shadow(color: .black.opacity(0.3), radius: 20, y: 6)
                .padding(.bottom, 28)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: state.toast)
    }
}
