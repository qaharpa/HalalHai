import SwiftUI

/// The colours people can choose. They are the same as on the website. Green, red, amber and grey are kept for verdicts only.
enum AppTheme: String, CaseIterable, Identifiable {
    case blue, teal, violet, rose, coffee, charcoal
    var id: String { rawValue }
    /// Behind white text.
    var deep: UInt32 {
        switch self {
        case .blue: return 0x1B3F8B
        case .teal: return 0x0B5563
        case .violet: return 0x4A2F95
        case .rose: return 0x8F2560
        case .coffee: return 0x5A3A2A
        case .charcoal: return 0x2B323D
        }
    }
    /// For text and symbols in dark mode.
    var tint: UInt32 {
        switch self {
        case .blue: return 0x9DB8FF
        case .teal: return 0x7FD3E0
        case .violet: return 0xC3B1FF
        case .rose: return 0xFFA9D2
        case .coffee: return 0xE2BFA9
        case .charcoal: return 0xC3CCD9
        }
    }
}

enum AppMode: String, CaseIterable, Identifiable {
    case auto, light, dark
    var id: String { rawValue }
    /// Nothing means the phone's own setting is followed.
    var scheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum Theme {
    /// Set by AppSettings. Every screen watches the settings, so it redraws when this changes.
    static var current = AppTheme.blue
    static var brand: Color { dynamic(light: current.deep, dark: current.tint) }
    static var deep: Color { Color(uiColor: UIColor(hex: current.deep)) }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

/// Keeps lists and forms at a comfortable reading width on an iPad. Nothing changes on an iPhone.
private struct ReadableWidth: ViewModifier {
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, width > 780 ? (width - 720) / 2 : nil, for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension View {
    func readableWidth() -> some View { modifier(ReadableWidth()) }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension HalalStatus {
    var titleKey: String { "status." + rawValue }

    var symbol: String {
        switch self {
        case .halal: return "checkmark"
        case .haram: return "xmark"
        case .doubtful: return "exclamationmark"
        case .unknown: return "questionmark"
        }
    }

    /// For text and small icons on the page background.
    var color: Color {
        switch self {
        case .halal: return Theme.dynamic(light: 0x1C7143, dark: 0x63CE92)
        case .haram: return Theme.dynamic(light: 0xB3261E, dark: 0xFF9187)
        case .doubtful: return Theme.dynamic(light: 0x8F5400, dark: 0xF2B85C)
        case .unknown: return Theme.dynamic(light: 0x525D6B, dark: 0xAEB9C7)
        }
    }

    /// Behind white symbols, the same in light and dark mode.
    var sealColor: Color {
        switch self {
        case .halal: return Color(uiColor: UIColor(hex: 0x1C7143))
        case .haram: return Color(uiColor: UIColor(hex: 0xB3261E))
        case .doubtful: return Color(uiColor: UIColor(hex: 0x9A5B00))
        case .unknown: return Color(uiColor: UIColor(hex: 0x525D6B))
        }
    }
}

/// The eight-pointed khatam star found in tilework: two squares, one turned 45 degrees.
struct KhatamStar: Shape {
    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let inner = outer * cos(.pi / 4) / cos(.pi / 8)
        var path = Path()
        for i in 0..<16 {
            let radius = i.isMultiple(of: 2) ? outer : inner
            let angle = CGFloat(i) * .pi / 8 - .pi / 2
            let point = CGPoint(x: centre.x + radius * cos(angle), y: centre.y + radius * sin(angle))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

struct StatusSeal: View {
    var status: HalalStatus
    var size: CGFloat

    var body: some View {
        KhatamStar()
            .fill(status.sealColor)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: status.symbol)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

struct ProductImage: View {
    var url: URL?
    var size: CGFloat = 52

    var body: some View {
        AsyncImage(url: url) { image in
            image.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "basket").foregroundStyle(.secondary)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
