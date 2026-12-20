import SwiftUI

enum DailyTheme {
    static let columnWidth: CGFloat = 720

    static func paper(_ scheme: ColorScheme, theme: AppSettings.Theme) -> Color {
        switch theme {
        case .plain:
            return Color(nsColor: .windowBackgroundColor)
        case .paper:
            return scheme == .dark
                ? Color(red: 0.118, green: 0.112, blue: 0.102)
                : Color(red: 0.969, green: 0.953, blue: 0.925)
        }
    }

    static func sheet(_ scheme: ColorScheme, theme: AppSettings.Theme) -> Color {
        switch theme {
        case .plain:
            return Color(nsColor: .controlBackgroundColor)
        case .paper:
            return scheme == .dark
                ? Color(red: 0.149, green: 0.141, blue: 0.128)
                : Color(red: 0.988, green: 0.980, blue: 0.962)
        }
    }
}
