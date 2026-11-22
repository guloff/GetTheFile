import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            AppScroll {
                VStack(spacing: 18) {
                    if state.engine.isReady, !state.engine.missingComponents.isEmpty {
                        NoticeBanner(text: "Не хватает: " + state.engine.missingComponents.map(\.title).joined(separator: ", ")
                                     + ". Без этого часть загрузок не сработает.") { state.showSetup = true }
                    }
                    HeroBanner()
                    RecentDownloads()
                }
                .padding(.bottom, 22)
            }

            AppScroll {
                VideoPanel().padding(.bottom, 22)
            }
            .frame(width: 350)
        }
    }
}

struct NoticeBanner: View {
    @Environment(\.palette) private var p
    let text: String
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Brand.amber)
            Text(text).font(.system(size: 13)).foregroundStyle(p.text)
            Spacer()
            if let action {
                Button("Установить…", action: action)
            }
        }
        .padding(14)
        .panel(radius: 14, fill: Brand.amber.opacity(0.1))
    }
}

// MARK: - Баннер

struct HeroBanner: View {
    @Environment(\.palette) private var p

    var body: some View {
        ZStack(alignment: .leading) {
            HeroArt()
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, -10)
                .offset(y: -18)

            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .center, spacing: 20) {
                    BrandLogo(size: 70)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Скачивайте видео")
                        Text("с ") + Text("популярных сайтов").foregroundStyle(LinearGradient(colors: [Color(hex: 0x5AA2FF), Brand.violet, Brand.pink], startPoint: .leading, endPoint: .trailing))
                    }
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundStyle(p.text)
                }
                Text("YouTube, VK, Rutube, Дзен, TikTok, Dailymotion, Twitch\nи другие сайты, потоки .m3u8 и любые файлы по ссылке.")
                    .font(.system(size: 15))
                    .foregroundStyle(p.text2)
                    .lineSpacing(3)
                HStack(spacing: 0) {
                    FeatureChip(symbol: "video.fill", line1: "HD / 4K", line2: "качество")
                    chipDivider
                    FeatureChip(symbol: "bolt.fill", line1: "Любые файлы", line2: "с докачкой")
                    chipDivider
                    FeatureChip(symbol: "list.bullet.rectangle.fill", line1: "Плейлисты", line2: "и списки ссылок")
                    chipDivider
                    FeatureChip(symbol: "dot.radiowaves.left.and.right", line1: "Потоки", line2: ".m3u8 (HLS)")
                }
            }
            .padding(28)
        }
        .frame(height: 262)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                LinearGradient(colors: p.isDark ? [Color(hex: 0x10133A), Color(hex: 0x14104A)] : [Color(hex: 0xFFFFFF), Color(hex: 0xF1EDFF)],
                               startPoint: .leading, endPoint: .trailing)
                RadialGradient(colors: [Brand.violet.opacity(0.35 * p.glowOpacity), .clear], center: .trailing, startRadius: 10, endRadius: 420)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(LinearGradient(colors: [p.strokeStrong, Brand.violet.opacity(0.45), Brand.blue.opacity(0.4)],
                                             startPoint: .leading, endPoint: .trailing), lineWidth: 1)
        )
    }

    private var chipDivider: some View {
        Rectangle().fill(p.stroke).frame(width: 1, height: 32).padding(.horizontal, 12)
    }
}

struct FeatureChip: View {
    @Environment(\.palette) private var p
    let symbol: String
    let line1: String
    let line2: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(p.text)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 8).fill(p.isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(p.stroke, lineWidth: 1))
            VStack(alignment: .leading, spacing: 1) {
                Text(line1).foregroundStyle(p.text)
                Text(line2).foregroundStyle(p.text2)
            }
            .font(.system(size: 12))
        }
    }
}

/// Неоновая композиция справа в баннере: орбиты вокруг большой кнопки «play».
struct HeroArt: View {
    @State private var spin = false

    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { i in
                RoundedRectangle(cornerRadius: 70, style: .continuous)
                    .stroke(
                        AngularGradient(colors: [Brand.blue, Brand.violet, Brand.pink, Color(hex: 0x38E1FF), Brand.blue],
                                        center: .center),
                        lineWidth: i == 0 ? 3 : 1.6
                    )
                    .frame(width: 250 - CGFloat(i) * 14, height: 170 - CGFloat(i) * 8)
                    .rotationEffect(.degrees(Double(i) * 22 + (spin ? 360 : 0)))
                    .rotation3DEffect(.degrees(58), axis: (x: 1, y: 0.35, z: 0))
                    .shadow(color: Brand.violet.opacity(0.8), radius: 8)
                    .opacity(1 - Double(i) * 0.18)
            }

            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x4F8BFF), Brand.violet, Color(hex: 0xFF4FA3)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 150, height: 112)
                .overlay(
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
                )
                .overlay(
                    Image(systemName: "play.fill")
                        .font(.system(size: 50, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .white.opacity(0.6), radius: 10)
                        .offset(x: 4)
                )
                .shadow(color: Brand.violet.opacity(0.75), radius: 30)
                .rotation3DEffect(.degrees(-12), axis: (x: 0.2, y: 1, z: 0))

            cube(size: 16, color: Brand.violet).offset(x: -120, y: -50)
            cube(size: 13, color: Brand.pink).offset(x: 150, y: 20)

            // площадки вокруг — что умеет приложение, без упора на одну
            SitePill(text: "YouTube").offset(x: -40, y: -104)
            SitePill(text: "Rutube").offset(x: 120, y: -78)
            SitePill(text: "TikTok").offset(x: 150, y: 14)
            SitePill(text: ".m3u8").offset(x: 104, y: 96)
            SitePill(text: "VK").offset(x: 10, y: 108)
        }
        .frame(width: 340, height: 250)
        .scaleEffect(0.82)
        .onAppear {
            withAnimation(.linear(duration: 60).repeatForever(autoreverses: false)) { spin = true }
        }
    }

    private struct SitePill: View {
        let text: String
        var body: some View {
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.1)))
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [Brand.blue.opacity(0.8), Brand.pink.opacity(0.6)], startPoint: .leading, endPoint: .trailing), lineWidth: 1))
                .background(Capsule().fill(Color(hex: 0x14104A).opacity(0.85)))
                .shadow(color: Brand.violet.opacity(0.5), radius: 8)
        }
    }

    private func cube(size: CGFloat, color: Color) -> some View {
        RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            .fill(LinearGradient(colors: [color, color.opacity(0.4)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(35))
            .shadow(color: color.opacity(0.8), radius: 8)
    }
}

// MARK: - Последние загрузки

struct RecentDownloads: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        let items = state.downloads.items
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle(title: "Последние загрузки", count: items.count)
                Spacer()
                Button { state.page = .downloads } label: {
                    HStack(spacing: 6) {
                        Text("Все загрузки")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Brand.blue)
                }
                .buttonStyle(.plain)
            }
            if items.isEmpty {
                EmptyState(symbol: "arrow.down.circle", title: "Пока пусто",
                           text: "Вставьте ссылку в поле сверху — загрузка появится здесь.\nМожно перетащить в окно ссылку или файл со списком ссылок.")
                    .frame(height: 220)
            } else {
                VStack(spacing: 10) {
                    ForEach(items.prefix(6)) { item in
                        DownloadRow(item: item)
                    }
                }
            }
        }
        .padding(20)
        .panel(radius: 20)
    }
}

struct EmptyState: View {
    @Environment(\.palette) private var p
    let symbol: String
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(Brand.accentDiagonal)
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(p.text)
            Text(text).font(.system(size: 13)).foregroundStyle(p.text2).multilineTextAlignment(.center).lineSpacing(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Правая панель: видео, качество, формат

struct VideoPanel: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let video = state.video, video.isFile {
                FilePreview(video: video)
                FileOptions(video: video)
                GradientButton(title: "Скачать", height: 56, fullWidth: true) { state.downloadVideo(video) }
                    .padding(.top, 4)
                SaveLocationNote()
            } else if let video = state.video {
                VideoPreview(video: video)
                if video.isHLS { HLSOptions(video: video) }
                QualityPicker(video: video)
                FormatPicker(selection: Binding(get: { state.selectedFormat }, set: { state.selectedFormat = $0 }),
                             formats: video.isHLS ? [.mp4, .mp3, .m4a] : OutputFormat.allCases)
                GradientButton(title: "Скачать", height: 56, fullWidth: true) { state.downloadVideo(video) }
                    .padding(.top, 4)
                SaveLocationNote()
            } else if state.isInspecting {
                InspectingPlaceholder()
            } else if let error = state.inspectError {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.octagon.fill").font(.system(size: 36)).foregroundStyle(Brand.red)
                    Text("Не получилось").font(.system(size: 17, weight: .semibold)).foregroundStyle(p.text)
                    Text(error).font(.system(size: 13)).foregroundStyle(p.text2).multilineTextAlignment(.center)
                        .textSelection(.enabled)
                    Button("Попробовать снова") { state.submit(download: false) }
                        .controlSize(.large)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
            } else {
                IdlePanel()
            }
        }
        .padding(16)
        .panel(radius: 20)
    }
}

struct IdlePanel: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Brand.indigo.opacity(0.35), Brand.violet.opacity(0.15)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(height: 176)
                BrandLogo(size: 64)
            }
            Text("Вставьте ссылку").font(.system(size: 17, weight: .semibold)).foregroundStyle(p.text)
            Text("на видео (YouTube, VK, Rutube, TikTok и др.), на плейлист, на поток .m3u8 или на любой файл — здесь появятся превью, качество и формат.")
                .font(.system(size: 13)).foregroundStyle(p.text2).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 10) {
                hint("doc.on.clipboard", "⇧⌘V — вставить ссылку из буфера")
                hint("doc.text", "⌘O — список ссылок (.txt, .md) или плейлист .m3u8")
                hint("hand.draw", "Или просто перетащите ссылку или файл в окно")
            }
            .padding(.top, 6)
            Button { state.chooseLinksFile() } label: {
                Label("Открыть файл со ссылками…", systemImage: "doc.badge.plus")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(p.text)
                    .frame(maxWidth: .infinity).frame(height: 40)
                    .background(RoundedRectangle(cornerRadius: 10).strokeBorder(p.strokeStrong, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func hint(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 18).foregroundStyle(Brand.blue)
            Text(text).font(.system(size: 12)).foregroundStyle(p.text2)
        }
    }
}

struct InspectingPlaceholder: View {
    @Environment(\.palette) private var p
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            RoundedRectangle(cornerRadius: 12).fill(p.card).frame(height: 176)
                .overlay(ProgressView().controlSize(.large))
            RoundedRectangle(cornerRadius: 5).fill(p.card).frame(height: 16)
            RoundedRectangle(cornerRadius: 5).fill(p.card).frame(width: 180, height: 12)
            Text("Получаю сведения о видео…").font(.system(size: 13)).foregroundStyle(p.text2).padding(.top, 6)
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 10).fill(p.card).frame(height: 40)
            }
        }
        .opacity(pulse ? 0.55 : 1)
        .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { pulse = true } }
    }
}

struct VideoPreview: View {
    @Environment(\.palette) private var p
    let video: VideoInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                Thumbnail(url: video.thumbnail, width: 318, height: 179, radius: 12,
                          symbol: video.isHLS ? "dot.radiowaves.left.and.right" : "play.rectangle.fill")
                    .overlay { if !video.isHLS { PlayBadge(size: 48) } }
                if let badge = video.bestBadge {
                    Text(badge)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.65)))
                        .padding(8)
                }
            }
            Text(video.isHLS ? "Видео по ссылке .m3u8" : video.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.text)
                .lineLimit(2)
                .help(video.title)
            MetaLine(parts: [
                video.uploader.isEmpty ? nil : video.uploader,
                video.duration.map { Fmt.duration($0) },
                video.views.map { Fmt.views($0) },
            ], site: Fmt.site(video.extractor, url: video.url))
        }
    }
}

/// Строка метаданных: «▶ YouTube • 12:34 • 256 MB».
struct MetaLine: View {
    @Environment(\.palette) private var p
    let parts: [String?]
    var site: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let site {
                if site == "YouTube" {
                    RoundedRectangle(cornerRadius: 2).fill(Brand.red).frame(width: 11, height: 8)
                        .overlay(Image(systemName: "play.fill").font(.system(size: 4)).foregroundStyle(.white))
                }
                Text(site)
            }
            ForEach(Array(parts.compactMap { $0 }.enumerated()), id: \.offset) { i, part in
                if i > 0 || site != nil { Text("•").foregroundStyle(p.text3) }
                Text(part)
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(p.text2)
        .lineLimit(1)
    }
}

struct QualityPicker: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let video: VideoInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(state.selectedFormat.isAudio && !video.isHLS ? "Качество звука" : "Выберите качество")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text)
            if state.selectedFormat.isAudio && !video.isHLS {
                OptionRow(title: "\(state.selectedFormat.title) · \(state.settings.audioBitrate) kbps",
                          trailing: video.audioSize.map { "~ " + Fmt.bytes($0) }, badge: "AUDIO", selected: true) {}
                Text("Битрейт меняется в настройках.").font(.system(size: 11)).foregroundStyle(p.text3)
            } else if video.qualities.isEmpty {
                OptionRow(title: "Лучшее доступное", trailing: nil, badge: nil, selected: true) {}
            } else {
                VStack(spacing: 0) {
                    ForEach(video.qualities) { q in
                        OptionRow(title: q.label + (q.fps.map { $0 > 30 ? " \(Int($0))fps" : "" } ?? ""),
                                  trailing: q.size.map { "~ " + Fmt.bytes($0) },
                                  badge: q.badge.isEmpty ? nil : q.badge,
                                  selected: state.selectedQualityID == q.id) {
                            state.selectedQualityID = q.id
                        }
                    }
                }
            }
        }
    }
}

/// Строка с радиокнопкой — выбор качества.
struct OptionRow: View {
    @Environment(\.palette) private var p
    let title: String
    let trailing: String?
    let badge: String?
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().strokeBorder(selected ? Brand.indigo : p.text3, lineWidth: 1.5).frame(width: 20, height: 20)
                    if selected { Circle().fill(Brand.accentDiagonal).frame(width: 10, height: 10) }
                }
                Text(title).font(.system(size: 14, weight: selected ? .semibold : .regular)).foregroundStyle(p.text)
                Spacer()
                if let trailing {
                    Text(trailing).font(.system(size: 12).monospacedDigit()).foregroundStyle(p.text2)
                }
                if let badge {
                    Badge(text: badge, highlighted: selected).frame(minWidth: 30)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? AnyShapeStyle(LinearGradient(colors: [Brand.indigo.opacity(0.28), Brand.violet.opacity(0.14)], startPoint: .leading, endPoint: .trailing))
                                   : AnyShapeStyle(hover ? p.card : Color.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(selected ? Brand.indigo.opacity(0.7) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct FormatPicker: View {
    @Environment(\.palette) private var p
    @Binding var selection: OutputFormat
    var formats: [OutputFormat] = OutputFormat.allCases

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Выберите формат").font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text)
            HStack(spacing: 8) {
                ForEach(formats) { f in
                    FormatTile(format: f, selected: selection == f) { selection = f }
                }
            }
        }
    }
}

struct FormatTile: View {
    @Environment(\.palette) private var p
    let format: OutputFormat
    let selected: Bool
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: format.symbol).font(.system(size: 18, weight: .semibold))
                Text(format.title).font(.system(size: 12, weight: .semibold))
                Text(format.caption).font(.system(size: 10)).foregroundStyle(selected ? .white.opacity(0.75) : p.text3)
            }
            .foregroundStyle(selected ? .white : p.text)
            .frame(maxWidth: .infinity)
            .frame(height: 78)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? AnyShapeStyle(LinearGradient(colors: [Brand.indigo.opacity(0.75), Brand.violet.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                                   : AnyShapeStyle(hover ? p.cardHover : p.card))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? Brand.violet : p.stroke, lineWidth: selected ? 1.5 : 1)
            )
            .shadow(color: selected ? Brand.violet.opacity(0.4) : .clear, radius: 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct SaveLocationNote: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    var subfolder: String? = nil

    var body: some View {
        let layout = subfolder == nil ? AnyLayout(HStackLayout(spacing: 4)) : AnyLayout(VStackLayout(spacing: 2))
        layout {
            Text("Файл будет сохранён в папку")
            Button {
                state.openDownloadFolder()
            } label: {
                Text("«\(state.settings.downloadFolderName)\(subfolder.map { "/" + $0 } ?? "")»")
                    .foregroundStyle(Brand.blue)
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help(state.settings.downloadDirectory)
        }
        .font(.system(size: 12))
        .foregroundStyle(p.text2)
        .frame(maxWidth: .infinity)
    }
}

/// HLS: имя файла (в .m3u8 названия нет) и сведения о потоке.
struct HLSOptions: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let video: VideoInfo

    var body: some View {
        @Bindable var state = state
        VStack(alignment: .leading, spacing: 8) {
            Text("Имя файла").font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text)
            TextField("", text: $state.videoName, prompt: Text("video").foregroundStyle(p.text3))
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(p.text)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 10).fill(p.field))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(p.strokeStrong, lineWidth: 1))
            HStack(spacing: 6) {
                if video.encrypted == true {
                    Image(systemName: "lock.fill").foregroundStyle(Brand.green)
                    Text("Шифрование AES-128 — расшифруем при загрузке")
                } else if video.isLive {
                    Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(Brand.amber)
                    Text("Прямой эфир — скачается текущий снимок плейлиста")
                } else {
                    Image(systemName: "square.stack.3d.up").foregroundStyle(Brand.blue)
                    Text("Сегменты качаются в \(Fmt.threads(state.settings.threadsPerDownload)), пауза и докачка — с места остановки")
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(p.text2)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Окно заголовков для HLS: Referer, Cookie, базовый URL локального плейлиста.
struct HLSHeadersPopover: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var state = state
        VStack(alignment: .leading, spacing: 12) {
            Text("Заголовки для сервера").font(.headline)
            Text("Нужны, если сервер отвечает 403. Их видно в DevTools → Network → запрос .m3u8 или файла → Headers.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            field("Referer — адрес страницы с плеером", text: $state.hlsHeaders.referer, prompt: "https://site.com/lesson/42")
            field("Cookie", text: $state.hlsHeaders.cookies, prompt: "sid=abc; auth=xyz")
            field("Базовый URL (для локального .m3u8 с относительными путями)", text: $state.hlsHeaders.baseURL,
                  prompt: "https://site.com/video/")
            HStack {
                Button("Сбросить") { state.hlsHeaders = HLSHeaders() }
                Spacer()
                Button("Применить") {
                    dismiss()
                    state.reinspect()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(18)
        .frame(width: 420)
    }

    private func field(_ title: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            TextField(prompt, text: text).textFieldStyle(.roundedBorder)
        }
    }
}

// MARK: - Файл по прямой ссылке

/// Значок по расширению имени файла.
enum FileKind {
    static func symbol(_ name: String) -> String {
        switch (name as NSString).pathExtension.lowercased() {
        case "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "zst": return "doc.zipper"
        case "dmg", "iso", "img", "pkg": return "opticaldiscdrive"
        case "pdf", "epub", "djvu", "fb2": return "doc.richtext"
        case "doc", "docx", "odt", "rtf", "txt", "md", "pages": return "doc.text"
        case "xls", "xlsx", "csv", "numbers", "ods": return "tablecells"
        case "ppt", "pptx", "key": return "rectangle.on.rectangle"
        case "jpg", "jpeg", "png", "gif", "webp", "heic", "tiff", "bmp", "svg": return "photo"
        case "mp3", "m4a", "flac", "wav", "ogg", "opus", "aac": return "music.note"
        case "mp4", "mkv", "mov", "avi", "webm", "m4v", "ts": return "film"
        case "exe", "msi", "apk", "app", "deb", "rpm", "appimage": return "app.badge"
        case "json", "xml", "js", "py", "swift", "sh": return "chevron.left.forwardslash.chevron.right"
        default: return "doc.fill"
        }
    }
}

struct FilePreview: View {
    @Environment(\.palette) private var p
    let video: VideoInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                Thumbnail(url: nil, width: 318, height: 150, radius: 12, symbol: FileKind.symbol(video.title))
                let ext = (video.title as NSString).pathExtension.uppercased()
                if !ext.isEmpty, ext.count <= 6 {
                    Text(ext)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.65)))
                        .padding(8)
                }
            }
            Text(video.title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.text)
                .lineLimit(2)
                .help(video.title)
            MetaLine(parts: [
                video.size.map { Fmt.bytes($0) } ?? "размер неизвестен",
                video.mime.flatMap { $0.isEmpty ? nil : $0 },
            ], site: Fmt.site(video.extractor, url: video.url))
        }
    }
}

/// Имя файла и что сервер умеет: докачку и загрузку в несколько потоков.
struct FileOptions: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let video: VideoInfo

    var body: some View {
        @Bindable var state = state
        let threads = min(video.threads ?? 1, state.settings.threadsPerDownload)
        VStack(alignment: .leading, spacing: 8) {
            Text("Имя файла").font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text)
            TextField("", text: $state.videoName, prompt: Text(video.title).foregroundStyle(p.text3))
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .foregroundStyle(p.text)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: 10).fill(p.field))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(p.strokeStrong, lineWidth: 1))
            VStack(alignment: .leading, spacing: 6) {
                if video.resumable == true {
                    info("square.split.2x2.fill", Brand.blue,
                         threads > 1 ? "Качается в \(Fmt.threads(threads)) — частями параллельно"
                                     : "Файл небольшой — хватит одного потока")
                    info("arrow.clockwise.circle.fill", Brand.green,
                         "Докачка: обрыв связи, пауза или выход из приложения — продолжит с места остановки")
                } else {
                    info("exclamationmark.triangle.fill", Brand.amber,
                         "Сервер не отдаёт файл частями: один поток, а после обрыва — заново")
                }
            }
            .padding(.top, 4)
        }
    }

    private func info(_ symbol: String, _ color: Color, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: symbol).foregroundStyle(color).frame(width: 14)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 11))
        .foregroundStyle(p.text2)
    }
}
