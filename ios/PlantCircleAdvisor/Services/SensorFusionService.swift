import ARKit
import AVFoundation
import CoreLocation
import Foundation
import UIKit

final class SensorFusionService: NSObject {
    struct PermissionStatus: Equatable {
        let camera: AVAuthorizationStatus
        let location: CLAuthorizationStatus

        var isCameraAuthorized: Bool {
            camera == .authorized
        }

        var isLocationAuthorized: Bool {
            location == .authorizedAlways || location == .authorizedWhenInUse
        }

        var canStartAR: Bool {
            isCameraAuthorized
        }

        var isCameraDenied: Bool {
            camera == .denied || camera == .restricted
        }

        var isLocationDenied: Bool {
            location == .denied || location == .restricted
        }
    }

    private let locationManager = CLLocationManager()
    private let arSession = ARSession()

    private var latestHeading: CLLocationDirection?
    private var latestLuxEstimate: Double?
    private var locationAuthorizationContinuation: CheckedContinuation<CLAuthorizationStatus, Never>?

    override init() {
        super.init()
        locationManager.delegate = self
        arSession.delegate = self
    }

    func currentPermissionStatus() -> PermissionStatus {
        PermissionStatus(
            camera: AVCaptureDevice.authorizationStatus(for: .video),
            location: locationManager.authorizationStatus
        )
    }

    func requestPermissions() async -> PermissionStatus {
        async let cameraStatus = requestCameraAccessIfNeeded()
        async let locationStatus = requestLocationAccessIfNeeded()

        let resolvedStatus = PermissionStatus(
            camera: await cameraStatus,
            location: await locationStatus
        )

        if resolvedStatus.isLocationAuthorized, CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }

        return resolvedStatus
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func startMonitoring() {
        startHeadingMonitoring()

        let configuration = ARWorldTrackingConfiguration()
        configuration.environmentTexturing = .automatic

        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            configuration.sceneReconstruction = .mesh
        }

        arSession.run(configuration, options: [.resetTracking, .removeExistingAnchors])
    }

    func stopMonitoring() {
        stopHeadingMonitoring()
        arSession.pause()
    }

    func startHeadingMonitoring() {
        let permissions = currentPermissionStatus()
        if permissions.isLocationAuthorized, CLLocationManager.headingAvailable() {
            locationManager.startUpdatingHeading()
        }
    }

    func stopHeadingMonitoring() {
        locationManager.stopUpdatingHeading()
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

    private func requestCameraAccessIfNeeded() async -> AVAuthorizationStatus {
        let status = AVCaptureDevice.authorizationStatus(for: .video)

        switch status {
        case .authorized, .denied, .restricted:
            return status
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            return granted ? .authorized : .denied
        @unknown default:
            return status
        }
    }

    private func requestLocationAccessIfNeeded() async -> CLAuthorizationStatus {
        let status = locationManager.authorizationStatus

        switch status {
        case .authorizedAlways, .authorizedWhenInUse, .denied, .restricted:
            return status
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                locationAuthorizationContinuation = continuation
                locationManager.requestWhenInUseAuthorization()
            }
        @unknown default:
            return status
        }
    }
}

extension SensorFusionService: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        latestHeading = newHeading.magneticHeading
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard let continuation = locationAuthorizationContinuation else { return }
        continuation.resume(returning: manager.authorizationStatus)
        locationAuthorizationContinuation = nil
    }
}

extension SensorFusionService: ARSessionDelegate {
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if let estimate = frame.lightEstimate {
            latestLuxEstimate = Double(estimate.ambientIntensity)
        }
    }
}
