import SwiftUI

/// Строка загрузки: превью, название, метаданные, прогресс, статус и действия.
struct DownloadRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let item: DownloadItem
    @State private var hover = false

    var body: some View {
        HStack(spacing: 16) {
            Thumbnail(url: item.thumbnail, duration: item.duration, width: 128, height: 72,
                      symbol: item.isFile ? FileKind.symbol(item.filePath ?? item.title)
                        : item.format.isAudio ? "music.note" : (item.isHLS ? "dot.radiowaves.left.and.right" : "play.rectangle.fill"))

            VStack(alignment: .leading, spacing: 7) {
                Text(item.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(p.text)
                    .lineLimit(1)
                    .help(item.title)
                MetaLine(parts: [
                    item.qualityLabel,
                    item.duration.map { Fmt.duration($0) },
                    item.sizeLabel,
                    item.playlistTitle,
                ], site: Fmt.site(item.extractor, url: item.url))

                HStack(spacing: 12) {
                    ProgressBar(value: item.progress, fill: barFill)
                    Text(percent)
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(p.text2)
                        .frame(width: 40, alignment: .trailing)
                }
                if let caption {
                    Text(caption)
                        .font(.system(size: 11))
                        .foregroundStyle(item.status == .failed ? Brand.red : p.text3)
                        .lineLimit(1)
                        .help(caption)
                }
            }

            StatusLabel(item: item)
                .frame(width: 112, alignment: .leading)

            actionButton
            moreMenu
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(hover ? p.cardHover : p.card))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(p.stroke, lineWidth: 1))
        .onHover { hover = $0 }
        .contextMenu { menuItems }
        .onTapGesture(count: 2) { if item.status == .done { AppState.open(item.filePath) } }
    }

    private var percent: String {
        if item.status == .queued && item.progress == 0 { return "—" }
        return "\(Int((item.progress * 100).rounded(.down)))%"
    }

    private var barFill: AnyShapeStyle {
        switch item.status {
        case .done: return AnyShapeStyle(LinearGradient(colors: [Brand.indigo, Brand.blue], startPoint: .leading, endPoint: .trailing))
        case .failed: return AnyShapeStyle(Brand.red.opacity(0.6))
        case .paused: return AnyShapeStyle(p.text3)
        default: return AnyShapeStyle(Brand.progress)
        }
    }

    private var caption: String? {
        switch item.status {
        case .failed: return item.error
        case .running:
            var parts: [String] = []
            if let stage = item.stage { parts.append(stage) }
            if let note = item.note, item.stage == nil { parts.append(note) }
            if let eta = item.eta, eta > 0, item.stage == nil { parts.append(Fmt.eta(eta)) }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .done:
            return item.filePath.map { ($0 as NSString).lastPathComponent }
        default:
            return nil
        }
    }

    @ViewBuilder private var actionButton: some View {
        switch item.status {
        case .running, .queued:
            CircleIconButton(symbol: "pause.fill", help: "Пауза") { state.downloads.pause(item.id) }
        case .paused:
            CircleIconButton(symbol: "play.fill", help: "Продолжить") { state.downloads.resume(item.id) }
        case .done:
            CircleIconButton(symbol: "folder", help: "Показать в Finder") { AppState.reveal(item.filePath) }
        case .failed:
            CircleIconButton(symbol: "arrow.clockwise", tint: Brand.amber, help: "Повторить") { state.downloads.resume(item.id) }
        }
    }

    private var moreMenu: some View {
        Menu { menuItems } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(p.text2)
                .frame(width: 28, height: 36)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    @ViewBuilder private var menuItems: some View {
        if item.status == .done {
            Button("Открыть файл") { AppState.open(item.filePath) }
            Button("Показать в Finder") { AppState.reveal(item.filePath) }
            Divider()
        }
        switch item.status {
        case .running, .queued: Button("Пауза") { state.downloads.pause(item.id) }
        case .paused: Button("Продолжить") { state.downloads.resume(item.id) }
        case .failed: Button("Повторить") { state.downloads.resume(item.id) }
        case .done: EmptyView()
        }
        Button("Скопировать ссылку") { AppState.copy(item.url) }
        if item.url.hasPrefix("http"), !item.isHLS, !item.isFile {
            Button("Открыть в браузере") { if let url = URL(string: item.url) { NSWorkspace.shared.open(url) } }
        }
        Divider()
        if item.status == .done || item.status == .failed || item.status == .paused {
            Button("Убрать из списка") { state.downloads.remove(item.id) }
        }
        if item.status != .done {
            Button("Отменить и удалить недокачанное", role: .destructive) { state.downloads.cancel(item.id) }
        }
    }
}

struct StatusLabel: View {
    @Environment(\.palette) private var p
    let item: DownloadItem

    var body: some View {
        switch item.status {
        case .running:
            VStack(alignment: .leading, spacing: 2) {
                if let speed = item.speed, speed > 0 {
                    Text(Fmt.speed(speed)).font(.system(size: 12, weight: .medium).monospacedDigit()).foregroundStyle(p.text)
                } else {
                    Text("Загрузка…").font(.system(size: 12)).foregroundStyle(p.text2)
                }
            }
        case .queued:
            label("clock", "Ожидание", p.text2)
        case .paused:
            label("pause.circle", "Пауза", p.text2)
        case .done:
            label("checkmark.circle.fill", "Готово", Brand.green)
        case .failed:
            label("exclamationmark.circle.fill", "Ошибка", Brand.red)
        }
    }

    private func label(_ symbol: String, _ text: String, _ color: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            Text(text)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(color)
    }
}

// MARK: - Раздел «Скачивания»

struct DownloadsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    @State private var filter = Filter.all

    enum Filter: String, CaseIterable, Identifiable {
        case all = "Все", active = "Активные", done = "Готовые", failed = "Ошибки"
        var id: String { rawValue }
    }

    private var filtered: [DownloadItem] {
        let items = state.downloads.items
        switch filter {
        case .all: return items
        case .active: return items.filter { $0.status.isActive || $0.status == .paused }
        case .done: return items.filter { $0.status == .done }
        case .failed: return items.filter { $0.status == .failed }
        }
    }

    var body: some View {
        let downloads = state.downloads
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                SectionTitle(title: "Скачивания", count: downloads.items.count)
                Picker("", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 330)
                Spacer()
                if downloads.activeCount > 0 {
                    Button { downloads.pauseAll() } label: { Label("Пауза всех", systemImage: "pause.fill") }
                }
                if downloads.items.contains(where: { $0.status == .paused }) {
                    Button { downloads.resumeAll() } label: { Label("Продолжить все", systemImage: "play.fill") }
                }
                if downloads.items.contains(where: { $0.status == .done }) {
                    Button { downloads.clearFinished() } label: { Label("Очистить готовые", systemImage: "checkmark.circle") }
                }
                Button { state.openDownloadFolder() } label: { Label("Папка", systemImage: "folder") }
            }
            .controlSize(.large)

            if filtered.isEmpty {
                EmptyState(symbol: "tray", title: downloads.items.isEmpty ? "Загрузок пока нет" : "Здесь пусто",
                           text: downloads.items.isEmpty ? "Вставьте ссылку на видео, плейлист или .m3u8 в поле сверху." : "В этом фильтре нет загрузок.")
            } else {
                AppScroll {
                    LazyVStack(spacing: 10) {
                        ForEach(filtered) { DownloadRow(item: $0) }
                    }
                    .padding(.bottom, 8)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .panel(radius: 20)
        .padding(.bottom, 22)
    }
}
