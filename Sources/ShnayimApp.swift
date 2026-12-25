import SwiftUI

extension Color {
    static func pair(_ light: UInt, _ dark: UInt) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                           blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
    static let paper = pair(0xFFFFFF, 0x17110E)
    static let cinnamon = pair(0x7E4126, 0xF0B48F)
    static let onCinnamon = pair(0xFFFFFF, 0x2A140A)
    static let pistachio = pair(0xC4EBDD, 0x24564A)
    static let pistachioSoft = pair(0xEEF9F5, 0x1C2C27)
    static let ink = pair(0x24160F, 0xF8EFE9)
    static let inkSoft = pair(0x5F4A3F, 0xCBB9AE)
}

/// ווים לבדיקות בלבד
enum Hooks {
    static var today: Date {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["UITEST_DATE"], let d = Week.iso.date(from: s) { return d }
        #endif
        return Date()
    }
    static func reset() {
        #if DEBUG
        if ProcessInfo.processInfo.environment["UITEST_RESET"] == "1", let id = Bundle.main.bundleIdentifier {
            UserDefaults.standard.removePersistentDomain(forName: id)
        }
        #endif
    }
}

@main
struct ShnayimApp: App {
    @StateObject private var store: Store

    init() {
        Hooks.reset()
        _store = StateObject(wrappedValue: Store())
    }

    var body: some Scene {
        WindowGroup {
            ShelfView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .tint(.cinnamon)
        }
    }
}
