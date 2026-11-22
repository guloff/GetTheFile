import SwiftUI

/// Плейлист YouTube или пакет ссылок (из файла / вставленных): выбор элементов и общие настройки.
struct PlaylistsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        if let batch = state.batch {
            HStack(alignment: .top, spacing: 18) {
                BatchList(batch: batch)
                AppScroll {
                    BatchOptions(batch: batch).padding(.bottom, 22)
                }
                .frame(width: 350)
            }
        } else {
            VStack(spacing: 18) {
                EmptyState(symbol: "list.bullet.rectangle",
                           title: "Плейлисты и списки ссылок",
                           text: "Вставьте ссылку на плейлист (YouTube, VK, Rutube и др.) в поле сверху — здесь появится его состав,\nи можно будет отметить, что скачать.\n\nЕщё сюда можно перетащить текстовый файл со ссылками (.txt, .md) —\nпо одной в строке, строки с # пропускаются. Или вставить в поле сразу несколько ссылок.")
                    .frame(height: 300)
                Button { state.chooseLinksFile() } label: {
                    Label("Открыть файл со ссылками…", systemImage: "doc.badge.plus")
                }
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .panel(radius: 20)
            .padding(.bottom, 22)
        }
    }
}

struct BatchList: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let batch: Batch
    @State private var rangeText = ""

    private var sourceLabel: String {
        switch batch.source {
        case .playlist: return "Плейлист"
        case .file(let path): return "Файл: \((path as NSString).lastPathComponent)"
        case .pasted: return "Вставленные ссылки"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                Thumbnail(url: batch.thumbnail, width: 160, height: 90, symbol: batch.isPlaylist ? "list.bullet.rectangle.fill" : "doc.text.fill")
                VStack(alignment: .leading, spacing: 6) {
                    Text(batch.title).font(.system(size: 20, weight: .bold)).foregroundStyle(p.text).lineLimit(2)
                    MetaLine(parts: [
                        batch.uploader.isEmpty ? nil : batch.uploader,
                        "\(batch.entries.count) элементов",
                        totalDuration,
                    ], site: sourceLabel)
                    Text("Выбрано: \(state.batchSelection.count) из \(batch.entries.count)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Brand.blue)
                }
                Spacer()
                PlainIconButton(symbol: "xmark", size: 14, help: "Закрыть") { state.closeBatch() }
            }

            HStack(spacing: 10) {
                Button("Выбрать все") { state.batchSelection = Set(batch.entries.indices) }
                Button("Снять выбор") { state.batchSelection = [] }
                Spacer()
                TextField("Номера: 1,3,5-7", text: $rangeText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 170)
                    .onSubmit { state.applySelection(rangeText) }
                Button("Выбрать") { state.applySelection(rangeText) }
                    .disabled(rangeText.isEmpty)
            }
            .controlSize(.regular)

            AppScroll {
                LazyVStack(spacing: 6) {
                    ForEach(Array(batch.entries.enumerated()), id: \.offset) { i, entry in
                        EntryRow(index: i, entry: entry, selected: state.batchSelection.contains(i)) {
                            if state.batchSelection.contains(i) {
                                state.batchSelection.remove(i)
                            } else {
                                state.batchSelection.insert(i)
                            }
                        }
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .panel(radius: 20)
        .padding(.bottom, 22)
    }

    private var totalDuration: String? {
        let total = batch.entries.compactMap(\.duration).reduce(0, +)
        return total > 0 ? Fmt.duration(total) : nil
    }
}

struct EntryRow: View {
    @Environment(\.palette) private var p
    let index: Int
    let entry: PlaylistEntry
    let selected: Bool
    let toggle: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(selected ? AnyShapeStyle(Brand.accentDiagonal) : AnyShapeStyle(Color.clear))
                        .frame(width: 22, height: 22)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(selected ? Color.clear : p.text3, lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                    if selected {
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    }
                }
                Text("\(index + 1)")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(p.text3)
                    .frame(width: 30, alignment: .trailing)
                Thumbnail(url: entry.thumbnail, width: 96, height: 54, radius: 8,
                          symbol: LinkParser.isHLS(entry.url) ? "dot.radiowaves.left.and.right" : "play.rectangle.fill")
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.title).font(.system(size: 13, weight: .medium)).foregroundStyle(p.text).lineLimit(1)
                    if let uploader = entry.uploader, !uploader.isEmpty {
                        Text(uploader).font(.system(size: 11)).foregroundStyle(p.text2)
                    } else if entry.title != entry.url {
                        Text(entry.url).font(.system(size: 11)).foregroundStyle(p.text3).lineLimit(1)
                    }
                }
                Spacer()
                if let d = entry.duration {
                    Text(Fmt.duration(d)).font(.system(size: 12).monospacedDigit()).foregroundStyle(p.text2)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(selected ? p.card : (hover ? p.card.opacity(0.6) : Color.clear)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(selected ? Brand.indigo.opacity(0.35) : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}

struct BatchOptions: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p
    let batch: Batch

    var body: some View {
        @Bindable var settings = state.settings
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                Text(state.batchFormat.isAudio ? "Звук" : "Качество (не выше)")
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(p.text)
                if state.batchFormat.isAudio {
                    OptionRow(title: "\(state.batchFormat.title) · \(state.settings.audioBitrate) kbps",
                              trailing: nil, badge: "AUDIO", selected: true) {}
                } else {
                    VStack(spacing: 0) {
                        ForEach(AppSettings.heightOptions, id: \.0) { h, label in
                            OptionRow(title: label, trailing: nil, badge: badge(h),
                                      selected: state.batchHeight == h) { state.batchHeight = h }
                        }
                    }
                    Text("Если у видео нет выбранного качества, возьмём ближайшее ниже.")
                        .font(.system(size: 11)).foregroundStyle(p.text3)
                }
            }

            FormatPicker(selection: Binding(get: { state.batchFormat }, set: { state.batchFormat = $0 }))

            if batch.isPlaylist {
                Toggle(isOn: $settings.playlistSubfolder) {
                    Text("Сложить в отдельную папку плейлиста").font(.system(size: 13)).foregroundStyle(p.text)
                }
                .toggleStyle(.switch)
            }

            GradientButton(title: "Скачать выбранные (\(state.batchSelection.count))", height: 56, fullWidth: true,
                           disabled: state.batchSelection.isEmpty || !state.engine.isReady) {
                state.downloadBatch()
            }
            SaveLocationNote(subfolder: batch.isPlaylist && state.settings.playlistSubfolder ? LinkParser.folderName(batch.title) : nil)
        }
        .padding(16)
        .panel(radius: 20)
    }

    private func badge(_ h: Int) -> String? {
        switch h {
        case 2160: return "4K"
        case 1440: return "2K"
        case 1080, 720: return "HD"
        case 480: return "SD"
        default: return nil
        }
    }
}
