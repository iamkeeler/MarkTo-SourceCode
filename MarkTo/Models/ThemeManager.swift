import AppKit
import Combine

// MARK: - Theme Options
enum AppTheme: String, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .system:
            return "System"
        case .light:
            return "Light"
        case .dark:
            return "Dark"
        }
    }
    
    var systemImage: String {
        switch self {
        case .system:
            return "laptopcomputer"
        case .light:
            return "sun.max"
        case .dark:
            return "moon"
        }
    }
    
    var description: String {
        switch self {
        case .system:
            return "Follow system appearance"
        case .light:
            return "Always use light appearance"
        case .dark:
            return "Always use dark appearance"
        }
    }
    
    var nsAppearance: NSAppearance? {
        switch self {
        case .system:
            return nil // Let system decide
        case .light:
            return NSAppearance(named: .aqua)
        case .dark:
            return NSAppearance(named: .darkAqua)
        }
    }
}

// MARK: - Theme Manager
@MainActor
final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()
    static let preferenceKey = "selectedTheme"

    @Published var currentTheme: AppTheme {
        didSet {
            userDefaults.set(currentTheme.rawValue, forKey: Self.preferenceKey)
            applyAppearance()
        }
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        currentTheme = userDefaults.string(forKey: Self.preferenceKey)
            .flatMap(AppTheme.init(rawValue:)) ?? .system
    }

    func applyAppearance() {
        NSApplication.shared.appearance = currentTheme.nsAppearance
    }
}
