import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    @State private var syncStatus = ""
    @State private var showAPIKey = false

    var body: some View {
        @Bindable var bindableAppState = appState

        Form {
            Section {
                PlantCircleHeroCard(
                    title: appState.mode == .staff ? "Staff Settings" : "Plant Circle Settings",
                    subtitle: appState.mode == .staff ? "Manage demo tools, catalog sync, and recommendation tuning." : "Manage your advisor experience.",
                    symbol: appState.mode == .staff ? "person.crop.rectangle.stack" : "slider.horizontal.3"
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

            if appState.mode == .consumer {
                Section("Advisor") {
                    Button {
                        appState.reopenAdvisorOnboarding()
                    } label: {
                        Label("Restart Advisor Setup", systemImage: "arrow.counterclockwise.circle")
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())

                    if let latestSpot = appState.latestSpotProfile {
                        LabeledContent("Latest light", value: "\(Int(latestSpot.normalizedLux.rounded())) lx")
                        LabeledContent("Light category", value: latestSpot.lightCategory.rawValue.capitalized)
                    }
                }
            } else {
                Section("Staff Tools") {
                    Button("Refresh Storefront Catalog") {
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
                    Toggle("Enable AI Enhancements", isOn: $bindableAppState.aiRecommendationsEnabled)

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
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Settings")
    }

    @MainActor
    private func syncCatalog() async {
        do {
            let products = try await ShopifyCatalogService.fetchStorefrontProducts()
            let plants = ShopifyCatalogService.buildCatalog(from: products, curatedSeeds: SeedCatalog.plants)
            try CatalogCacheService.upsert(plants: plants, context: modelContext)
            syncStatus = "Catalog refreshed: \(plants.count) plants"
        } catch {
            syncStatus = "Refresh failed. Using local cache."
        }
    }
}
