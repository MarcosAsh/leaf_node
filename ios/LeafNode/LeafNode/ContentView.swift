import SwiftUI

struct ContentView: View {
    @StateObject private var database = DatabaseService()
    @StateObject private var historyManager = HistoryManager()
    @ObservedObject var settings: AppSettings
    @ObservedObject var gardenManager: MyGardenManager

    @State private var selectedTab = 0

    // Vibrant leaf green
    private let leafGreen = Color(red: 0.2, green: 0.65, blue: 0.4)

    var body: some View {
        TabView(selection: $selectedTab) {
            DiagnoseView(database: database, historyManager: historyManager)
                .tabItem {
                    Label("Diagnose", systemImage: "leaf.arrow.triangle.circlepath")
                }
                .tag(0)

            MyGardenView(gardenManager: gardenManager, database: database)
                .tabItem {
                    Label("Garden", systemImage: "leaf.circle")
                }
                .tag(1)

            HistoryView(historyManager: historyManager, database: database)
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
                .tag(2)

            SettingsView(settings: settings, historyManager: historyManager)
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
                .tag(3)
        }
        .tint(leafGreen)
    }
}
