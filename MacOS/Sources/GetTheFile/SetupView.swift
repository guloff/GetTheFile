import SwiftUI

/// Экран «Проверка окружения»: что нужно приложению, что уже есть на Mac, и одна кнопка — поставить недостающее.
struct SetupOverlay: View {
    @Environment(AppState.self) private var state

    private var visible: Bool {
        switch state.engine.status {
        case .needsSetup, .installing, .failed: return true
        case .ready: return state.showSetup
        case .checking: return state.showSetup
        }
    }

    var body: some View {
        if visible {
            ZStack {
                Color.black.opacity(0.5).ignoresSafeArea()
                SetupCard()
                    .shadow(color: .black.opacity(0.45), radius: 40, y: 12)
            }
            .transition(.opacity)
        }
    }
}

struct SetupCard: View {
    @Environment(AppState.self) private var state
    @Environment(\.palette) private var p

    var body: some View {
        let engine = state.engine
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                BrandLogo(size: 54)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Проверка окружения").font(.system(size: 22, weight: .bold)).foregroundStyle(p.text)
                    Text(headline).font(.system(size: 13)).foregroundStyle(p.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                if engine.status == .ready, !engine.isInstalling {
                    PlainIconButton(symbol: "xmark", size: 14, help: "Закрыть") { state.finishSetup() }
                }
            }

            VStack(spacing: 8) {
                ForEach(engine.components) { ComponentRow(component: $0) }
            }

            footer
        }
        .padding(28)
        .frame(width: 640)
        .panel(radius: 22)
    }

    private var headline: String {
        let engine = state.engine
        if engine.status == .checking { return "Смотрю, что уже установлено на этом Mac…" }
        if engine.isInstalling { return "Ставлю недостающее. Можно подождать здесь — это займёт пару минут." }
        if engine.missingComponents.isEmpty { return "Всё необходимое на месте — можно скачивать." }
        return "GetTheFile работает на нескольких бесплатных инструментах. Вот что нашлось на этом Mac:"
    }

    @ViewBuilder private var footer: some View {
        let engine = state.engine
        VStack(alignment: .leading, spacing: 12) {
            if engine.isInstalling || engine.status == .checking {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(engine.status == .checking ? "Проверяю…" : "Устанавливаю…").font(.system(size: 13)).foregroundStyle(p.text2)
                }
            } else if !engine.missingComponents.isEmpty {
                GradientButton(title: "Установить недостающее · ~\(engine.missingDownloadMB) МБ", height: 52, fullWidth: true) {
                    state.installMissing()
                }
                Text("Без пароля администратора и без Терминала: всё ставится в папку приложения (до ~300 МБ на диске). Уже установленное в системе, например через Homebrew, используется как есть.")
                    .font(.system(size: 11)).foregroundStyle(p.text3)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Проверить снова") { Task { await recheck() } }
                    Spacer()
                    if !engine.missingRequired {
                        Button("Продолжить без JS-движка") { state.finishSetup() }
                    }
                }
                .controlSize(.regular)
            } else {
                GradientButton(title: "Начать работу", symbol: "arrow.right", height: 52, fullWidth: true) {
                    state.finishSetup()
                }
                HStack {
                    Button("Проверить снова") { Task { await recheck() } }
                    Spacer()
                    Button("Показать папку инструментов") {
                        try? FileManager.default.createDirectory(at: engine.supportDir, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(engine.supportDir)
                    }
                }
                .controlSize(.regular)
            }
        }
        .padding(.top, 4)
    }

    private func recheck() async {
        await state.engine.bootstrap(allowUpdate: false)
        state.downloads.schedule()
    }
}

struct ComponentRow: View {
    @Environment(\.palette) private var p
    let component: EnvComponent

    var body: some View {
        HStack(spacing: 14) {
            icon
                .frame(width: 36, height: 36)
                .background(RoundedRectangle(cornerRadius: 10).fill(p.isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(component.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(p.text)
                    if !component.required {
                        Text("желательно").font(.system(size: 10, weight: .medium)).foregroundStyle(p.text3)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Capsule().strokeBorder(p.strokeStrong, lineWidth: 1))
                    }
                }
                Text(component.purpose).font(.system(size: 12)).foregroundStyle(p.text2)
                detail
            }
            Spacer(minLength: 10)
            trailing
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.card))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(borderColor, lineWidth: 1))
    }

    private var symbol: String {
        switch component.kind {
        case .python: return "chevron.left.forwardslash.chevron.right"
        case .ffmpeg: return "film.stack"
        case .js: return "curlybraces"
        case .engine: return "bolt.fill"
        }
    }

    private var icon: some View {
        Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(Brand.accentDiagonal)
    }

    private var borderColor: Color {
        switch component.state {
        case .failed: return Brand.red.opacity(0.5)
        case .missing: return component.required ? Brand.amber.opacity(0.45) : p.stroke
        default: return p.stroke
        }
    }

    @ViewBuilder private var detail: some View {
        switch component.state {
        case .ok(let where_):
            Text(where_).font(.system(size: 11)).foregroundStyle(p.text3).lineLimit(1).truncationMode(.middle)
        case .installing(let text, let fraction):
            VStack(alignment: .leading, spacing: 4) {
                Text(text).font(.system(size: 11)).foregroundStyle(Brand.blue)
                if let fraction { ProgressBar(value: fraction, height: 4).frame(width: 260) }
            }
        case .failed(let message):
            Text(message).font(.system(size: 11)).foregroundStyle(Brand.red).fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        default:
            EmptyView()
        }
    }

    @ViewBuilder private var trailing: some View {
        switch component.state {
        case .checking:
            ProgressView().controlSize(.small)
        case .ok:
            Label("Есть", systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.green)
        case .missing:
            Label("Нет", systemImage: component.required ? "exclamationmark.circle.fill" : "minus.circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(component.required ? Brand.amber : p.text3)
        case .installing(_, let fraction):
            if let fraction {
                Text("\(Int(fraction * 100))%").font(.system(size: 12, weight: .semibold).monospacedDigit()).foregroundStyle(Brand.blue)
            } else {
                ProgressView().controlSize(.small)
            }
        case .failed:
            Label("Ошибка", systemImage: "xmark.octagon.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Brand.red)
        }
    }
}
