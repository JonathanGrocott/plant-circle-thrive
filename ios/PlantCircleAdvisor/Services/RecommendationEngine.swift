import Foundation

struct AIRecommendationSettings {
    let enabled: Bool
    let apiKey: String
    let model: String
}

struct LLMEnrichmentResult {
    let recommendations: [RecommendationScore]
    let usedAI: Bool
    let model: String?
}

struct RecommendationEngine {
    func classifySpot(snapshot: SensorSnapshot, context: SpotContext) -> SpotProfile {
        let category: LightCategory

        switch snapshot.estimatedLux {
        case ..<700:
            category = .low
        case 700..<1800:
            category = .medium
        default:
            category = .directLight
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
                let idealFitScore = scoreIdealLightFit(lux: spot.normalizedLux, envelope: plant.lightEnvelope)
                let zoneScore = scoreLightZoneMatch(spot: spot, plant: plant)
                let directionScore = scoreDirectionMatch(spot: spot, envelope: plant.lightEnvelope)
                let careScore = scoreCareContext(plant: plant, spot: spot)
                let specificityScore = scoreCatalogSpecificity(plant: plant)
                let catalogSpreadScore = stableCatalogSpreadScore(for: plant)
                let beginnerBonus = plant.isBeginnerFriendly ? 0.05 : 0
                let confidenceWeight = spot.confidence * 0.04
                let total = min(
                    1.0,
                    (lightScore * 0.24)
                        + (idealFitScore * 0.18)
                        + (zoneScore * 0.16)
                        + (directionScore * 0.13)
                        + (careScore * 0.12)
                        + (specificityScore * 0.08)
                        + (catalogSpreadScore * 0.06)
                        + beginnerBonus
                        + confidenceWeight
                )

                return RecommendationScore(
                    plant: plant,
                    score: total,
                    reasons: reasons(for: plant, score: total, spot: spot, careScore: careScore, zoneScore: zoneScore),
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
            return 0.72 + (scoreIdealLightFit(lux: lux, envelope: envelope) * 0.28)
        }

        if lux >= lowerBound, lux < minLux {
            return max(0.4, (lux - lowerBound) / (minLux - lowerBound))
        }

        if lux > maxLux, lux <= upperBound {
            return max(0.4, 1 - ((lux - maxLux) / (upperBound - maxLux)))
        }

        return 0.15
    }

    private func scoreIdealLightFit(lux: Double, envelope: LightEnvelope) -> Double {
        let midpoint = (envelope.minLux + envelope.maxLux) / 2
        let halfRange = max((envelope.maxLux - envelope.minLux) / 2, 1)
        let distanceFromMidpoint = abs(lux - midpoint)
        return min(max(1 - (distanceFromMidpoint / halfRange), 0.15), 1)
    }

    private func scoreDirectionMatch(spot: SpotProfile, envelope: LightEnvelope) -> Double {
        guard !envelope.preferredDirections.isEmpty else { return 0.6 }

        let spotDirection = closestDirection(for: spot.snapshot.compassHeadingDegrees)
        if envelope.preferredDirections.contains(spotDirection) {
            return 1.0
        }

        return 0.35
    }

    private func scoreLightZoneMatch(spot: SpotProfile, plant: PlantProfile) -> Double {
        let zones = plant.preferredLightCategories.isEmpty
            ? PlantProfile.inferPreferredLightCategories(from: plant.lightEnvelope)
            : plant.preferredLightCategories

        if zones.contains(spot.lightCategory) {
            return 1.0
        }

        if spot.lightCategory == .medium {
            return 0.55
        }

        if zones.contains(.medium) {
            return 0.42
        }

        return 0.18
    }

    private func scoreCatalogSpecificity(plant: PlantProfile) -> Double {
        let luxRange = max(plant.lightEnvelope.maxLux - plant.lightEnvelope.minLux, 1)
        let rangeScore = 1 - min(max((luxRange - 900) / 5200, 0), 1)
        let careSignalScore = plant.careProfile == nil ? 0.45 : 0.8
        let productSignalScore = plant.productImageURL == nil ? 0.55 : 0.75
        return min(max((rangeScore * 0.55) + (careSignalScore * 0.25) + (productSignalScore * 0.20), 0.2), 1)
    }

    private func stableCatalogSpreadScore(for plant: PlantProfile) -> Double {
        let seed = plant.id.unicodeScalars.reduce(0) { partial, scalar in
            ((partial * 31) + Int(scalar.value)) % 997
        }
        return Double(seed % 100) / 99.0
    }

    private func scoreCareContext(plant: PlantProfile, spot: SpotProfile) -> Double {
        guard let care = plant.careProfile else { return 0.62 }

        var score = 0.5
        if care.careLevel == .easy {
            score += 0.2
        } else if care.careLevel == .advanced {
            score -= 0.12
        }

        if let minHumidity = care.humidityPercentMin, minHumidity > 55 {
            let likelyDryRoom = [.office, .bedroom].contains(spot.context.roomType)
            if likelyDryRoom {
                score -= 0.08
            }
        }

        if let minDays = care.wateringIntervalDaysMin, minDays <= 4 {
            let farFromWindow = spot.context.windowDistanceMeters > 2.2
            if farFromWindow && spot.normalizedLux < 900 {
                score -= 0.08
            }
        }

        return min(max(score, 0.2), 1)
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

    private func reasons(for plant: PlantProfile, score: Double, spot: SpotProfile, careScore: Double, zoneScore: Double) -> [String] {
        var messages = [String]()

        let zoneNames = plant.preferredLightCategories.map(\.title).joined(separator: ", ")
        if zoneScore >= 0.9 {
            messages.append("Matches the \(spot.lightCategory.title) zone from this scan.")
        } else if !zoneNames.isEmpty {
            messages.append("Best in \(zoneNames); this scan reads as \(spot.lightCategory.title).")
        }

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

        if let care = plant.careProfile {
            if let minWaterDays = care.wateringIntervalDaysMin, let maxWaterDays = care.wateringIntervalDaysMax {
                if minWaterDays == maxWaterDays {
                    messages.append("Typical watering cadence is around every \(Int(minWaterDays)) days.")
                } else {
                    messages.append("Typical watering cadence is every \(Int(minWaterDays))-\(Int(maxWaterDays)) days.")
                }
            }

            if care.careLevel == .easy {
                messages.append("Low-friction care pattern makes this easier to keep thriving.")
            } else if care.careLevel == .advanced {
                messages.append("Higher-care profile: closer monitoring may be needed.")
            }

            if careScore < 0.45 {
                messages.append("Care needs may be slightly demanding for this exact room setup.")
            }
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

struct LLMRecommendationService {
    func enrichRecommendations(
        _ recommendations: [RecommendationScore],
        spot: SpotProfile,
        settings: AIRecommendationSettings
    ) async -> LLMEnrichmentResult {
        guard settings.enabled else {
            return LLMEnrichmentResult(recommendations: recommendations, usedAI: false, model: nil)
        }
        let apiKey = settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else {
            return LLMEnrichmentResult(recommendations: recommendations, usedAI: false, model: nil)
        }

        guard !recommendations.isEmpty else {
            return LLMEnrichmentResult(recommendations: recommendations, usedAI: false, model: nil)
        }
        let candidates = Array(recommendations.prefix(8))
        let model = settings.model.isEmpty ? "gpt-4o-mini" : settings.model

        do {
            let llmItems = try await fetchLLMAdjustments(
                apiKey: apiKey,
                model: model,
                spot: spot,
                candidates: candidates
            )
            guard !llmItems.isEmpty else {
                return LLMEnrichmentResult(recommendations: recommendations, usedAI: false, model: model)
            }

            let byID = Dictionary(uniqueKeysWithValues: llmItems.map { ($0.id, $0) })
            let enriched = recommendations
                .map { recommendation in
                    guard let item = byID[recommendation.plant.id] else {
                        return recommendation
                    }

                    var reasons = recommendation.reasons
                    if let why = item.why, !why.isEmpty {
                        reasons.insert(why, at: 0)
                    }
                    if let caution = item.caution, !caution.isEmpty {
                        reasons.append(caution)
                    }
                    return RecommendationScore(
                        plant: recommendation.plant,
                        score: recommendation.score,
                        reasons: Array(Set(reasons)).prefix(6).map { $0 },
                        placementZone: recommendation.placementZone
                    )
                }
                .sorted { lhs, rhs in
                    if lhs.score == rhs.score { return lhs.plant.name < rhs.plant.name }
                    return lhs.score > rhs.score
                }
            return LLMEnrichmentResult(recommendations: enriched, usedAI: true, model: model)
        } catch {
            return LLMEnrichmentResult(recommendations: recommendations, usedAI: false, model: model)
        }
    }

    private func fetchLLMAdjustments(
        apiKey: String,
        model: String,
        spot: SpotProfile,
        candidates: [RecommendationScore]
    ) async throws -> [LLMRecommendationItem] {
        let system = """
        You are an indoor plant advisor. Return strict JSON only.
        """
        let user = """
        Given the scan and candidate plants, return:
        {"items":[{"id":"<plant_id>","score_adjust":-0.08..0.08,"why":"short reason","caution":"optional short caution"}]}

        Scan:
        - lux: \(Int(spot.normalizedLux))
        - lightZone: \(spot.lightCategory.title)
        - roomType: \(spot.context.roomType.rawValue)
        - windowDirection: \(spot.context.windowDirection.rawValue)
        - windowDistanceMeters: \(String(format: "%.1f", spot.context.windowDistanceMeters))
        - confidence: \(String(format: "%.2f", spot.confidence))

        Candidates:
        \(candidates.map { candidate in
            """
            - id: \(candidate.plant.id)
              name: \(candidate.plant.name)
              currentScore: \(String(format: "%.3f", candidate.score))
              preferredLightZones: \(candidate.plant.preferredLightCategories.map(\.title).joined(separator: ", "))
              minLux: \(Int(candidate.plant.lightEnvelope.minLux))
              maxLux: \(Int(candidate.plant.lightEnvelope.maxLux))
              careLevel: \(candidate.plant.careProfile?.careLevel.rawValue ?? "unknown")
              wateringDaysMin: \(candidate.plant.careProfile?.wateringIntervalDaysMin.map { String(format: "%.1f", $0) } ?? "unknown")
              wateringDaysMax: \(candidate.plant.careProfile?.wateringIntervalDaysMax.map { String(format: "%.1f", $0) } ?? "unknown")
            """
        }.joined(separator: "\n"))
        """

        let requestBody = ChatCompletionRequest(
            model: model,
            messages: [
                .init(role: "system", content: system),
                .init(role: "user", content: user),
            ],
            temperature: 0.2
        )

        var request = URLRequest(url: URL(string: "https://api.openai.com/v1/chat/completions")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 12
        request.httpBody = try JSONEncoder().encode(requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "LLMRecommendationService", code: 1)
        }

        let completion = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let content = completion.choices.first?.message.content else {
            return []
        }

        let jsonText = extractJSONObject(from: content)
        let parsed = try JSONDecoder().decode(LLMRecommendationPayload.self, from: Data(jsonText.utf8))
        return parsed.items
    }

    private func extractJSONObject(from text: String) -> String {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") else {
            return #"{"items":[]}"#
        }
        return String(text[start...end])
    }

    private func zone(for score: Double) -> PlacementZone {
        switch score {
        case 0.72...:
            return .best
        case 0.45..<0.72:
            return .acceptable
        default:
            return .avoid
        }
    }
}

private struct ChatCompletionRequest: Encodable {
    struct Message: Encodable {
        let role: String
        let content: String
    }

    let model: String
    let messages: [Message]
    let temperature: Double
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String
        }

        let message: Message
    }

    let choices: [Choice]
}

private struct LLMRecommendationPayload: Decodable {
    let items: [LLMRecommendationItem]
}

private struct LLMRecommendationItem: Decodable {
    let id: String
    let scoreAdjust: Double?
    let why: String?
    let caution: String?

    enum CodingKeys: String, CodingKey {
        case id
        case scoreAdjust = "score_adjust"
        case why
        case caution
    }
}
