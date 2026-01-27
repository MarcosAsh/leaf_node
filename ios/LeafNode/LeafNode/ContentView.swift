import SwiftUI

struct ContentView: View {
    @StateObject private var database = DatabaseService()

    var body: some View {
        TabView {
            DiagnoseView(database: database)
                .tabItem {
                    Label("Diagnose", systemImage: "leaf.arrow.triangle.circlepath")
                }

            PlantListView(database: database)
                .tabItem {
                    Label("Plants", systemImage: "leaf")
                }
        }
        .tint(.green)
    }
}
