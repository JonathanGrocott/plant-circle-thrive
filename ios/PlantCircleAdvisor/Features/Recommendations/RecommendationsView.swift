import SwiftUI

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
    @Environment(\.openURL) private var openURL

    let recommendations: [RecommendationScore]
    var source: RecommendationSource = .manualScan
    var scanSummary: ARScanSummary? = nil
    var spotProfile: SpotProfile? = nil

    var body: some View {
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

                if recommendations.isEmpty {
                    Text("No matches found yet. Try a fresh scan.")
                        .font(.subheadline)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                        .plantCircleCard()
                } else {
                    ForEach(recommendations) { item in
                        recommendationCard(item)
                    }
                }
            }
            .padding(16)
        }
        .background(Color.clear)
        .plantCircleScreen()
        .navigationTitle(source.title)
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
                    stat(label: "Category", value: spotProfile.lightCategory.rawValue.capitalized)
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
    private func recommendationCard(_ item: RecommendationScore) -> some View {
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
                Text("\(Int(item.score * 100))")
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

            ForEach(item.reasons, id: \.self) { reason in
                Text("• \(reason)")
                    .font(.caption)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }

            HStack(spacing: 10) {
                Button("Check This Plant") {
                    appState.selectedPlant = item.plant
                    appState.selectedRootTab = .check
                    dismiss()
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                Button {
                    openURL(DeepLinkService.storefrontProductURL(path: item.plant.productPath))
                } label: {
                    Text("Open Product")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
            }
        }
        .plantCircleCard()
    }

    private func zoneColor(_ zone: PlacementZone) -> Color {
        switch zone {
        case .best: .green
        case .acceptable: .orange
        case .avoid: .red
        }
    }
}
