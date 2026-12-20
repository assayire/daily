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

    private init() {
        let defaults = UserDefaults.standard
        bodyFontName = defaults.string(forKey: Keys.bodyFont) ?? "New York"
        codeFontName = defaults.string(forKey: Keys.codeFont) ?? "SF Mono"
        bodyFontSize = defaults.object(forKey: Keys.bodySize) as? Double ?? 16
        codeFontSize = defaults.object(forKey: Keys.codeSize) as? Double ?? 13
        appearance = Appearance(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        focusMode = defaults.bool(forKey: Keys.focusMode)
        density = Density(rawValue: defaults.string(forKey: Keys.density) ?? "") ?? .comfortable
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
