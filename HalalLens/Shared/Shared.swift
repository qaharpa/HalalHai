import SwiftUI

// Used by the iPhone and iPad app and by the Apple Watch app.

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, ar, ur, fr
    var id: String { rawValue }
    var name: String {
        switch self {
        case .en: return "English"
        case .ar: return "العربية"
        case .ur: return "اردو"
        case .fr: return "Français"
        }
    }
    var isRightToLeft: Bool { self == .ar || self == .ur }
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
