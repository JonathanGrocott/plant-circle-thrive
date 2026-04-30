import SwiftData
import SwiftUI

struct ScanSpotView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    let sensorService: SensorFusionService
    let recommendationEngine: RecommendationEngine
    private let llmRecommendationService = LLMRecommendationService()

    @State private var context = SpotContext(
        roomType: .livingRoom,
        windowDistanceMeters: 1.5,
        windowDirection: .east,
        obstructionLevel: .light
    )
    @State private var isScanning = false
    @State private var errorMessage: String?
    @State private var showRecommendations = false
    @State private var permissionStatus = SensorFusionService.PermissionStatus(camera: .notDetermined, location: .notDetermined)
    @State private var isRequestingPermissions = false

    var body: some View {
        Form {
            Section {
                PlantCircleHeroCard(
                    title: "Indoor Light Scan",
                    subtitle: "Capture room context and light direction to find plants that thrive here.",
                    symbol: "camera.metering.matrix"
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(Visibility.hidden)
                .listRowBackground(Color.clear)
            }

            Section("Setup") {
                PermissionsCard(
                    status: permissionStatus,
                    isRequesting: isRequestingPermissions
                ) {
                    Task {
                        isRequestingPermissions = true
                        let updatedStatus = await sensorService.requestPermissions()
                        await MainActor.run {
                            permissionStatus = updatedStatus
                            isRequestingPermissions = false
                        }
                    }
                } openSettingsAction: {
                    sensorService.openSystemSettings()
                }

                Picker("Room", selection: $context.roomType) {
                    ForEach(RoomType.allCases) { room in
                        Text(room.title).tag(room)
                    }
                }

                Picker("Window Direction", selection: $context.windowDirection) {
                    ForEach(WindowDirection.allCases) { direction in
                        Text(direction.title).tag(direction)
                    }
                }

                Stepper(value: $context.windowDistanceMeters, in: 0.2...8.0, step: 0.1) {
                    Text("Distance to window: \(context.windowDistanceMeters.formatted(.number.precision(.fractionLength(1))))m")
                }

                Picker("Obstructions", selection: $context.obstructionLevel) {
                    ForEach(ObstructionLevel.allCases) { level in
                        Text(level.rawValue.capitalized).tag(level)
                    }
                }
            }

            Section("Analyze") {
                Button {
                    Task {
                        await scanSpot()
                    }
                } label: {
                    if isScanning {
                        ProgressView("Scanning spot...")
                    } else {
                        Text("Scan This Spot")
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(isScanning)
            }

            if let profile = appState.latestSpotProfile {
                Section("Latest Reading") {
                    LabeledContent("Estimated Lux", value: "\(Int(profile.normalizedLux)) lx")
                    LabeledContent("Light Category", value: profile.lightCategory.rawValue.capitalized)
                    LabeledContent("Confidence", value: "\(Int(profile.confidence * 100))%")
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Scan Spot")
        .navigationDestination(isPresented: $showRecommendations) {
            RecommendationsView(
                recommendations: appState.latestRecommendations,
                recommendationEngine: recommendationEngine
            )
        }
        .task {
            permissionStatus = sensorService.currentPermissionStatus()
            sensorService.startMonitoring()
            try? CatalogCacheService.ensureSeedData(context: modelContext)
        }
        .onDisappear {
            sensorService.stopMonitoring()
        }
    }

    @MainActor
    private func scanSpot() async {
        isScanning = true
        defer { isScanning = false }

        let snapshot = await sensorService.captureSnapshot(context: context)
        let profile = recommendationEngine.classifySpot(snapshot: snapshot, context: context)

        do {
            let plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
            let recommendations = recommendationEngine.recommend(for: profile, plants: plants)
            let enrichment = await llmRecommendationService.enrichRecommendations(
                Array(recommendations.prefix(10)),
                spot: profile,
                settings: appState.aiRecommendationSettings
            )
            appState.latestSnapshot = snapshot
            appState.latestSpotProfile = profile
            appState.latestRecommendations = enrichment.recommendations
            appState.latestRecommendationsUsedAI = enrichment.usedAI
            appState.latestRecommendationsAIModel = enrichment.model
            showRecommendations = true
            errorMessage = nil

            let stored = StoredScan(
                estimatedLux: snapshot.estimatedLux,
                headingDegrees: snapshot.compassHeadingDegrees,
                windowDirectionRaw: context.windowDirection.rawValue,
                roomTypeRaw: context.roomType.rawValue
            )
            modelContext.insert(stored)
            try modelContext.save()
        } catch {
            errorMessage = "Could not load plant profiles. Please retry."
        }
    }
}
