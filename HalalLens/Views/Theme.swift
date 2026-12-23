import SwiftUI

/// Cobalt from Iznik tiles is the app's own colour. Green, red, amber and grey are kept for verdicts only.
enum Theme {
    static let brand = dynamic(light: 0x1B3F8B, dark: 0x9DB8FF)
    static let cobalt = Color(uiColor: UIColor(hex: 0x1B3F8B))

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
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
