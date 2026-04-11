import ARKit
import RealityKit
import SwiftData
import SwiftUI
import UIKit

struct ARPlacementView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    let sensorService: SensorFusionService
    let recommendationEngine: RecommendationEngine

    @State private var context = SpotContext(
        roomType: .livingRoom,
        windowDistanceMeters: 1.5,
        windowDirection: .east,
        obstructionLevel: .light
    )
    @State private var latestARSummary: ARScanSummary?
    @State private var showRecommendations = false
    @State private var showContextSheet = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?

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

    var body: some View {
        ZStack {
            ARCameraView(target: placementTarget) { summary in
                latestARSummary = summary
            }
            .ignoresSafeArea()

            VStack(spacing: 12) {
                PlantCircleHeroCard(
                    title: "AR Indoor Plant Advisor",
                    subtitle: "Point at a location, scan mesh and depth, then get Plant Circle suggestions.",
                    symbol: "camera.viewfinder"
                )
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Spacer()

                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Point your camera at the plant spot")
                                .font(.headline)
                                .foregroundStyle(PlantCircleTheme.title)
                            Spacer()
                            Button("Setup") {
                                showContextSheet = true
                            }
                            .buttonStyle(PlantCircleSecondaryButtonStyle())
                            .frame(maxWidth: 116)
                        }

                        Text("Scan depth and light for a few seconds, then submit to get your suggested plants.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if let summary = latestARSummary {
                            scanStats(summary: summary)
                        } else {
                            Text("Scanning scene mesh and depth…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    .plantCircleCard()

                    Button {
                        Task {
                            await submitScan()
                        }
                    } label: {
                        if isSubmitting {
                            ProgressView("Analyzing Spot...")
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Submit Scan Results")
                        }
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                    .disabled(isSubmitting || sampleCount < 20)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
            }
        }
        .background(PlantCircleTheme.canvas.ignoresSafeArea())
        .navigationTitle("AR Advisor")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showContextSheet) {
            ARScanContextSheet(context: $context)
        }
        .navigationDestination(isPresented: $showRecommendations) {
            RecommendationsView(
                recommendations: appState.latestRecommendations,
                source: .arScan,
                scanSummary: appState.latestARScanSummary,
                spotProfile: appState.latestSpotProfile
            )
        }
        .task {
            sensorService.requestPermissions()
            sensorService.startMonitoring()
            try? CatalogCacheService.ensureSeedData(context: modelContext)
        }
        .onDisappear {
            sensorService.stopMonitoring()
        }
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
            .foregroundStyle(.secondary)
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

    @MainActor
    private func submitScan() async {
        guard sampleCount >= 20 else {
            errorMessage = "Scan a little longer so we can collect enough AR depth samples."
            return
        }

        isSubmitting = true
        defer { isSubmitting = false }

        var snapshot = await sensorService.captureSnapshot(context: context)
        if let latestARSummary {
            // Blend sensor confidence with AR sample confidence for more stable scoring.
            snapshot.lightConfidence = min(0.99, (snapshot.lightConfidence * 0.7) + (latestARSummary.confidence * 0.3))
        }

        let profile = recommendationEngine.classifySpot(snapshot: snapshot, context: context)

        do {
            let plants = try CatalogCacheService.loadPlantProfiles(context: modelContext)
            let recommendations = recommendationEngine.recommend(for: profile, plants: plants)

            appState.latestSnapshot = snapshot
            appState.latestSpotProfile = profile
            appState.latestARScanSummary = latestARSummary
            appState.latestRecommendations = Array(recommendations.prefix(10))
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

    func makeCoordinator() -> Coordinator {
        Coordinator(target: target, onSummaryUpdate: onSummaryUpdate)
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
    private var lastDepthUpdate = Date.distantPast
    private var pointEntities: [ModelEntity] = []
    private var meshEntities: [UUID: ModelEntity] = [:]

    private var pointAnchor = AnchorEntity(world: .zero)
    private var meshAnchor = AnchorEntity(world: .zero)

    private let pointSampleX = 12
    private let pointSampleY = 8
    private let maxPointCount = 96

    init(target: ARPlacementTarget, onSummaryUpdate: @escaping (ARScanSummary) -> Void) {
        self.target = target
        self.onSummaryUpdate = onSummaryUpdate
        super.init()
    }

    func attach(to arView: ARView) {
        self.arView = arView
        arView.session.delegate = self
        arView.renderOptions.insert(.disableMotionBlur)
        arView.debugOptions.insert(.showSceneUnderstanding)

        arView.scene.addAnchor(pointAnchor)
        arView.scene.addAnchor(meshAnchor)

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic

        if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
            configuration.frameSemantics.insert(.sceneDepth)
        }

        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
        }

        arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func updateTarget(_ target: ARPlacementTarget) {
        self.target = target
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let now = Date()
        guard now.timeIntervalSince(lastDepthUpdate) > 0.22 else { return }
        lastDepthUpdate = now

        let depthTally = updateDepthZones(frame: frame)
        let meshTally = updateMeshZones(frame: frame)

        var combined = depthTally
        combined.merge(meshTally)

        let summary = ARScanSummary(
            timestamp: .now,
            bestSamples: combined.best,
            acceptableSamples: combined.acceptable,
            avoidSamples: combined.avoid,
            averageDepthMeters: combined.averageDepthMeters
        )

        DispatchQueue.main.async {
            self.onSummaryUpdate(summary)
        }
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

    private func updateMeshZones(frame: ARFrame) -> ZoneTally {
        let meshAnchors = frame.anchors.compactMap { $0 as? ARMeshAnchor }

        guard !meshAnchors.isEmpty else {
            meshEntities.values.forEach { $0.isEnabled = false }
            return ZoneTally()
        }

        let cameraPosition = frame.camera.transform.translation
        let activeIDs = Set(meshAnchors.prefix(20).map { $0.identifier })

        var tally = ZoneTally()

        for anchor in meshAnchors.prefix(20) {
            let entity = meshEntities[anchor.identifier] ?? makeMeshZoneEntity(for: anchor.identifier)
            let meshPosition = anchor.transform.translation
            let depthEstimate = simd_distance(meshPosition, cameraPosition)
            let zoneEstimate = scorer.estimateZone(depthMeters: depthEstimate, target: target)
            tally.record(zone: zoneEstimate.zone, depthMeters: depthEstimate)

            entity.position = SIMD3<Float>(meshPosition.x, meshPosition.y + 0.03, meshPosition.z)
            entity.model?.materials = [SimpleMaterial(color: color(for: zoneEstimate.zone, alpha: 0.34), isMetallic: false)]
            entity.isEnabled = true
        }

        for (id, entity) in meshEntities where !activeIDs.contains(id) {
            entity.isEnabled = false
        }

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

    private func makeMeshZoneEntity(for id: UUID) -> ModelEntity {
        let mesh = MeshResource.generatePlane(width: 0.22, depth: 0.22)
        let entity = ModelEntity(mesh: mesh, materials: [SimpleMaterial(color: .yellow, isMetallic: false)])
        entity.orientation = simd_quatf(angle: -.pi / 2, axis: SIMD3<Float>(1, 0, 0))
        entity.isEnabled = false
        meshAnchor.addChild(entity)
        meshEntities[id] = entity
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
            UIColor.systemYellow.withAlphaComponent(alpha)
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
