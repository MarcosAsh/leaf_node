import SwiftUI

@main
struct LeafNodeApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var gardenManager = MyGardenManager()
    @State private var hasCompletedOnboarding = UserDefaults.standard.bool(forKey: "hasCompletedOnboarding")

    var body: some Scene {
        WindowGroup {
            ZStack {
                if hasCompletedOnboarding {
                    ContentView(settings: settings, gardenManager: gardenManager)
                        .transition(.opacity.combined(with: .scale(scale: 0.95)))
                } else {
                    OnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding)
                        .transition(.opacity)
                }
            }
            .animation(.spring(response: 0.5), value: hasCompletedOnboarding)
            .preferredColorScheme(settings.preferredColorScheme)
        }
    }
}
