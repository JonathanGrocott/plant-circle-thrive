import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    let apiClient: APIClient

    @State private var apiBaseURLText = ""
    @State private var syncStatus = ""
    @State private var showAPIKey = false

    var body: some View {
        @Bindable var bindableAppState = appState

        Form {
            Section {
                PlantCircleHeroCard(
                    title: "Plant Circle Preferences",
                    subtitle: "Manage mode and catalog sync while keeping your advisor data fresh.",
                    symbol: "slider.horizontal.3"
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(Visibility.hidden)
                .listRowBackground(Color.clear)
            }

            Section("Mode") {
                Picker("User Mode", selection: $bindableAppState.mode) {
                    ForEach(UserMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("API") {
                TextField("API Base URL", text: $apiBaseURLText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .plantCircleField()

                Button("Save API URL") {
                    if let url = URL(string: apiBaseURLText) {
                        appState.apiBaseURL = url
                    }
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                Button("Sync Catalog") {
                    Task {
                        await syncCatalog()
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())

                if !syncStatus.isEmpty {
                    Text(syncStatus)
                        .font(.footnote)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
            }

            Section("AI Recommendations") {
                Toggle("Enable AI Recommendation Enhancements", isOn: $bindableAppState.aiRecommendationsEnabled)

                Toggle("Show API Key", isOn: $showAPIKey)

                if showAPIKey {
                    TextField("OpenAI API Key", text: $bindableAppState.openAIAPIKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .plantCircleField()
                } else {
                    SecureField("OpenAI API Key", text: $bindableAppState.openAIAPIKey)
                        .plantCircleField()
                }

                TextField("OpenAI Model", text: $bindableAppState.openAIModel)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .plantCircleField()

                Text("When enabled and key is set, scan recommendations are enriched with AI and tagged in results.")
                    .font(.footnote)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Settings")
        .onAppear {
            apiBaseURLText = appState.apiBaseURL.absoluteString
        }
    }

    @MainActor
    private func syncCatalog() async {
        do {
            let plants = try await apiClient.fetchCatalog(baseURL: appState.apiBaseURL)
            try CatalogCacheService.upsert(plants: plants, context: modelContext)
            syncStatus = "Catalog synced: \(plants.count) plants"
        } catch {
            syncStatus = "Sync failed. Using local cache."
        }
    }
}
