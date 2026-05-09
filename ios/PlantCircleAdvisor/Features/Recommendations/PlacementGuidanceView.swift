import ARKit
import AVFoundation
import RealityKit
import SwiftUI

struct PlacementGuidanceView: View {
    @Environment(AppState.self) private var appState
    @State private var selectedLiveRecommendation: RecommendationScore?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PlantCircleHeroCard(
                    title: "Ideal Places",
                    subtitle: "Choose a plant, then use the camera guide to find a spot that matches its light needs.",
                    symbol: "camera.viewfinder"
                )

                if appState.latestRecommendations.isEmpty {
                    emptyState
                } else {
                    placementIntro
                    plantPlacementList
                }
            }
            .padding(16)
        }
        .plantCircleScreen()
        .navigationTitle("Ideal Places")
        .fullScreenCover(item: $selectedLiveRecommendation) { recommendation in
            LivePlacementGuideView(target: livePlacementTarget(for: recommendation))
        }
    }

    private var placementIntro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Live placement uses the selected plant", systemImage: "leaf.circle")
                .font(.headline)
                .foregroundStyle(PlantCircleTheme.title)

            Text("Each plant can prefer different light. Pick the plant first, then move the camera reticle across shelves, tables, floors, or window areas until the guide shows a good location.")
                .font(.subheadline)
                .foregroundStyle(PlantCircleTheme.secondaryText)
        }
        .plantCircleCard()
    }

    private var plantPlacementList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Choose a Plant")
                .font(.headline)
                .foregroundStyle(PlantCircleTheme.title)

            ForEach(appState.latestRecommendations.prefix(8)) { recommendation in
                plantPlacementRow(recommendation)
            }
        }
        .plantCircleCard()
    }

    @ViewBuilder
    private func plantPlacementRow(_ recommendation: RecommendationScore) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(PlantCircleTheme.brand)
                    .frame(width: 42, height: 42)
                    .background(PlantCircleTheme.brand.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(recommendation.plant.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.title)
                    Text(recommendation.plant.scientificName)
                        .font(.caption)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                    Text(lightSummary(for: recommendation.plant))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.body)
                }

                Spacer(minLength: 0)
            }

            Button {
                selectedLiveRecommendation = recommendation
            } label: {
                Label("Place This Plant", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PlantCirclePrimaryButtonStyle())
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            Divider()
                .opacity(recommendation.id == appState.latestRecommendations.prefix(8).last?.id ? 0 : 1)
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Run an AR scan to get plant recommendations.")
                .font(.headline)
                .foregroundStyle(PlantCircleTheme.title)
            Text("After the scan, this tab will let you pick a recommended plant and open the live camera placement guide for that plant's light range.")
                .font(.subheadline)
                .foregroundStyle(PlantCircleTheme.secondaryText)
        }
        .plantCircleCard()
    }

    private func livePlacementTarget(for recommendation: RecommendationScore) -> ARPlacementTarget {
        ARPlacementTarget(
            plantName: recommendation.plant.name,
            minLux: recommendation.plant.lightEnvelope.minLux,
            maxLux: recommendation.plant.lightEnvelope.maxLux,
            tolerancePercent: recommendation.plant.lightEnvelope.tolerancePercent,
            baselineLux: appState.latestSpotProfile?.normalizedLux ?? appState.latestSnapshot?.estimatedLux ?? 1400
        )
    }

    private func lightSummary(for plant: PlantProfile) -> String {
        "Light: \(plant.preferredLightCategories.map(\.title).joined(separator: ", "))"
    }
}

private struct LivePlacementGuideView: View {
    @Environment(\.dismiss) private var dismiss

    let target: ARPlacementTarget
    @State private var reading = LivePlacementReading.waiting
    @State private var arStateMessage: String?

    var body: some View {
        ZStack {
            LivePlacementCameraView(
                target: target,
                onReadingUpdate: { reading = $0 },
                onStateUpdate: { arStateMessage = $0 }
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                Spacer()

                reticle

                Spacer()

                bottomReadout
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
            }
        }
        .background(Color.black)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Live Placement")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("Point the circle at a shelf, table, or floor spot.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.78))
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(.black.opacity(0.42), in: Circle())
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var reticle: some View {
        ZStack {
            Circle()
                .stroke(reading.color, lineWidth: 4)
                .frame(width: 158, height: 158)
                .shadow(color: .black.opacity(0.35), radius: 8, x: 0, y: 4)
            Circle()
                .fill(.black.opacity(0.34))
                .frame(width: 138, height: 138)
            VStack(spacing: 5) {
                Text(reading.footCandleText)
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text(reading.lightTypeText)
                    .font(.caption.weight(.heavy))
                    .textCase(.uppercase)
                    .tracking(0.6)
                    .foregroundStyle(reading.color)
                Text(reading.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.78))
            }
            .shadow(color: .black.opacity(0.55), radius: 5, x: 0, y: 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(reading.footCandleText), \(reading.lightTypeText), \(reading.title)")
    }

    private var bottomReadout: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(reading.lightTypeText)
                        .font(.title3.weight(.heavy))
                        .textCase(.uppercase)
                        .foregroundStyle(.white)
                    Text(target.plantName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.76))
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(reading.footCandleText)
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(.white)
                    Text(reading.luxText)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.72))
                }
            }

            HStack(spacing: 8) {
                lightMetric(label: "Target", value: targetRangeText)
                lightMetric(label: "Status", value: reading.shortStatus)
            }

            Text(arStateMessage ?? reading.guidance)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(reading.color.opacity(0.62), lineWidth: 1)
        )
    }

    private func lightMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.62))
            Text(value)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var targetRangeText: String {
        let minFootCandles = Int((target.minLux / 10.764).rounded())
        let maxFootCandles = Int((target.maxLux / 10.764).rounded())
        return "\(minFootCandles)-\(maxFootCandles) FC"
    }
}

private struct LivePlacementReading: Equatable {
    var zone: PlacementZone?
    var estimatedLux: Double?
    var depthMeters: Double?

    static let waiting = LivePlacementReading(zone: nil, estimatedLux: nil, depthMeters: nil)

    var title: String {
        guard let zone else { return "Finding Surface" }
        switch zone {
        case .best: return "Good Location"
        case .acceptable: return "Workable Spot"
        case .avoid: return "Keep Looking"
        }
    }

    var shortStatus: String {
        guard let zone else { return "Scanning" }
        switch zone {
        case .best: return "Good"
        case .acceptable: return "Okay"
        case .avoid: return "Not good"
        }
    }

    var guidance: String {
        guard let zone else { return "Aim at the spot where you might place the plant." }
        switch zone {
        case .best: return "This spot matches the plant's light range."
        case .acceptable: return "This can work, but scan nearby for a better option."
        case .avoid: return "Move the phone to another surface or distance."
        }
    }

    var lightCategory: LightCategory? {
        guard let estimatedLux else { return nil }
        switch estimatedLux {
        case ..<700:
            return .low
        case 700..<1800:
            return .medium
        default:
            return .directLight
        }
    }

    var lightTypeText: String {
        lightCategory?.title ?? "Measuring Light"
    }

    var footCandleText: String {
        guard let estimatedLux else { return "-- FC" }
        return "\(Int((estimatedLux / 10.764).rounded())) FC"
    }

    var luxText: String {
        guard let estimatedLux else { return "-- lx" }
        return "\(Int(estimatedLux.rounded())) lx"
    }

    var color: Color {
        guard let zone else { return .white }
        switch zone {
        case .best: return .green
        case .acceptable: return .orange
        case .avoid: return .red
        }
    }

}

private struct LivePlacementCameraView: UIViewRepresentable {
    let target: ARPlacementTarget
    var onReadingUpdate: (LivePlacementReading) -> Void
    var onStateUpdate: (String?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(target: target, onReadingUpdate: onReadingUpdate, onStateUpdate: onStateUpdate)
    }

    func makeUIView(context: Context) -> ARView {
        let arView = ARView(frame: .zero)
        context.coordinator.attach(to: arView)
        return arView
    }

    func updateUIView(_ uiView: ARView, context: Context) {
        context.coordinator.target = target
    }

    final class Coordinator: NSObject, ARSessionDelegate {
        var target: ARPlacementTarget
        private let scorer = ARPlacementZoneScorer()
        private var lastUpdate = Date.distantPast
        private var onReadingUpdate: (LivePlacementReading) -> Void
        private var onStateUpdate: (String?) -> Void

        init(
            target: ARPlacementTarget,
            onReadingUpdate: @escaping (LivePlacementReading) -> Void,
            onStateUpdate: @escaping (String?) -> Void
        ) {
            self.target = target
            self.onReadingUpdate = onReadingUpdate
            self.onStateUpdate = onStateUpdate
            super.init()
        }

        func attach(to arView: ARView) {
            arView.session.delegate = self
            arView.automaticallyConfigureSession = false

            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
                onStateUpdate("Camera access is needed for live placement.")
                return
            }

            guard ARWorldTrackingConfiguration.isSupported else {
                onStateUpdate("Live placement needs an AR-capable iPhone or iPad.")
                return
            }

            let configuration = ARWorldTrackingConfiguration()
            configuration.environmentTexturing = .automatic
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth) {
                configuration.frameSemantics.insert(.sceneDepth)
            }
            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.meshWithClassification) {
                configuration.sceneReconstruction = .meshWithClassification
            } else if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
                configuration.sceneReconstruction = .mesh
            }

            onStateUpdate(nil)
            arView.session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        }

        func session(_ session: ARSession, didUpdate frame: ARFrame) {
            let now = Date()
            guard now.timeIntervalSince(lastUpdate) > 0.18 else { return }
            lastUpdate = now

            guard let depth = centerDepth(from: frame) else {
                DispatchQueue.main.async {
                    self.onReadingUpdate(.waiting)
                    self.onStateUpdate("Aim at a surface until depth is available.")
                }
                return
            }

            let estimate = scorer.estimateZone(depthMeters: depth, target: target)
            DispatchQueue.main.async {
                self.onStateUpdate(nil)
                self.onReadingUpdate(
                    LivePlacementReading(
                        zone: estimate.zone,
                        estimatedLux: estimate.estimatedLux,
                        depthMeters: Double(depth)
                    )
                )
            }
        }

        func session(_ session: ARSession, didFailWithError error: Error) {
            DispatchQueue.main.async {
                self.onStateUpdate("AR tracking failed. Restart live placement and try a brighter area.")
            }
        }

        private func centerDepth(from frame: ARFrame) -> Float? {
            guard let depthMap = frame.sceneDepth?.depthMap else { return nil }
            CVPixelBufferLockBaseAddress(depthMap, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(depthMap, .readOnly) }

            guard let baseAddress = CVPixelBufferGetBaseAddress(depthMap) else { return nil }
            let width = CVPixelBufferGetWidth(depthMap)
            let height = CVPixelBufferGetHeight(depthMap)
            let pointer = baseAddress.assumingMemoryBound(to: Float32.self)
            let centerX = width / 2
            let centerY = height / 2
            let depth = pointer[(centerY * width) + centerX]
            guard depth.isFinite, depth > 0.2, depth < 5 else { return nil }
            return depth
        }
    }
}
