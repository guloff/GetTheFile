import SwiftUI

struct HistoryView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    @State private var query = ""
    @State private var confirmClear = false

    private var groups: [(String, [HistoryEntry])] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        let items = state.downloads.history.filter {
            q.isEmpty || $0.title.lowercased().contains(q) || $0.url.lowercased().contains(q) || $0.uploader.lowercased().contains(q)
        }
        var result: [(String, [HistoryEntry])] = []
        for item in items {
            let day = Fmt.day(item.date)
            if result.last?.0 == day {
                result[result.count - 1].1.append(item)
            } else {
                result.append((day, [item]))
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                SectionTitle(title: "История", count: state.downloads.history.count)
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(p.text3)
                    TextField("", text: $query, prompt: Text("Поиск по названию или ссылке").foregroundStyle(p.text3))
                        .textFieldStyle(.plain)
                        .foregroundStyle(p.text)
                }
                .padding(.horizontal, 12)
                .frame(width: 280, height: 34)
                .background(RoundedRectangle(cornerRadius: 9).fill(p.field))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(p.strokeStrong, lineWidth: 1))
                Button { confirmClear = true } label: { Label("Очистить", systemImage: "trash") }
                    .controlSize(.large)
                    .disabled(state.downloads.history.isEmpty)
            }

            if groups.isEmpty {
                EmptyState(symbol: "clock", title: state.downloads.history.isEmpty ? "История пуста" : "Ничего не найдено",
                           text: state.downloads.history.isEmpty ? "Здесь будут все завершённые загрузки — даже убранные из списка." : "Попробуйте другой запрос.")
            } else {
                AppScroll {
                    LazyVStack(alignment: .leading, spacing: 8, pinnedViews: []) {
                        ForEach(groups, id: \.0) { day, entries in
                            Text(day)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(p.text3)
                                .textCase(.uppercase)
                                .padding(.top, 10)
                            ForEach(entries) { HistoryRow(entry: $0) }
                        }
                    }
                    .padding(.bottom, 8)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .panel(radius: 20)
        .padding(.bottom, 22)
        .confirmationDialog("Очистить историю?", isPresented: $confirmClear) {
            Button("Очистить историю", role: .destructive) { state.downloads.clearHistory() }
        } message: {
            Text("Скачанные файлы останутся на диске — удалится только список.")
        }
    }
}

struct HistoryRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let entry: HistoryEntry
    @State private var hover = false

    private var exists: Bool { entry.filePath.map { FileManager.default.fileExists(atPath: $0) } ?? false }

    /// Запись о файле по прямой ссылке: формат видео к ней не относится.
    private var isFile: Bool { entry.qualityLabel == "Файл" }

    var body: some View {
        HStack(spacing: 14) {
            Thumbnail(url: entry.thumbnail, duration: entry.duration, width: 104, height: 58, radius: 8,
                      symbol: isFile ? FileKind.symbol(entry.filePath ?? entry.title)
                        : entry.format.isAudio ? "music.note" : "play.rectangle.fill")
            VStack(alignment: .leading, spacing: 5) {
                Text(entry.title).font(.system(size: 14, weight: .medium)).foregroundStyle(p.text).lineLimit(1)
                MetaLine(parts: [
                    entry.qualityLabel,
                    entry.format.isAudio || isFile ? nil : entry.format.title,
                    entry.fileSize.map { Fmt.bytes($0) },
                    Fmt.time(entry.date),
                ], site: Fmt.site("", url: entry.url))
                if !exists {
                    Text("Файл удалён или перемещён").font(.system(size: 11)).foregroundStyle(Brand.amber)
                }
            }
            Spacer()
            if exists {
                CircleIconButton(symbol: "play.fill", size: 32, help: "Открыть") { AppState.open(entry.filePath) }
                CircleIconButton(symbol: "folder", size: 32, help: "Показать в Finder") { AppState.reveal(entry.filePath) }
            }
            Menu {
                if exists {
                    Button("Открыть") { AppState.open(entry.filePath) }
                    Button("Показать в Finder") { AppState.reveal(entry.filePath) }
                    Divider()
                }
                Button("Скачать снова…") { state.redownload(entry) }
                Button("Скопировать ссылку") { AppState.copy(entry.url) }
                Divider()
                Button("Удалить из истории") { state.downloads.removeHistory(entry.id) }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text2)
                    .frame(width: 28, height: 32).contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(hover ? p.cardHover : p.card))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.stroke, lineWidth: 1))
        .opacity(exists ? 1 : 0.7)
        .onHover { hover = $0 }
        .onTapGesture(count: 2) { AppState.open(entry.filePath) }
    }
}
