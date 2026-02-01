import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var historyManager: HistoryManager
    @State private var showClearConfirmation = false

    var body: some View {
        NavigationStack {
            List {
                // Appearance
                Section {
                    Picker("Appearance", selection: $settings.colorScheme) {
                        ForEach(ColorSchemeOption.allCases, id: \.self) { option in
                            Label(option.displayName, systemImage: option.icon)
                                .tag(option)
                        }
                    }
                } header: {
                    Label("Appearance", systemImage: "paintbrush")
                } footer: {
                    Text("Choose how LeafNode looks on your device.")
                }

                // Data
                Section {
                    HStack {
                        Text("Saved Diagnoses")
                        Spacer()
                        Text("\(historyManager.entries.count)")
                            .foregroundStyle(.secondary)
                    }

                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("Clear History", systemImage: "trash")
                    }
                    .disabled(historyManager.entries.isEmpty)
                } header: {
                    Label("Data", systemImage: "externaldrive")
                }

                // About
                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundStyle(.secondary)
                    }

                    Link(destination: URL(string: "https://github.com/MarcosAsh/leaf_node")!) {
                        HStack {
                            Text("Source Code")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Label("About", systemImage: "info.circle")
                } footer: {
                    Text("LeafNode is open source and free to use.")
                }

                // Credits
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Made with")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 16) {
                            Label("SwiftUI", systemImage: "swift")
                            Label("CoreML", systemImage: "brain")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                // Developer / Testing
                Section {
                    Button {
                        withAnimation {
                            historyManager.loadSampleData()
                        }
                    } label: {
                        Label("Load Sample Data", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Label("Developer", systemImage: "hammer")
                } footer: {
                    Text("Load sample diagnosis entries for testing the app.")
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog(
                "Clear History",
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear All", role: .destructive) {
                    withAnimation {
                        historyManager.clearHistory()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will delete all saved diagnoses. This action cannot be undone.")
            }
        }
    }
}
