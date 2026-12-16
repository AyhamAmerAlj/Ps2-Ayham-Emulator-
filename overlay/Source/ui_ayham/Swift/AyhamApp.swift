import SwiftUI

@main
struct AyhamApp: App {
    @AppStorage("appLanguage") private var language = "system"   // system | en | ar
    @AppStorage("appearance") private var appearance = "system"  // system | light | dark
    @StateObject private var settings: SettingsStore
    @StateObject private var library = LibraryStore()
    @StateObject private var controllers = ControllerManager.shared

    init() {
        AyhamEngine.bootstrap()   // must run before anything reads engine preferences
        _settings = StateObject(wrappedValue: SettingsStore())
    }

    private var effectiveLanguage: String {
        if language != "system" { return language }
        return Locale.preferredLanguages.first?.hasPrefix("ar") == true ? "ar" : "en"
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(library)
                .environmentObject(controllers)
                .environment(\.locale, Locale(identifier: effectiveLanguage))
                .environment(\.layoutDirection, effectiveLanguage == "ar" ? .rightToLeft : .leftToRight)
                .preferredColorScheme(appearance == "dark" ? .dark : appearance == "light" ? .light : nil)
                .onAppear { Localizer.language = effectiveLanguage }
                .onChange(of: language) { _ in Localizer.language = effectiveLanguage }
        }
    }
}

/// Looks strings up in the chosen language bundle (for places that need a `String`, not a `Text`).
enum Localizer {
    static var language = "en"
    static func tr(_ key: String) -> String {
        if let path = Bundle.main.path(forResource: language, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle.localizedString(forKey: key, value: key, table: nil)
        }
        return key
    }
}

func L(_ key: String) -> String { Localizer.tr(key) }
