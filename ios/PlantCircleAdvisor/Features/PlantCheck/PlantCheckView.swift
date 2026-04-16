import SwiftData
import SwiftUI

struct PlantCheckView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    let recommendationEngine: RecommendationEngine

    @State private var selectedPlantID: String?
    @State private var result: PlantCheckResult?
    @State private var plants: [PlantProfile] = []

    var body: some View {
        Form {
            Section {
                PlantCircleHeroCard(
                    title: "Plant Suitability Check",
                    subtitle: "Choose a plant and see if your latest scanned spot is a pass, caution, or fail.",
                    symbol: "leaf.circle"
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(Visibility.hidden)
                .listRowBackground(Color.clear)
            }

            Section("Plant") {
                Picker("Selected Plant", selection: $selectedPlantID) {
                    ForEach(plants, id: \.id) { plant in
                        Text(plant.name).tag(Optional(plant.id))
                    }
                }

                if let selectedPlant {
                    VStack(alignment: .leading, spacing: 12) {
                        PlantProductImageView(urlString: selectedPlant.productImageURL, height: 170, cornerRadius: 18)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(selectedPlant.name)
                                .font(.headline)
                                .foregroundStyle(PlantCircleTheme.title)
                            Text(selectedPlant.scientificName)
                                .font(.subheadline)
                                .foregroundStyle(PlantCircleTheme.secondaryText)
                            Text(selectedPlant.shortDescription)
                                .font(.footnote)
                                .foregroundStyle(PlantCircleTheme.body)
                        }

                        Button("Open Product") {
                            openURL(DeepLinkService.storefrontProductURL(path: selectedPlant.productPath))
                        }
                        .buttonStyle(PlantCircleSecondaryButtonStyle())
                    }
                    .padding(.vertical, 6)
                }
            }

            Section("Analyze") {
                Button("Check Spot Fit") {
                    evaluate()
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(appState.latestSpotProfile == nil || selectedPlantID == nil)
            }

            if let latestSpot = appState.latestSpotProfile {
                Section("Current Spot") {
                    LabeledContent("Light", value: "\(Int(latestSpot.normalizedLux)) lx")
                    LabeledContent("Category", value: latestSpot.lightCategory.rawValue.capitalized)
                }
            }

            if let result {
                Section("Result") {
                    Text(result.result.rawValue.capitalized)
                        .font(.headline)
                    Text(result.explanation)
                    ForEach(result.tips, id: \.self) { tip in
                        Text("• \(tip)")
                    }
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Check Plant")
        .task {
            if let preselected = appState.selectedPlant {
                selectedPlantID = preselected.id
            }
            do {
                plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
                if selectedPlantID == nil {
                    selectedPlantID = plants.first?.id
                }
            } catch {
                plants = SeedCatalog.plants
                selectedPlantID = plants.first?.id
            }
        }
        .onChange(of: appState.selectedPlant?.id) { _, newValue in
            guard let newValue else { return }
            selectedPlantID = newValue
        }
    }

    private func evaluate() {
        guard
            let latestSpot = appState.latestSpotProfile,
            let selectedPlantID,
            let plant = plants.first(where: { $0.id == selectedPlantID })
        else {
            return
        }

        result = recommendationEngine.evaluate(plant: plant, for: latestSpot)
    }

    private var selectedPlant: PlantProfile? {
        guard let selectedPlantID else { return nil }
        return plants.first(where: { $0.id == selectedPlantID })
    }
}
