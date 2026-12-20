import AppKit
import Foundation
import SwiftUI

@Observable
final class AppSettings {
    static let shared = AppSettings()

    private enum Keys {
        static let bodyFont = "settings.bodyFont"
        static let codeFont = "settings.codeFont"
        static let bodySize = "settings.bodySize"
        static let codeSize = "settings.codeSize"
        static let appearance = "settings.appearance"
        static let focusMode = "settings.focusMode"
        static let density = "settings.density"
        static let accent = "settings.accent"
        static let theme = "settings.theme"
        static let libraryOrder = "settings.libraryOrder"
    }

    enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
        var label: String {
            switch self {
            case .system: "System"
            case .light: "Light"
            case .dark: "Dark"
            }
        }

        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    enum Density: String, CaseIterable, Identifiable {
        case comfortable, compact
        var id: String { rawValue }
        var label: String {
            switch self {
            case .comfortable: "Comfortable"
            case .compact: "Compact"
            }
        }

        var lineSpacing: CGFloat {
            self == .comfortable ? 6 : 2
        }
    }

    enum LibraryOrder: String, CaseIterable, Identifiable {
        case recent, alphabetical, created

        var id: String { rawValue }

        var label: String {
            switch self {
            case .recent: "Recently accessed"
            case .alphabetical: "Alphabetical"
            case .created: "Date created"
            }
        }
    }

    enum Theme: String, CaseIterable, Identifiable {
        case plain, paper

        var id: String { rawValue }

        var label: String {
            switch self {
            case .plain: "Plain"
            case .paper: "Paper"
            }
        }
    }

    enum Accent: String, CaseIterable, Identifiable {
        case system, blue, purple, pink, red, orange, yellow, green, gray

        var id: String { rawValue }

        var label: String {
            switch self {
            case .system: "Multicolor"
            case .blue: "Blue"
            case .purple: "Purple"
            case .pink: "Pink"
            case .red: "Red"
            case .orange: "Orange"
            case .yellow: "Yellow"
            case .green: "Green"
            case .gray: "Gray"
            }
        }

        var color: Color {
            Color(nsColor: nsColor)
        }

        var nsColor: NSColor {
            switch self {
            case .system:
                return .controlAccentColor
            case .blue:
                return NSColor(srgbRed: 0.04, green: 0.52, blue: 1.0, alpha: 1)
            case .purple:
                return NSColor(srgbRed: 0.69, green: 0.32, blue: 0.87, alpha: 1)
            case .pink:
                return NSColor(srgbRed: 1.0, green: 0.22, blue: 0.37, alpha: 1)
            case .red:
                return NSColor(srgbRed: 1.0, green: 0.27, blue: 0.23, alpha: 1)
            case .orange:
                return NSColor(srgbRed: 1.0, green: 0.58, blue: 0.0, alpha: 1)
            case .yellow:
                return NSColor(srgbRed: 1.0, green: 0.80, blue: 0.0, alpha: 1)
            case .green:
                return NSColor(srgbRed: 0.20, green: 0.78, blue: 0.35, alpha: 1)
            case .gray:
                return NSColor(srgbRed: 0.56, green: 0.56, blue: 0.58, alpha: 1)
            }
        }

        /// Text and marks drawn on a solid fill of this accent.
        var ink: Color {
            let color = nsColor.usingColorSpace(.sRGB) ?? nsColor
            let luminance = (0.2126 * color.redComponent) + (0.7152 * color.greenComponent) + (0.0722 * color.blueComponent)
            return luminance > 0.62 ? Color.black.opacity(0.88) : .white
        }
    }

    var bodyFontName: String {
        didSet { UserDefaults.standard.set(bodyFontName, forKey: Keys.bodyFont) }
    }

    var codeFontName: String {
        didSet { UserDefaults.standard.set(codeFontName, forKey: Keys.codeFont) }
    }

    var bodyFontSize: Double {
        didSet { UserDefaults.standard.set(bodyFontSize, forKey: Keys.bodySize) }
    }

    var codeFontSize: Double {
        didSet { UserDefaults.standard.set(codeFontSize, forKey: Keys.codeSize) }
    }

    var appearance: Appearance {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    var focusMode: Bool {
        didSet { UserDefaults.standard.set(focusMode, forKey: Keys.focusMode) }
    }

    var density: Density {
        didSet { UserDefaults.standard.set(density.rawValue, forKey: Keys.density) }
    }

    var accent: Accent {
        didSet { UserDefaults.standard.set(accent.rawValue, forKey: Keys.accent) }
    }

    var theme: Theme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme) }
    }

    var libraryOrder: LibraryOrder {
        didSet { UserDefaults.standard.set(libraryOrder.rawValue, forKey: Keys.libraryOrder) }
    }

    private init() {
        let defaults = UserDefaults.standard
        bodyFontName = defaults.string(forKey: Keys.bodyFont) ?? "New York"
        codeFontName = defaults.string(forKey: Keys.codeFont) ?? "SF Mono"
        bodyFontSize = defaults.object(forKey: Keys.bodySize) as? Double ?? 16
        codeFontSize = defaults.object(forKey: Keys.codeSize) as? Double ?? 13
        appearance = Appearance(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        focusMode = defaults.bool(forKey: Keys.focusMode)
        density = Density(rawValue: defaults.string(forKey: Keys.density) ?? "") ?? .comfortable
        accent = Accent(rawValue: defaults.string(forKey: Keys.accent) ?? "") ?? .system
        theme = Theme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .plain
        libraryOrder = LibraryOrder(rawValue: defaults.string(forKey: Keys.libraryOrder) ?? "") ?? .recent
    }

    var bodyFont: Font {
        .custom(bodyFontName, size: bodyFontSize)
    }

    var codeFont: Font {
        .custom(codeFontName, size: codeFontSize)
    }

    var nsBodyFont: NSFont {
        NSFont(name: bodyFontName, size: bodyFontSize) ?? .systemFont(ofSize: bodyFontSize)
    }

    var nsCodeFont: NSFont {
        NSFont(name: codeFontName, size: codeFontSize) ?? .monospacedSystemFont(ofSize: codeFontSize, weight: .regular)
    }
}
