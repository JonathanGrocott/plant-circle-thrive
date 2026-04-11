import Foundation

struct RecommendationEngine {
    func classifySpot(snapshot: SensorSnapshot, context: SpotContext) -> SpotProfile {
        let category: LightCategory

        switch snapshot.estimatedLux {
        case ..<700:
            category = .low
        case 700..<1800:
            category = .medium
        default:
            category = .brightIndirect
        }

        let directionAlignment = normalizedDirectionAlignment(
            heading: snapshot.compassHeadingDegrees,
            windowDirection: context.windowDirection
        )

        return SpotProfile(
            lightCategory: category,
            normalizedLux: snapshot.estimatedLux,
            directionAlignment: directionAlignment,
            confidence: snapshot.lightConfidence,
            context: context,
            snapshot: snapshot
        )
    }

    func recommend(for spot: SpotProfile, plants: [PlantProfile]) -> [RecommendationScore] {
        plants
            .map { plant in
                let lightScore = scoreLightMatch(lux: spot.normalizedLux, envelope: plant.lightEnvelope)
                let directionScore = scoreDirectionMatch(spot: spot, envelope: plant.lightEnvelope)
                let beginnerBonus = plant.isBeginnerFriendly ? 0.08 : 0
                let confidenceWeight = spot.confidence * 0.10
                let total = min(1.0, (lightScore * 0.62) + (directionScore * 0.2) + beginnerBonus + confidenceWeight)

                return RecommendationScore(
                    plant: plant,
                    score: total,
                    reasons: reasons(for: plant, score: total, spot: spot),
                    placementZone: zone(for: total)
                )
            }
            .sorted { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.plant.name < rhs.plant.name
                }
                return lhs.score > rhs.score
            }
    }

    func evaluate(plant: PlantProfile, for spot: SpotProfile) -> PlantCheckResult {
        let score = scoreLightMatch(lux: spot.normalizedLux, envelope: plant.lightEnvelope)

        let result: PlantAdequacyResult
        let explanation: String
        if score >= 0.72 {
            result = .pass
            explanation = "This spot is likely suitable for \(plant.name)."
        } else if score >= 0.45 {
            result = .caution
            explanation = "This spot is borderline for \(plant.name). Small placement adjustments are recommended."
        } else {
            result = .fail
            explanation = "This spot is likely not suitable for \(plant.name) without substantial changes."
        }

        return PlantCheckResult(
            result: result,
            explanation: explanation,
            tips: actionTips(for: result, plant: plant, spot: spot)
        )
    }

    private func scoreLightMatch(lux: Double, envelope: LightEnvelope) -> Double {
        let minLux = envelope.minLux
        let maxLux = envelope.maxLux
        let tolerance = envelope.tolerancePercent

        let lowerBound = minLux * (1 - tolerance)
        let upperBound = maxLux * (1 + tolerance)

        if lux >= minLux, lux <= maxLux {
            return 1.0
        }

        if lux >= lowerBound, lux < minLux {
            return max(0.4, (lux - lowerBound) / (minLux - lowerBound))
        }

        if lux > maxLux, lux <= upperBound {
            return max(0.4, 1 - ((lux - maxLux) / (upperBound - maxLux)))
        }

        return 0.15
    }

    private func scoreDirectionMatch(spot: SpotProfile, envelope: LightEnvelope) -> Double {
        guard !envelope.preferredDirections.isEmpty else { return 0.6 }

        let spotDirection = closestDirection(for: spot.snapshot.compassHeadingDegrees)
        if envelope.preferredDirections.contains(spotDirection) {
            return 1.0
        }

        return 0.35
    }

    private func normalizedDirectionAlignment(heading: Double, windowDirection: WindowDirection) -> Double {
        let difference = abs(heading - windowDirection.headingDegrees)
        let normalized = min(difference, 360 - difference) / 180
        return 1 - normalized
    }

    private func closestDirection(for heading: Double) -> WindowDirection {
        WindowDirection.allCases.min(by: {
            angleDifference(heading, $0.headingDegrees) < angleDifference(heading, $1.headingDegrees)
        }) ?? .north
    }

    private func angleDifference(_ lhs: Double, _ rhs: Double) -> Double {
        let difference = abs(lhs - rhs)
        return min(difference, 360 - difference)
    }

    private func reasons(for plant: PlantProfile, score: Double, spot: SpotProfile) -> [String] {
        var messages = [String]()

        if spot.normalizedLux >= plant.lightEnvelope.minLux && spot.normalizedLux <= plant.lightEnvelope.maxLux {
            messages.append("Light level is within the ideal range.")
        } else {
            messages.append("Light level is outside the ideal range but may still be workable.")
        }

        if plant.isBeginnerFriendly {
            messages.append("Beginner-friendly care profile.")
        }

        if plant.isPetSafe {
            messages.append("Pet-safe selection.")
        }

        if score > 0.8 {
            messages.append("High confidence placement for this spot.")
        }

        return messages
    }

    private func zone(for score: Double) -> PlacementZone {
        switch score {
        case 0.72...:
            .best
        case 0.45..<0.72:
            .acceptable
        default:
            .avoid
        }
    }

    private func actionTips(for result: PlantAdequacyResult, plant: PlantProfile, spot: SpotProfile) -> [String] {
        switch result {
        case .pass:
            [
                "Keep \(plant.name) at roughly the same distance from the window.",
                "Re-check this spot in a different time of day to confirm consistency."
            ]
        case .caution:
            [
                "Move the plant 0.5-1.0m closer to the window if possible.",
                "Use a sheer curtain to reduce harsh direct rays while preserving brightness.",
                "Re-scan during midday for a more stable reading."
            ]
        case .fail:
            [
                "Pick a lower-light tolerant plant for this spot.",
                "Try another location with brighter indirect light.",
                "Supplement with a grow light if this placement is required."
            ]
        }
    }
}
