import ARKit
import CoreLocation
import Foundation

final class SensorFusionService: NSObject {
    private let locationManager = CLLocationManager()
    private let arSession = ARSession()

    private var latestHeading: CLLocationDirection?
    private var latestLuxEstimate: Double?

    override init() {
        super.init()
        locationManager.delegate = self
        arSession.delegate = self
    }

    func requestPermissions() {
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }

        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }

    func startMonitoring() {
        if CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic

        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
        }

        arSession.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func stopMonitoring() {
        locationManager.stopUpdatingHeading()
        arSession.pause()
    }

    func captureSnapshot(context: SpotContext) async -> SensorSnapshot {
        if latestLuxEstimate == nil {
            try? await Task.sleep(for: .milliseconds(300))
        }

        let heading = latestHeading ?? context.windowDirection.headingDegrees
        let lux = calibratedLuxEstimate(context: context)
        let confidence = confidenceScore(lux: lux)
        let hasDepthMesh = arSession.currentFrame?.sceneDepth != nil

        return SensorSnapshot(
            timestamp: .now,
            compassHeadingDegrees: heading,
            estimatedLux: lux,
            lightConfidence: confidence,
            isLiDARAvailable: ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh),
            hasDepthMesh: hasDepthMesh
        )
    }

    private func calibratedLuxEstimate(context: SpotContext) -> Double {
        let base = latestLuxEstimate ?? fallbackLuxEstimate(context: context)
        let distanceMultiplier = max(0.4, 1.0 - (context.windowDistanceMeters / 10.0))
        let obstructed = base * context.obstructionLevel.multiplier
        return max(50, obstructed * distanceMultiplier)
    }

    private func fallbackLuxEstimate(context: SpotContext) -> Double {
        let directionBase: Double
        switch context.windowDirection {
        case .south, .southeast, .southwest: directionBase = 2200
        case .east, .west, .northeast, .northwest: directionBase = 1400
        case .north: directionBase = 800
        }

        let roomFactor: Double
        switch context.roomType {
        case .livingRoom: roomFactor = 1.0
        case .office: roomFactor = 0.92
        case .kitchen: roomFactor = 1.05
        case .bedroom: roomFactor = 0.78
        case .bathroom: roomFactor = 0.85
        }

        return directionBase * roomFactor
    }

    private func confidenceScore(lux: Double) -> Double {
        let hasSensors = latestLuxEstimate != nil && latestHeading != nil
        let base = hasSensors ? 0.9 : 0.65
        let boundedLux = min(max(lux, 100), 5000)
        let luxFactor = boundedLux / 5000
        return min(0.99, base + (0.1 * luxFactor))
    }
}

extension SensorFusionService: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        latestHeading = newHeading.magneticHeading
    }
}

extension SensorFusionService: ARSessionDelegate {
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if let estimate = frame.lightEstimate {
            latestLuxEstimate = Double(estimate.ambientIntensity)
        }
    }
}
