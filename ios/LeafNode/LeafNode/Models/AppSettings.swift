import SwiftUI

class AppSettings: ObservableObject {
    @Published var colorScheme: ColorSchemeOption {
        didSet {
            UserDefaults.standard.set(colorScheme.rawValue, forKey: "colorScheme")
        }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: "colorScheme") ?? ColorSchemeOption.system.rawValue
        self.colorScheme = ColorSchemeOption(rawValue: saved) ?? .system
    }

    var preferredColorScheme: ColorScheme? {
        switch colorScheme {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

enum ColorSchemeOption: String, CaseIterable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }
}
