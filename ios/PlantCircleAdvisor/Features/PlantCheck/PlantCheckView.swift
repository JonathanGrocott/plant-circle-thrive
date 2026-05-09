import SwiftData
import SwiftUI

struct PlantCheckView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    let recommendationEngine: RecommendationEngine
    var isPresentedFromRecommendations = false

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

                        if selectedPlant.productVariantID != nil {
                            let quantityInCart = appState.cartQuantity(for: selectedPlant)

                            Button(quantityInCart > 0 ? "Add Another" : "Add to Cart") {
                                appState.addToCart(selectedPlant)
                            }
                            .buttonStyle(PlantCirclePrimaryButtonStyle())
                            .disabled(selectedPlant.isProductAvailable == false)

                            if quantityInCart > 0 {
                                Text("\(quantityInCart) in cart")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(PlantCircleTheme.secondaryText)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }

            Section("Analyze") {
                if let result {
                    resultCard(result)

                    Button("Check Again") {
                        evaluate()
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())
                } else {
                    Button("Check Spot Fit") {
                        evaluate()
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                    .disabled(appState.latestSpotProfile == nil || selectedPlantID == nil)
                }
            }

            if !appState.latestRecommendations.isEmpty {
                Section {
                    Button("Back to Recommendations") {
                        if isPresentedFromRecommendations {
                            dismiss()
                        } else {
                            appState.selectedRootTab = .advisor
                        }
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())
                }
            }

            if let latestSpot = appState.latestSpotProfile {
                Section("Current Spot") {
                    LabeledContent("Light", value: "\(Int(latestSpot.normalizedLux)) lx")
                    LabeledContent("Light Zone", value: latestSpot.lightCategory.title)
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Check Plant")
        .task {
            do {
                plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
            } catch {
                plants = SeedCatalog.plants
            }
            applyPreselectedPlant()
            if selectedPlantID == nil {
                selectedPlantID = plants.first?.id
            }
        }
        .onChange(of: appState.selectedPlant?.id) { _, newValue in
            guard let newValue else { return }
            applyPreselectedPlant()
            selectedPlantID = newValue
            result = nil
        }
        .onChange(of: selectedPlantID) {
            result = nil
        }
    }

    @ViewBuilder
    private func resultCard(_ result: PlantCheckResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: resultIcon(for: result.result))
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(resultColor(for: result.result))
                    .frame(width: 34, height: 34)
                    .background(resultColor(for: result.result).opacity(0.16), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Result")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                    Text(result.result.rawValue.capitalized)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(PlantCircleTheme.title)
                }
            }

            Text(result.explanation)
                .font(.callout)
                .foregroundStyle(PlantCircleTheme.body)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(result.tips, id: \.self) { tip in
                    Label(tip, systemImage: "checkmark.circle")
                        .font(.footnote)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private func evaluate() {
        guard
            let latestSpot = appState.latestSpotProfile,
            let plant = selectedPlant
        else {
            return
        }

        result = recommendationEngine.evaluate(plant: plant, for: latestSpot)
    }

    private func applyPreselectedPlant() {
        guard let preselected = appState.selectedPlant else { return }
        if !plants.contains(where: { $0.id == preselected.id }) {
            plants.insert(preselected, at: 0)
        }
        selectedPlantID = preselected.id
    }

    private var selectedPlant: PlantProfile? {
        guard let selectedPlantID else { return nil }
        return plants.first(where: { $0.id == selectedPlantID })
            ?? appState.selectedPlant.flatMap { $0.id == selectedPlantID ? $0 : nil }
    }

    private func resultColor(for result: PlantAdequacyResult) -> Color {
        switch result {
        case .pass: .green
        case .caution: .orange
        case .fail: .red
        }
    }

    private func resultIcon(for result: PlantAdequacyResult) -> String {
        switch result {
        case .pass: "checkmark.seal.fill"
        case .caution: "exclamationmark.triangle.fill"
        case .fail: "xmark.octagon.fill"
        }
    }
}
