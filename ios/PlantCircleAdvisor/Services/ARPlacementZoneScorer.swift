import Foundation

struct ARPlacementTarget {
    var plantName: String
    var minLux: Double
    var maxLux: Double
    var tolerancePercent: Double
    var baselineLux: Double

    static let `default` = ARPlacementTarget(
        plantName: "Indoor Plant",
        minLux: 700,
        maxLux: 2600,
        tolerancePercent: 0.25,
        baselineLux: 1400
    )
}

struct ARPlacementZoneEstimate {
    var zone: PlacementZone
    var estimatedLux: Double
}

struct ARPlacementZoneScorer {
    private let referenceDistanceMeters: Double = 1.2
    private let falloffExponent: Double = 1.35

    func estimateZone(depthMeters: Float, target: ARPlacementTarget) -> ARPlacementZoneEstimate {
        let depth = max(0.25, Double(depthMeters))
        let ratio = referenceDistanceMeters / depth
        let estimatedLux = max(70, min(12000, target.baselineLux * pow(ratio, falloffExponent)))

        let minBound = target.minLux * (1 - target.tolerancePercent)
        let maxBound = target.maxLux * (1 + target.tolerancePercent)

        let zone: PlacementZone
        if estimatedLux >= target.minLux, estimatedLux <= target.maxLux {
            zone = .best
        } else if estimatedLux >= minBound, estimatedLux <= maxBound {
            zone = .acceptable
        } else {
            zone = .avoid
        }

        return ARPlacementZoneEstimate(zone: zone, estimatedLux: estimatedLux)
    }
}
