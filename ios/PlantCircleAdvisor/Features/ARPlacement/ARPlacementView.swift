import ARKit
import AVFoundation
import RealityKit
import SwiftData
import SwiftUI
import UIKit

fileprivate enum ARViewState: Equatable {
    case idle
    case preparing
    case ready
    case interrupted(String)
    case blocked(String)
    case failed(String)
}

fileprivate enum ARAnalysisStage: Equatable {
    case preparing
    case collectingSignals
    case scoringCatalog
    case aiEnhancement
    case finalizing
}

struct ARPlacementView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    let sensorService: SensorFusionService
    let recommendationEngine: RecommendationEngine
    private let llmRecommendationService = LLMRecommendationService()

    @State private var latestARSummary: ARScanSummary?
    @State private var showRecommendations = false
    @State private var showContextSheet = false
    @State private var isSubmitting = false
    @State private var analysisStage: ARAnalysisStage = .preparing
    @State private var analysisProgress: Double = 0
    @State private var analysisMessage = ""
    @State private var errorMessage: String?
    @State private var arViewState: ARViewState = .idle
    @State private var scanStartedAt: Date?

    private let requiredSampleCount = 90
    private let minimumReadyScanDuration: TimeInterval = 8.0
    private let requiredCameraTravelMeters: Double = 1.2

    private var placementTarget: ARPlacementTarget {
        guard let recommendation = appState.latestRecommendations.first else {
            return .default
        }

        let baselineLux = appState.latestSpotProfile?.normalizedLux ?? appState.latestSnapshot?.estimatedLux ?? 1400
        return ARPlacementTarget(
            plantName: recommendation.plant.name,
            minLux: recommendation.plant.lightEnvelope.minLux,
            maxLux: recommendation.plant.lightEnvelope.maxLux,
            tolerancePercent: recommendation.plant.lightEnvelope.tolerancePercent,
            baselineLux: baselineLux
        )
    }

    private var sampleCount: Int {
        latestARSummary?.totalSamples ?? 0
    }

    private var cameraTravelMeters: Double {
        latestARSummary?.cameraTravelMeters ?? 0
    }

    private var sampleRequirementProgress: Double {
        min(Double(sampleCount) / Double(requiredSampleCount), 1)
    }

    private var durationRequirementProgress: Double {
        min(scanDuration / minimumReadyScanDuration, 1)
    }

    private var movementRequirementProgress: Double {
        min(cameraTravelMeters / requiredCameraTravelMeters, 1)
    }

    private var scanProgress: Double {
        if readyToSubmit {
            return 1
        }

        return (sampleRequirementProgress * 0.5) + (durationRequirementProgress * 0.25) + (movementRequirementProgress * 0.25)
    }

    private var formattedWindowDistance: String {
        appState.advisorContext.windowDistanceMeters.formatted(.number.precision(.fractionLength(1)))
    }

    private var scanDuration: TimeInterval {
        guard let scanStartedAt else { return 0 }
        return Date().timeIntervalSince(scanStartedAt)
    }

    var body: some View {
        @Bindable var bindableAppState = appState

        ZStack {
            if shouldShowLiveAR {
                ARCameraView(
                    target: placementTarget,
                    onSummaryUpdate: { summary in
                        latestARSummary = summary
                    },
                    onStateChange: { state in
                        arViewState = state
                    }
                )
                .id(shouldShowLiveAR)
                .ignoresSafeArea()

                if arViewState != .ready {
                    arLoadingOverlay
                        .padding(.horizontal, 20)
                }
            } else {
                PlantCircleTheme.backgroundGradient
                    .ignoresSafeArea()
            }
        }
        .background(PlantCircleTheme.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) {
            if shouldShowLiveAR && !showRecommendations {
                topOverlay
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !showRecommendations {
                bottomOverlay
                    .padding(.horizontal, shouldShowLiveAR ? 16 : 20)
                    .padding(.bottom, shouldShowLiveAR ? 12 : 18)
            }
        }
        .toolbar(shouldShowLiveAR ? .hidden : .visible, for: .navigationBar)
        .toolbar(shouldShowLiveAR ? .hidden : .visible, for: .tabBar)
        .sheet(isPresented: $showContextSheet) {
            ARScanContextSheet(context: $bindableAppState.advisorContext)
        }
        .navigationDestination(isPresented: $showRecommendations) {
            RecommendationsView(
                recommendations: appState.latestRecommendations,
                recommendationEngine: recommendationEngine,
                source: .arScan,
                scanSummary: appState.latestARScanSummary,
                spotProfile: appState.latestSpotProfile,
                onStartOver: {
                    resetToScanSetup()
                }
            )
        }
        .task {
            try? CatalogCacheService.ensureSeedData(context: modelContext)
        }
        .onAppear {
            if shouldShowLiveAR {
                arViewState = .preparing
                scanStartedAt = Date()
                sensorService.startHeadingMonitoring()
            }
        }
        .onChange(of: appState.isARSessionActive) { _, isActive in
            if isActive {
                arViewState = .preparing
                scanStartedAt = Date()
                analysisStage = .preparing
                analysisProgress = 0
                analysisMessage = ""
                sensorService.startHeadingMonitoring()
            } else {
                sensorService.stopHeadingMonitoring()
                if !isSubmitting {
                    latestARSummary = nil
                    errorMessage = nil
                }
                arViewState = .idle
                if !isSubmitting {
                    scanStartedAt = nil
                }
            }
        }
        .onDisappear {
            sensorService.stopHeadingMonitoring()
        }
    }

    private var shouldShowLiveAR: Bool {
        appState.hasCompletedAdvisorOnboarding && appState.isARSessionActive
    }

    private func resetToScanSetup() {
        appState.deactivateARSession()
        latestARSummary = nil
        showRecommendations = false
        errorMessage = nil
        arViewState = .idle
        scanStartedAt = nil
    }

    private var readyToSubmit: Bool {
        guard arViewState == .ready else { return false }
        return sampleRequirementProgress >= 1
            && durationRequirementProgress >= 1
            && movementRequirementProgress >= 1
    }

    @ViewBuilder
    private var topOverlay: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Label("AR Advisor", systemImage: "camera.viewfinder")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PlantCircleTheme.title)

                Spacer()

                Button {
                    showContextSheet = true
                } label: {
                    Label("Setup", systemImage: "slider.horizontal.3")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.body)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    scanSetupSummary
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .arOverlayPanel()
    }

    @ViewBuilder
    private var bottomOverlay: some View {
        if isSubmitting {
            VStack(alignment: .leading, spacing: 14) {
                Text("Analyzing results")
                    .font(.headline)
                    .foregroundStyle(PlantCircleTheme.title)

                Text(analysisMessage)
                    .font(.subheadline)
                    .foregroundStyle(PlantCircleTheme.secondaryText)

                ProgressView(value: analysisProgress)
                    .tint(PlantCircleTheme.brand)

                if analysisStage == .aiEnhancement {
                    Text("AI recommendation pass is enabled for this scan.")
                        .font(.caption)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
            }
            .plantCircleCard()
        } else if shouldShowLiveAR {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(readyToSubmit ? "Ready to submit" : "Frame the plant spot")
                        .font(.headline)
                        .foregroundStyle(PlantCircleTheme.title)
                    Spacer()
                    Text("\(sampleCount)/\(requiredSampleCount)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }

                Text(scanGuidanceText)
                    .font(.subheadline)
                    .foregroundStyle(PlantCircleTheme.secondaryText)

                ProgressView(value: scanProgress)
                    .tint(readyToSubmit ? PlantCircleTheme.brand : PlantCircleTheme.accent)

                scanRequirementChecklist

                if let summary = latestARSummary {
                    compactStats(summary: summary)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                Button {
                    Task {
                        await submitScan()
                    }
                } label: {
                    if readyToSubmit {
                        Text("See Plant Recommendations")
                    } else {
                        Text("Keep Scanning")
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(!readyToSubmit)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .arOverlayPanel()
        } else if appState.hasCompletedAdvisorOnboarding {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your setup is saved. Start the live scan when you are ready to frame the exact plant location.")
                    .font(.subheadline)
                    .foregroundStyle(PlantCircleTheme.secondaryText)

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        scanSetupSummary
                    }
                }

                HStack(spacing: 10) {
                    Button("Adjust Setup") {
                        showContextSheet = true
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())

                    Button("Start AR Scan") {
                        appState.activateARSession()
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                }
            }
            .plantCircleCard()
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Start with the quick setup so we know which window, distance, and room context to use before opening AR.")
                    .foregroundStyle(PlantCircleTheme.secondaryText)

                Button("Start Guided Setup") {
                    appState.reopenAdvisorOnboarding()
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
            }
            .plantCircleCard()
        }
    }

    private var scanGuidanceText: String {
        switch arViewState {
        case .preparing:
            return "Starting the camera and depth scan. Keep the phone pointed at the target area for a moment."
        case .interrupted(let message), .blocked(let message), .failed(let message):
            return message
        case .idle, .ready:
            break
        }

        if readyToSubmit {
            return "Great. We have enough scan coverage for this location. Submit whenever you are ready."
        }

        if movementRequirementProgress < 1 {
            return "Move around the full target area slowly so we can capture better spatial coverage."
        }
        if sampleRequirementProgress < 1 {
            return "Keep scanning the exact shelf, table, or floor zone to gather more depth samples."
        }
        return "Hold steady for a few more seconds so the scan can stabilize."
    }

    @ViewBuilder
    private var arLoadingOverlay: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ProgressView()
                Text(arOverlayTitle)
                    .font(.headline)
                    .foregroundStyle(PlantCircleTheme.title)
            }

            Text(arOverlayMessage)
                .font(.subheadline)
                .foregroundStyle(PlantCircleTheme.secondaryText)

            HStack(spacing: 10) {
                Button("Adjust Setup") {
                    showContextSheet = true
                }
                .buttonStyle(PlantCircleSecondaryButtonStyle())

                if case .blocked = arViewState {
                    Button("Open Settings") {
                        sensorService.openSystemSettings()
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                } else {
                    Button("Restart Scan") {
                        latestARSummary = nil
                        errorMessage = nil
                        arViewState = .preparing
                        appState.deactivateARSession()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                            appState.activateARSession()
                        }
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                }
            }
        }
        .padding(16)
        .arOverlayPanel()
    }

    private var arOverlayTitle: String {
        switch arViewState {
        case .idle:
            return "AR Scan Idle"
        case .preparing:
            return "Preparing AR Scan"
        case .ready:
            return "AR Ready"
        case .interrupted:
            return "Scan Interrupted"
        case .blocked:
            return "Camera Access Needed"
        case .failed:
            return "AR Needs Attention"
        }
    }

    private var arOverlayMessage: String {
        switch arViewState {
        case .idle:
            return "Start the AR scan to frame the plant location."
        case .preparing:
            return "We are warming up the camera, establishing tracking, and waiting for the first live frame."
        case .ready:
            return "AR is ready."
        case .interrupted(let message), .blocked(let message), .failed(let message):
            return message
        }
    }

    @ViewBuilder
    private var scanSetupSummary: some View {
        HStack(spacing: 10) {
            summaryChip(appState.advisorContext.roomType.title)
            summaryChip(appState.advisorContext.windowDirection.title)
            summaryChip("\(formattedWindowDistance)m")
            summaryChip(appState.advisorContext.obstructionLevel.rawValue.capitalized)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func summaryChip(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(PlantCircleTheme.body)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(PlantCircleTheme.surface.opacity(0.92), in: Capsule())
            .overlay(
                Capsule()
                    .stroke(PlantCircleTheme.border, lineWidth: 1)
            )
    }

    @ViewBuilder
    private func scanStats(summary: ARScanSummary) -> some View {
        VStack(spacing: 8) {
            HStack {
                statsChip(label: "Best", value: "\(summary.bestSamples)", color: .green)
                statsChip(label: "Okay", value: "\(summary.acceptableSamples)", color: .yellow)
                statsChip(label: "Avoid", value: "\(summary.avoidSamples)", color: .red)
            }

            HStack {
                Text("Samples: \(summary.totalSamples)")
                Spacer()
                Text("Avg depth: \(summary.averageDepthMeters, format: .number.precision(.fractionLength(2)))m")
            }
            .font(.caption)
            .foregroundStyle(PlantCircleTheme.secondaryText)
        }
    }

    @ViewBuilder
    private func statsChip(label: String, value: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
            Text(value)
                .fontWeight(.semibold)
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(color.opacity(0.14), in: Capsule())
    }

    @ViewBuilder
    private func compactStats(summary: ARScanSummary) -> some View {
        HStack(spacing: 8) {
            statPill("Scan \(summary.totalSamples)", color: PlantCircleTheme.brand)
            statPill("\(Int(scanDuration))s", color: PlantCircleTheme.accent)
            statPill("\(summary.cameraTravelMeters.formatted(.number.precision(.fractionLength(1))))m move", color: .teal)
            Spacer()
            Text("\(summary.averageDepthMeters, format: .number.precision(.fractionLength(2)))m avg")
                .font(.caption)
                .foregroundStyle(PlantCircleTheme.secondaryText)
        }
    }

    @ViewBuilder
    private func statPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(PlantCircleTheme.body)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color.opacity(0.18), in: Capsule())
    }

    @ViewBuilder
    private var scanRequirementChecklist: some View {
        VStack(alignment: .leading, spacing: 6) {
            requirementRow(
                label: "Depth samples",
                value: "\(sampleCount)/\(requiredSampleCount)",
                met: sampleRequirementProgress >= 1
            )
            requirementRow(
                label: "Scan time",
                value: "\(Int(scanDuration))/\(Int(minimumReadyScanDuration))s",
                met: durationRequirementProgress >= 1
            )
            requirementRow(
                label: "Area movement",
                value: "\(cameraTravelMeters.formatted(.number.precision(.fractionLength(1))))/\(requiredCameraTravelMeters.formatted(.number.precision(.fractionLength(1))))m",
                met: movementRequirementProgress >= 1
            )
        }
    }

    @ViewBuilder
    private func requirementRow(label: String, value: String, met: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: met ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(met ? .green : PlantCircleTheme.secondaryText)
                .font(.caption)
            Text("\(label): \(value)")
                .font(.caption)
                .foregroundStyle(PlantCircleTheme.secondaryText)
        }
    }

    @MainActor
    private func submitScan() async {
        guard readyToSubmit else {
            errorMessage = "Keep scanning until samples, scan time, and movement coverage are all complete."
            return
        }

        isSubmitting = true
        analysisStage = .preparing
        analysisProgress = 0.05
        analysisMessage = "Stopping camera stream and preparing your scan for analysis."
        appState.deactivateARSession()
        defer { isSubmitting = false }

        analysisStage = .collectingSignals
        analysisProgress = 0.22
        analysisMessage = "Collecting light, depth, and room context signals."
        var snapshot = await sensorService.captureSnapshot(context: appState.advisorContext)
        if let latestARSummary {
            // Blend sensor confidence with AR sample confidence for more stable scoring.
            snapshot.lightConfidence = min(0.99, (snapshot.lightConfidence * 0.7) + (latestARSummary.confidence * 0.3))
        }

        let profile = recommendationEngine.classifySpot(snapshot: snapshot, context: appState.advisorContext)

        do {
            analysisStage = .scoringCatalog
            analysisProgress = 0.48
            analysisMessage = "Scoring plants against your scan profile."
            let plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
            let recommendations = recommendationEngine.recommend(for: profile, plants: plants)
            let shouldUseAI = appState.aiRecommendationSettings.enabled && !appState.aiRecommendationSettings.apiKey.isEmpty
            if shouldUseAI {
                analysisStage = .aiEnhancement
                analysisProgress = 0.72
                analysisMessage = "Using AI to refine matches and explain fit for this spot."
            } else {
                analysisProgress = 0.78
                analysisMessage = "Finalizing recommendation ranking."
            }
            let enrichment = await llmRecommendationService.enrichRecommendations(
                Array(recommendations.prefix(6)),
                spot: profile,
                settings: appState.aiRecommendationSettings
            )

            analysisStage = .finalizing
            analysisProgress = 0.92
            analysisMessage = enrichment.usedAI ? "Applying AI-enhanced recommendations." : "Saving recommendation results."
            appState.latestSnapshot = snapshot
            appState.latestSpotProfile = profile
            appState.latestARScanSummary = latestARSummary
            appState.latestRecommendations = enrichment.recommendations
            appState.latestRecommendationsUsedAI = enrichment.usedAI
            appState.latestRecommendationsAIModel = enrichment.model
            analysisProgress = 1
            analysisMessage = "Done. Opening recommendations."
            showRecommendations = true
            errorMessage = nil

            let stored = StoredScan(
                estimatedLux: snapshot.estimatedLux,
                headingDegrees: snapshot.compassHeadingDegrees,
                windowDirectionRaw: appState.advisorContext.windowDirection.rawValue,
                roomTypeRaw: appState.advisorContext.roomType.rawValue
            )
            modelContext.insert(stored)
            try modelContext.save()
        } catch {
            appState.latestRecommendationsUsedAI = false
            appState.latestRecommendationsAIModel = nil
            errorMessage = "Could not load plant profiles. Please retry."
        }
    }
}

private extension View {
    func arOverlayPanel() -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 16, x: 0, y: 8)
    }
}

private struct ARScanContextSheet: View {
    @Binding var context: SpotContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Room") {
                    Picker("Type", selection: $context.roomType) {
                        ForEach(RoomType.allCases) { room in
                            Text(room.title).tag(room)
                        }
                    }
                }

                Section("Window") {
                    Picker("Direction", selection: $context.windowDirection) {
                        ForEach(WindowDirection.allCases) { direction in
                            Text(direction.title).tag(direction)
                        }
                    }

                    Stepper(value: $context.windowDistanceMeters, in: 0.2...8.0, step: 0.1) {
                        Text("Distance: \(context.windowDistanceMeters.formatted(.number.precision(.fractionLength(1))))m")
                    }

                    Picker("Obstructions", selection: $context.obstructionLevel) {
                        ForEach(ObstructionLevel.allCases) { level in
                            Text(level.rawValue.capitalized).tag(level)
                        }
                    }
                }
            }
            .plantCircleForm()
            .plantCircleScreen()
            .navigationTitle("Scan Setup")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct ARCameraView: UIViewRepresentable {
    var target: ARPlacementTarget
    var onSummaryUpdate: (ARScanSummary) -> Void
    var onStateChange: (ARViewState) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(target: target, onSummaryUpdate: onSummaryUpdate, onStateChange: onStateChange)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        context.coordinator.attach(to: arView)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.updateTarget(target)
    }
}

private final class Coordinator: NSObject, ARSessionDelegate {
    private struct ZoneTally {
        var best: Int = 0
        var acceptable: Int = 0
        var avoid: Int = 0
        var depthTotal: Double = 0
        var sampleCount: Int = 0

        mutating func record(zone: PlacementZone, depthMeters: Float) {
            switch zone {
            case .best:
                best += 1
            case .acceptable:
                acceptable += 1
            case .avoid:
                avoid += 1
            }
            depthTotal += Double(depthMeters)
            sampleCount += 1
        }

        mutating func merge(_ other: ZoneTally) {
            best += other.best
            acceptable += other.acceptable
            avoid += other.avoid
            depthTotal += other.depthTotal
            sampleCount += other.sampleCount
        }

        var averageDepthMeters: Double {
            guard sampleCount > 0 else { return 0 }
            return depthTotal / Double(sampleCount)
        }
    }

    private weak var arView: ARView?
    private let scorer = ARPlacementZoneScorer()

    private var target: ARPlacementTarget
    private var onSummaryUpdate: (ARScanSummary) -> Void
    private var onStateChange: (ARViewState) -> Void
    private var lastDepthUpdate = Date.distantPast
    private var pointEntities: [ModelEntity] = []
    private var accumulatedTally = ZoneTally()
    private var accumulatedCameraTravelMeters: Double = 0
    private var lastCameraPosition: SIMD3<Float>?
    private var hasDeliveredFirstFrame = false
    private var sessionStartDate = Date.distantPast

    private let maxPointCount = 120
    private let pointSampleX = 14
    private let pointSampleY = 10
    private var pointAnchor = AnchorEntity(world: .zero)
    private var startupTimeoutWorkItem: DispatchWorkItem?

    init(
        target: ARPlacementTarget,
        onSummaryUpdate: @escaping (ARScanSummary) -> Void,
        onStateChange: @escaping (ARViewState) -> Void
    ) {
        self.target = target
        self.onSummaryUpdate = onSummaryUpdate
        self.onStateChange = onStateChange
        super.init()
    }

    func attach(to arView: ARView) {
        self.arView = arView
        arView.session.delegate = self
        arView.renderOptions.insert(.disableMotionBlur)
        arView.automaticallyConfigureSession = false
        arView.debugOptions.insert(.showSceneUnderstanding)

        let permissionStatus = AVCaptureDevice.authorizationStatus(for: .video)
        guard permissionStatus == .authorized else {
            DispatchQueue.main.async {
                self.onStateChange(.blocked("Camera access is not enabled yet. Turn it on in Settings, then restart the scan."))
            }
            return
        }

        guard ARWorldTrackingConfiguration.isSupported else {
            DispatchQueue.main.async {
                self.onStateChange(.failed("This device does not support AR world tracking. Use a physical AR-capable iPhone/iPad to run the live scan."))
            }
            return
        }

        arView.scene.addAnchor(pointAnchor)
        configureCoachingOverlay(in: arView)

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic

        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics.insert(.sceneDepth)
        }

        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
        }

        hasDeliveredFirstFrame = false
        accumulatedTally = ZoneTally()
        accumulatedCameraTravelMeters = 0
        lastCameraPosition = nil
        sessionStartDate = Date()
        DispatchQueue.main.async {
            self.onStateChange(.preparing)
        }
        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        scheduleStartupTimeout()
    }

    func updateTarget(_ target: ARPlacementTarget) {
        self.target = target
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if !hasDeliveredFirstFrame {
            hasDeliveredFirstFrame = true
            startupTimeoutWorkItem?.cancel()
            startupTimeoutWorkItem = nil
            DispatchQueue.main.async {
                self.onStateChange(.ready)
            }
        }

        let now = Date()
        guard now.timeIntervalSince(lastDepthUpdate) > 0.22 else { return }
        lastDepthUpdate = now

        let cameraPosition = frame.camera.transform.translation
        if let lastCameraPosition {
            let delta = simd_distance(cameraPosition, lastCameraPosition)
            if delta.isFinite && delta > 0.004 && delta < 0.35 {
                accumulatedCameraTravelMeters += Double(delta)
            }
        }
        lastCameraPosition = cameraPosition

        let depthTally = updateDepthZones(frame: frame)
        let meshTally = updateMeshZones(frame: frame)
        var combined = depthTally
        combined.merge(meshTally)
        if combined.sampleCount > 0 {
            accumulatedTally.merge(combined)
        }

        let summary = ARScanSummary(
            timestamp: .now,
            bestSamples: accumulatedTally.best,
            acceptableSamples: accumulatedTally.acceptable,
            avoidSamples: accumulatedTally.avoid,
            averageDepthMeters: accumulatedTally.averageDepthMeters,
            cameraTravelMeters: accumulatedCameraTravelMeters
        )

        DispatchQueue.main.async {
            self.onSummaryUpdate(summary)
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        startupTimeoutWorkItem?.cancel()
        startupTimeoutWorkItem = nil
        DispatchQueue.main.async {
            self.onStateChange(.failed("AR could not start cleanly. Try restarting the scan or moving to a brighter area."))
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        let startupGraceWindow = Date().timeIntervalSince(sessionStartDate) < 2.5

        DispatchQueue.main.async {
            if self.hasDeliveredFirstFrame {
                self.onStateChange(.interrupted("The scan paused briefly. Hold still while we recover the camera and depth feed."))
            } else if startupGraceWindow {
                self.onStateChange(.preparing)
            } else {
                self.onStateChange(.preparing)
            }
        }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        guard let arView else { return }
        hasDeliveredFirstFrame = false
        accumulatedTally = ZoneTally()
        accumulatedCameraTravelMeters = 0
        lastCameraPosition = nil
        sessionStartDate = Date()
        DispatchQueue.main.async {
            self.onStateChange(.preparing)
        }

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic
        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics.insert(.sceneDepth)
        }
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
        }
        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        scheduleStartupTimeout()
    }

    private func scheduleStartupTimeout() {
        startupTimeoutWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.hasDeliveredFirstFrame else { return }
            self.onStateChange(.failed("We could not get a live AR camera frame. Make sure you are on a physical AR-capable device and that no other app is using the camera, then restart the scan."))
        }
        startupTimeoutWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: workItem)
    }

    private func updateMeshZones(frame: ARFrame) -> ZoneTally {
        let meshAnchors = frame.anchors.compactMap { $0 as? ARMeshAnchor }

        guard !meshAnchors.isEmpty else { return ZoneTally() }

        let cameraPosition = frame.camera.transform.translation
        var tally = ZoneTally()

        for anchor in meshAnchors.prefix(20) {
            let meshPosition = anchor.transform.translation
            let depthEstimate = simd_distance(meshPosition, cameraPosition)
            let zoneEstimate = scorer.estimateZone(depthMeters: depthEstimate, target: target)
            tally.record(zone: zoneEstimate.zone, depthMeters: depthEstimate)
        }

        return tally
    }

    private func configureCoachingOverlay(in arView: ARView) {
        let coachingOverlay = ARCoachingOverlayView()
        coachingOverlay.session = arView.session
        coachingOverlay.goal = .tracking
        coachingOverlay.activatesAutomatically = true
        coachingOverlay.translatesAutoresizingMaskIntoConstraints = false

        arView.addSubview(coachingOverlay)
        NSLayoutConstraint.activate([
            coachingOverlay.topAnchor.constraint(equalTo: arView.topAnchor),
            coachingOverlay.leadingAnchor.constraint(equalTo: arView.leadingAnchor),
            coachingOverlay.trailingAnchor.constraint(equalTo: arView.trailingAnchor),
            coachingOverlay.bottomAnchor.constraint(equalTo: arView.bottomAnchor),
        ])
    }

    private func updateDepthZones(frame: ARFrame) -> ZoneTally {
        guard let depthData = frame.sceneDepth else {
            hideAllPointEntities()
            return ZoneTally()
        }

        let depthMap = depthData.depthMap
        CVPixelBufferLockBaseAddress(depthMap, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else {
            hideAllPointEntities()
            return ZoneTally()
        }

        let depthWidth = CVPixelBufferGetWidth(depthMap)
        let depthHeight = CVPixelBufferGetHeight(depthMap)
        let bufferPointer = baseAddress.assumingMemoryBound(to: Float32.self)

        let imageResolution = frame.camera.imageResolution
        let scaleX = Float(imageResolution.width) / Float(depthWidth)
        let scaleY = Float(imageResolution.height) / Float(depthHeight)

        let intrinsics = frame.camera.intrinsics
        let fx = intrinsics.columns.0.x
        let fy = intrinsics.columns.1.y
        let cx = intrinsics.columns.2.x
        let cy = intrinsics.columns.2.y

        var pointIndex = 0
        var tally = ZoneTally()

        for yStep in 0..<pointSampleY {
            for xStep in 0..<pointSampleX {
                let x = min(depthWidth - 1, Int((Float(xStep) / Float(max(pointSampleX - 1, 1))) * Float(depthWidth - 1)))
                let y = min(depthHeight - 1, Int((Float(yStep) / Float(max(pointSampleY - 1, 1))) * Float(depthHeight - 1)))

                let depth = bufferPointer[(y * depthWidth) + x]
                guard depth.isFinite, depth > 0.25, depth < 4.2 else {
                    continue
                }

                let pixelX = Float(x) * scaleX
                let pixelY = Float(y) * scaleY

                let cameraX = (pixelX - cx) * depth / fx
                let cameraY = (pixelY - cy) * depth / fy

                let cameraPoint = SIMD4<Float>(cameraX, cameraY, -depth, 1)
                let worldPoint = frame.camera.transform * cameraPoint
                let worldPosition = SIMD3<Float>(worldPoint.x, worldPoint.y, worldPoint.z)

                let estimate = scorer.estimateZone(depthMeters: depth, target: target)
                tally.record(zone: estimate.zone, depthMeters: depth)

                let entity = pointEntity(at: pointIndex)
                entity.position = worldPosition
                entity.model?.materials = [SimpleMaterial(color: color(for: estimate.zone, alpha: 0.58), isMetallic: false)]
                entity.isEnabled = true

                pointIndex += 1
                if pointIndex >= maxPointCount {
                    break
                }
            }
            if pointIndex >= maxPointCount {
                break
            }
        }

        hideUnusedPointEntities(startingAt: pointIndex)
        return tally
    }

    private func pointEntity(at index: Int) -> ModelEntity {
        if index < pointEntities.count {
            return pointEntities[index]
        }

        let mesh = MeshResource.generateSphere(radius: 0.018)
        let entity = ModelEntity(mesh: mesh, materials: [SimpleMaterial(color: .green, isMetallic: false)])
        entity.isEnabled = false
        pointAnchor.addChild(entity)
        pointEntities.append(entity)
        return entity
    }

    private func hideUnusedPointEntities(startingAt index: Int) {
        guard index < pointEntities.count else { return }
        for pointer in index..<pointEntities.count {
            pointEntities[pointer].isEnabled = false
        }
    }

    private func hideAllPointEntities() {
        pointEntities.forEach { $0.isEnabled = false }
    }

    private func color(for zone: PlacementZone, alpha: CGFloat) -> UIColor {
        switch zone {
        case .best:
            UIColor.systemGreen.withAlphaComponent(alpha)
        case .acceptable:
            UIColor.systemOrange.withAlphaComponent(alpha)
        case .avoid:
            UIColor.systemRed.withAlphaComponent(alpha)
        }
    }
}

private extension simd_float4x4 {
    var translation: SIMD3<Float> {
        SIMD3<Float>(columns.3.x, columns.3.y, columns.3.z)
    }
}
