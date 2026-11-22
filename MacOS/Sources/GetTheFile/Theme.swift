import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// Фирменные цвета — одинаковые в обеих темах.
enum Brand {
    static let blue = Color(hex: 0x3D7BFF)
    static let indigo = Color(hex: 0x5A5CF6)
    static let violet = Color(hex: 0x8B4DFF)
    static let red = Color(hex: 0xFF2E4D)
    static let pink = Color(hex: 0xFF4FA3)
    static let green = Color(hex: 0x2FD39A)
    static let amber = Color(hex: 0xFFB547)

    static let accent = LinearGradient(colors: [blue, indigo, violet], startPoint: .leading, endPoint: .trailing)
    static let accentDiagonal = LinearGradient(colors: [blue, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let youtube = LinearGradient(colors: [Color(hex: 0xFF3B3B), Color(hex: 0xFF1F5A)], startPoint: .top, endPoint: .bottom)
    static let progress = LinearGradient(colors: [violet, indigo, blue], startPoint: .leading, endPoint: .trailing)
}

/// Палитра темы: тёмная — как в референсе, светлая — та же композиция на светлом.
struct Palette {
    let isDark: Bool
    let bgTop: Color
    let bgBottom: Color
    let sidebar: Color
    let panel: Color
    let card: Color
    let cardHover: Color
    let field: Color
    let stroke: Color
    let strokeStrong: Color
    let text: Color
    let text2: Color
    let text3: Color
    let glowOpacity: Double

    static let dark = Palette(
        isDark: true,
        bgTop: Color(hex: 0x0B0D22),
        bgBottom: Color(hex: 0x080918),
        sidebar: Color(hex: 0x0D0F26),
        panel: Color(hex: 0x11142E),
        card: Color(hex: 0x161A3A),
        cardHover: Color(hex: 0x1C2148),
        field: Color(hex: 0x141834),
        stroke: Color.white.opacity(0.07),
        strokeStrong: Color.white.opacity(0.14),
        text: .white,
        text2: Color(hex: 0xA3A9CF),
        text3: Color(hex: 0x6B7199),
        glowOpacity: 1
    )

    static let light = Palette(
        isDark: false,
        bgTop: Color(hex: 0xF4F5FC),
        bgBottom: Color(hex: 0xECEEF8),
        sidebar: Color(hex: 0xFFFFFF),
        panel: Color(hex: 0xFFFFFF),
        card: Color(hex: 0xF6F7FD),
        cardHover: Color(hex: 0xEEF0FB),
        field: Color(hex: 0xFFFFFF),
        stroke: Color.black.opacity(0.07),
        strokeStrong: Color.black.opacity(0.13),
        text: Color(hex: 0x12142B),
        text2: Color(hex: 0x555C80),
        text3: Color(hex: 0x8C92B0),
        glowOpacity: 0.35
    )
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.dark
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

// MARK: - Базовые элементы

/// Карточка-контейнер со скруглением и тонкой обводкой.
struct PanelStyle: ViewModifier {
    @Environment(\.palette) private var p
    var radius: CGFloat = 18
    var fill: Color?

    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill ?? p.panel))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(p.stroke, lineWidth: 1))
    }
}

extension View {
    func panel(radius: CGFloat = 18, fill: Color? = nil) -> some View {
        modifier(PanelStyle(radius: radius, fill: fill))
    }
}

/// Основная кнопка с градиентом и мягким свечением.
struct GradientButton: View {
    let title: String
    var symbol: String? = "arrow.down.to.line"
    var height: CGFloat = 44
    var fullWidth = false
    var disabled = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol {
                    Image(systemName: symbol).font(.system(size: height > 48 ? 18 : 15, weight: .semibold))
                }
                Text(title).font(.system(size: height > 48 ? 16 : 14, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(height: height)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Brand.accent)
                    .brightness(hover && !disabled ? 0.06 : 0)
            )
            .shadow(color: Brand.indigo.opacity(disabled ? 0 : (hover ? 0.55 : 0.38)), radius: hover ? 16 : 12, y: 4)
            .opacity(disabled ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
    }
}

/// Круглая кнопка-иконка (пауза, папка, play…).
struct CircleIconButton: View {
    @Environment(\.palette) private var p
    let symbol: String
    var size: CGFloat = 36
    var tint: Color? = nil
    var help: String = ""
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.36, weight: .semibold))
                .foregroundStyle(tint ?? p.text)
                .frame(width: size, height: size)
                .background(Circle().fill(hover ? p.cardHover.opacity(1.6) : p.field))
                .overlay(Circle().strokeBorder(p.stroke, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

/// Плоская кнопка-иконка без фона (настройки, тема, «…»).
struct PlainIconButton: View {
    @Environment(\.palette) private var p
    let symbol: String
    var size: CGFloat = 18
    var help: String = ""
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .regular))
                .foregroundStyle(hover ? p.text : p.text2)
                .frame(width: size + 18, height: size + 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .onHover { hover = $0 }
    }
}

/// Полоса прогресса с градиентом.
struct ProgressBar: View {
    @Environment(\.palette) private var p
    let value: Double
    var height: CGFloat = 6
    var fill: AnyShapeStyle = AnyShapeStyle(Brand.progress)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(p.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.07))
                Capsule()
                    .fill(fill)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
                    .opacity(value > 0 ? 1 : 0)
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.3), value: value)
    }
}

/// Знак GetTheFile: градиентная плитка со стрелкой загрузки.
struct BrandLogo: View {
    var size: CGFloat = 46
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(LinearGradient(colors: [Brand.blue, Brand.violet, Brand.pink], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            )
            .overlay(
                Image(systemName: "arrow.down.to.line")
                    .font(.system(size: size * 0.42, weight: .heavy))
                    .foregroundStyle(.white)
            )
            .shadow(color: Brand.violet.opacity(0.45), radius: size * 0.22, y: size * 0.06)
    }
}

/// Круглая кнопка «play» поверх превью — нейтральная, без цветов конкретной площадки.
struct PlayBadge: View {
    var size: CGFloat = 46
    var body: some View {
        Circle()
            .fill(.black.opacity(0.45))
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .overlay(Image(systemName: "play.fill").font(.system(size: size * 0.38, weight: .bold)).foregroundStyle(.white).offset(x: size * 0.04))
    }
}

/// Красный знак «play» (оставлен для отметки YouTube в строках).
struct PlayLogo: View {
    var width: CGFloat = 52
    var body: some View {
        RoundedRectangle(cornerRadius: width * 0.26, style: .continuous)
            .fill(Brand.youtube)
            .frame(width: width, height: width * 0.72)
            .overlay(
                Image(systemName: "play.fill")
                    .font(.system(size: width * 0.3, weight: .black))
                    .foregroundStyle(.white)
                    .offset(x: width * 0.02)
            )
            .shadow(color: Brand.red.opacity(0.35), radius: width * 0.18, y: width * 0.05)
    }
}

/// Небольшой бейдж («4K», «HD», счётчики).
struct Badge: View {
    @Environment(\.palette) private var p
    let text: String
    var highlighted = false

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(highlighted ? .white : p.text2)
            .padding(.horizontal, 7)
            .frame(height: 20)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(highlighted ? AnyShapeStyle(Brand.accent) : AnyShapeStyle(p.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)))
            )
    }
}

/// Превью видео: картинка по ссылке, плашка длительности поверх.
struct Thumbnail: View {
    @Environment(\.palette) private var p
    let url: String?
    var duration: Double? = nil
    var width: CGFloat = 128
    var height: CGFloat = 72
    var radius: CGFloat = 10
    var symbol: String = "play.rectangle.fill"

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            AsyncImage(url: url.flatMap(URL.init(string:))) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    ZStack {
                        LinearGradient(colors: [Brand.indigo.opacity(0.45), Brand.violet.opacity(0.25)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                        Image(systemName: symbol)
                            .font(.system(size: min(width, height) * 0.32))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
            }
            .frame(width: width, height: height)
            .clipped()

            if let duration, duration > 0 {
                Text(Fmt.duration(duration))
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 5).fill(.black.opacity(0.72)))
                    .padding(6)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(p.stroke, lineWidth: 1))
    }
}

/// Заголовок раздела со счётчиком.
struct SectionTitle: View {
    @Environment(\.palette) private var p
    let title: String
    var count: Int? = nil

    var body: some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 18, weight: .semibold)).foregroundStyle(p.text)
            if let count {
                Text("\(count)")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(p.text)
                    .frame(minWidth: 24, minHeight: 24)
                    .background(Circle().fill(p.isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)))
            }
        }
    }
}

// MARK: - Прокрутка

private struct SnapshotModeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Рендер в PNG (отладочная самопроверка): ImageRenderer не рисует содержимое ScrollView.
    var snapshotMode: Bool {
        get { self[SnapshotModeKey.self] }
        set { self[SnapshotModeKey.self] = newValue }
    }
}

/// ScrollView без индикаторов; в режиме снимка — просто содержимое, прижатое к верху.
struct AppScroll<Content: View>: View {
    @Environment(\.snapshotMode) private var snapshot
    var indicators: ScrollIndicatorVisibility = .never
    @ViewBuilder let content: () -> Content

    var body: some View {
        if snapshot {
            VStack(spacing: 0) { content() }
                .frame(maxHeight: .infinity, alignment: .top)
                .clipped()
        } else {
            ScrollView { content() }.scrollIndicators(indicators)
        }
    }
}
