import Foundation

enum RoomType: String, Codable, CaseIterable, Identifiable {
    case bedroom
    case livingRoom
    case kitchen
    case bathroom
    case office

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bedroom: "Bedroom"
        case .livingRoom: "Living Room"
        case .kitchen: "Kitchen"
        case .bathroom: "Bathroom"
        case .office: "Office"
        }
    }
}

enum WindowDirection: String, Codable, CaseIterable, Identifiable {
    case north
    case east
    case south
    case west
    case northeast
    case northwest
    case southeast
    case southwest

    var id: String { rawValue }

    var headingDegrees: Double {
        switch self {
        case .north: 0
        case .northeast: 45
        case .east: 90
        case .southeast: 135
        case .south: 180
        case .southwest: 225
        case .west: 270
        case .northwest: 315
        }
    }

    var title: String { rawValue.capitalized }
}

enum ObstructionLevel: String, Codable, CaseIterable, Identifiable {
    case none
    case light
    case moderate
    case heavy

    var id: String { rawValue }

    var multiplier: Double {
        switch self {
        case .none: 1.0
        case .light: 0.85
        case .moderate: 0.65
        case .heavy: 0.45
        }
    }
}

struct SpotContext: Codable, Hashable {
    var roomType: RoomType
    var windowDistanceMeters: Double
    var windowDirection: WindowDirection
    var obstructionLevel: ObstructionLevel
}

struct SensorSnapshot: Codable, Hashable {
    var timestamp: Date
    var compassHeadingDegrees: Double
    var estimatedLux: Double
    var lightConfidence: Double
    var isLiDARAvailable: Bool
    var hasDepthMesh: Bool
}

struct ARScanSummary: Codable, Hashable {
    var timestamp: Date
    var bestSamples: Int
    var acceptableSamples: Int
    var avoidSamples: Int
    var averageDepthMeters: Double

    var totalSamples: Int {
        bestSamples + acceptableSamples + avoidSamples
    }

    var confidence: Double {
        guard totalSamples > 0 else { return 0 }
        return min(1, Double(totalSamples) / 120.0)
    }
}

enum LightCategory: String, Codable, CaseIterable {
    case low
    case medium
    case brightIndirect
}

struct SpotProfile: Codable, Hashable {
    var lightCategory: LightCategory
    var normalizedLux: Double
    var directionAlignment: Double
    var confidence: Double
    var context: SpotContext
    var snapshot: SensorSnapshot
}

struct LightEnvelope: Codable, Hashable {
    var minLux: Double
    var maxLux: Double
    var preferredDirections: [WindowDirection]
    var tolerancePercent: Double
}

struct PlantProfile: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var scientificName: String
    var shortDescription: String
    var lightEnvelope: LightEnvelope
    var isBeginnerFriendly: Bool
    var isPetSafe: Bool
    var productID: String
    var productPath: String
}

enum PlacementZone: String, Codable {
    case best
    case acceptable
    case avoid
}

struct RecommendationScore: Identifiable, Hashable {
    var id: String { plant.id }
    var plant: PlantProfile
    var score: Double
    var reasons: [String]
    var placementZone: PlacementZone
}

enum PlantAdequacyResult: String {
    case pass
    case caution
    case fail
}

struct PlantCheckResult {
    var result: PlantAdequacyResult
    var explanation: String
    var tips: [String]
}

struct ReportPayload: Codable {
    var customerName: String
    var customerEmail: String
    var staffName: String
    var notes: String
    var snapshot: SensorSnapshot
    var topRecommendations: [String]
}
