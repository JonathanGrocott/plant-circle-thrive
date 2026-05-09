import SwiftUI
import SwiftData

enum RecommendationSource {
    case manualScan
    case arScan

    var title: String {
        switch self {
        case .manualScan:
            "Top Matches"
        case .arScan:
            "Suggested Plants"
        }
    }

    var subtitle: String {
        switch self {
        case .manualScan:
            "Recommendations based on your latest manual scan."
        case .arScan:
            "Recommendations generated from your AR scan of this exact spot."
        }
    }
}

struct RecommendationsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL

    let recommendations: [RecommendationScore]
    let recommendationEngine: RecommendationEngine
    var source: RecommendationSource = .manualScan
    var scanSummary: ARScanSummary? = nil
    var spotProfile: SpotProfile? = nil
    var onStartOver: (() -> Void)? = nil

    @State private var catalogPlantsByID: [String: PlantProfile] = [:]
    @State private var plantCheckRoute: PlantProfile?

    var body: some View {
        let displayScores = makeDisplayScores()

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PlantCircleHeroCard(
                    title: "Plant Circle Matches",
                    subtitle: "Curated beginner-friendly plants for your scanned indoor conditions.",
                    symbol: "leaf.fill"
                )

                summaryHeader

                Button {
                    openURL(DeepLinkService.storefrontHomeURL())
                } label: {
                    Text("Open Plant Circle Storefront")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                if source == .arScan {
                    Button {
                        appState.selectedRootTab = .places
                    } label: {
                        Text("View Ideal Places")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                    .disabled(scanSummary?.rankedAreaSummaries.isEmpty ?? true)

                    Button {
                        if let onStartOver {
                            onStartOver()
                        } else {
                            dismiss()
                        }
                    } label: {
                        Text("Do Another Scan")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())
                }

                if recommendations.isEmpty {
                    Text("No matches found yet. Try a fresh scan.")
                        .font(.subheadline)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                        .plantCircleCard()
                } else {
                    ForEach(recommendations) { item in
                        recommendationCard(item, displayScore: displayScores[item.id] ?? roundedScore(for: item))
                    }
                }
            }
            .padding(16)
        }
        .background(Color.clear)
        .plantCircleScreen()
        .navigationTitle(source.title)
        .navigationDestination(item: $plantCheckRoute) { _ in
            PlantCheckView(
                recommendationEngine: recommendationEngine,
                isPresentedFromRecommendations: true
            )
        }
        .task {
            do {
                let plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
                catalogPlantsByID = Dictionary(uniqueKeysWithValues: plants.map { ($0.id, $0) })
            } catch {
                catalogPlantsByID = [:]
            }
        }
    }

    @ViewBuilder
    private var summaryHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(source.subtitle)
                .font(.subheadline)
                .foregroundStyle(PlantCircleTheme.secondaryText)

            if let spotProfile {
                HStack(spacing: 14) {
                    stat(label: "Light", value: "\(Int(spotProfile.normalizedLux)) lx")
                    stat(label: "Light Zone", value: spotProfile.lightCategory.title)
                    stat(label: "Confidence", value: "\(Int(spotProfile.confidence * 100))%")
                }
            }

            if let scanSummary {
                Text("AR samples: \(scanSummary.totalSamples) • best zones: \(scanSummary.bestSamples)")
                    .font(.caption)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }

            if appState.latestRecommendationsUsedAI {
                Text("AI recommendations used\(appState.latestRecommendationsAIModel.map { " (\($0))" } ?? "")")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.15), in: Capsule())
            }
        }
        .plantCircleCard()
    }

    @ViewBuilder
    private func stat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption)
                .foregroundStyle(PlantCircleTheme.secondaryText)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.body)
        }
    }

    @ViewBuilder
    private func recommendationCard(_ item: RecommendationScore, displayScore: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PlantProductImageView(urlString: item.plant.productImageURL)

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.plant.name)
                        .font(.headline)
                        .foregroundStyle(PlantCircleTheme.title)
                    Text(item.plant.scientificName)
                        .font(.subheadline)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
                Spacer()
                Text("\(displayScore)")
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(PlantCircleTheme.body)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(zoneColor(item.placementZone).opacity(0.2), in: Capsule())
            }

            Text(item.plant.shortDescription)
                .font(.callout)
                .foregroundStyle(PlantCircleTheme.body)

            if let care = item.plant.careProfile {
                HStack(spacing: 8) {
                    Text("Care: \(care.careLevel.rawValue.capitalized)")
                    if let minDays = care.wateringIntervalDaysMin, let maxDays = care.wateringIntervalDaysMax {
                        Text("Water: \(Int(minDays))-\(Int(maxDays))d")
                    }
                    if let humidityMin = care.humidityPercentMin, let humidityMax = care.humidityPercentMax {
                        Text("Humidity: \(Int(humidityMin))-\(Int(humidityMax))%")
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.secondaryText)
            }

            Text("Zones: \(item.plant.preferredLightCategories.map(\.title).joined(separator: ", "))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.secondaryText)

            ForEach(item.reasons, id: \.self) { reason in
                Text("• \(reason)")
                    .font(.caption)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }

            VStack(spacing: 10) {
                if item.plant.productVariantID != nil {
                    let quantityInCart = appState.cartQuantity(for: item.plant)

                    Button {
                        addToCart(item.plant)
                    } label: {
                        Text(quantityInCart > 0 ? "Add Another" : "Add to Cart")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                    .disabled(item.plant.isProductAvailable == false)

                    if quantityInCart > 0 {
                        Text("\(quantityInCart) in cart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(PlantCircleTheme.secondaryText)
                    }
                }

                Button {
                    openURL(DeepLinkService.storefrontProductURL(path: item.plant.productPath))
                } label: {
                    Text("Open Product")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                Button {
                    checkPlant(item.plant)
                } label: {
                    Text("Check This Plant")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())
            }
        }
        .plantCircleCard()
    }

    private func checkPlant(_ plant: PlantProfile) {
        let resolvedPlant = catalogPlantsByID[plant.id] ?? plant
        appState.selectedPlant = resolvedPlant
        plantCheckRoute = resolvedPlant
    }

    private func addToCart(_ plant: PlantProfile) {
        let resolvedPlant = catalogPlantsByID[plant.id] ?? plant
        appState.addToCart(resolvedPlant)
    }

    private func makeDisplayScores() -> [String: Int] {
        var usedScores = Set<Int>()
        var scores: [String: Int] = [:]

        for (index, item) in recommendations.enumerated() {
            var score = min(99, max(1, roundedScore(for: item) - index))

            while usedScores.contains(score), score > 1 {
                score -= 1
            }

            while usedScores.contains(score), score < 99 {
                score += 1
            }

            usedScores.insert(score)
            scores[item.id] = score
        }

        return scores
    }

    private func roundedScore(for item: RecommendationScore) -> Int {
        min(99, max(1, Int((item.score * 100).rounded())))
    }

    private func zoneColor(_ zone: PlacementZone) -> Color {
        switch zone {
        case .best: .green
        case .acceptable: .orange
        case .avoid: .red
        }
    }
}
