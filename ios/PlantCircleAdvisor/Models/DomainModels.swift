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

    static let `default` = SpotContext(
        roomType: .livingRoom,
        windowDistanceMeters: 1.5,
        windowDirection: .east,
        obstructionLevel: .light
    )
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
    var cameraTravelMeters: Double = 0
    var areaSummaries: [ARPlacementAreaSummary] = []
    var surfacePatches: [ARPlacementSurfacePatch] = []

    var totalSamples: Int {
        bestSamples + acceptableSamples + avoidSamples
    }

    var confidence: Double {
        guard totalSamples > 0 else { return 0 }
        return min(1, Double(totalSamples) / 120.0)
    }

    var rankedAreaSummaries: [ARPlacementAreaSummary] {
        areaSummaries
            .filter { $0.totalSamples >= 4 }
            .sorted { lhs, rhs in
                if lhs.suitabilityScore == rhs.suitabilityScore {
                    return lhs.totalSamples > rhs.totalSamples
                }
                return lhs.suitabilityScore > rhs.suitabilityScore
            }
    }

    var rankedSurfacePatches: [ARPlacementSurfacePatch] {
        surfacePatches.sorted { lhs, rhs in
            if lhs.suitabilityScore == rhs.suitabilityScore {
                return lhs.sampleCount > rhs.sampleCount
            }
            return lhs.suitabilityScore > rhs.suitabilityScore
        }
    }
}

struct ARNormalizedPoint: Codable, Hashable {
    var x: Double
    var y: Double
}

struct ARWorldPoint: Codable, Hashable {
    var x: Double
    var y: Double
    var z: Double
}

enum ARPlacementSurfaceKind: String, Codable, Hashable {
    case ceiling
    case door
    case floor
    case table
    case seat
    case wall
    case window
    case flatSurface
    case unknown

    var title: String {
        switch self {
        case .ceiling: "Ceiling"
        case .door: "Door"
        case .floor: "Floor"
        case .table: "Table"
        case .seat: "Seat"
        case .wall: "Wall"
        case .window: "Window"
        case .flatSurface: "Flat Surface"
        case .unknown: "Surface"
        }
    }

    var isPlacementCandidate: Bool {
        switch self {
        case .floor, .table, .seat, .flatSurface:
            true
        case .ceiling, .door, .wall, .window, .unknown:
            false
        }
    }

    var isLightContext: Bool {
        self == .window
    }
}

struct ARPlacementSurfacePatch: Codable, Hashable, Identifiable {
    var id: String
    var area: ARPlacementArea
    var kind: ARPlacementSurfaceKind
    var points: [ARNormalizedPoint]
    var worldPoints: [ARWorldPoint] = []
    var suitabilityScore: Double
    var qualityZone: PlacementZone
    var estimatedLux: Double
    var averageDepthMeters: Double
    var sampleCount: Int
}

enum ARPlacementArea: String, Codable, CaseIterable, Identifiable {
    case frontLeft
    case frontCenter
    case frontRight
    case middleLeft
    case middleCenter
    case middleRight
    case backLeft
    case backCenter
    case backRight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .frontLeft: "Front Left"
        case .frontCenter: "Front Center"
        case .frontRight: "Front Right"
        case .middleLeft: "Middle Left"
        case .middleCenter: "Middle Center"
        case .middleRight: "Middle Right"
        case .backLeft: "Back Left"
        case .backCenter: "Back Center"
        case .backRight: "Back Right"
        }
    }

    var guidance: String {
        switch self {
        case .frontLeft: "the closer left side of the scanned area"
        case .frontCenter: "the closer center of the scanned area"
        case .frontRight: "the closer right side of the scanned area"
        case .middleLeft: "the middle-left portion of the scan"
        case .middleCenter: "the middle of the scan"
        case .middleRight: "the middle-right portion of the scan"
        case .backLeft: "the farther left side of the scanned area"
        case .backCenter: "the farther center of the scanned area"
        case .backRight: "the farther right side of the scanned area"
        }
    }
}

struct ARPlacementAreaSummary: Codable, Hashable, Identifiable {
    var area: ARPlacementArea
    var bestSamples: Int
    var acceptableSamples: Int
    var avoidSamples: Int
    var averageDepthMeters: Double

    var id: String { area.id }

    var totalSamples: Int {
        bestSamples + acceptableSamples + avoidSamples
    }

    var suitabilityScore: Double {
        guard totalSamples > 0 else { return 0 }
        let weighted = (Double(bestSamples) * 1.0) + (Double(acceptableSamples) * 0.55) - (Double(avoidSamples) * 0.35)
        return min(max(weighted / Double(totalSamples), 0), 1)
    }

    var qualityZone: PlacementZone {
        switch suitabilityScore {
        case 0.72...:
            .best
        case 0.45..<0.72:
            .acceptable
        default:
            .avoid
        }
    }
}

enum LightCategory: String, CaseIterable, Hashable {
    case low
    case medium
    case directLight

    var title: String {
        switch self {
        case .low: "Low Light"
        case .medium: "Medium Light"
        case .directLight: "Direct Light"
        }
    }
}

extension LightCategory: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        switch rawValue {
        case "low":
            self = .low
        case "medium":
            self = .medium
        case "directLight", "direct", "brightIndirect":
            self = .directLight
        default:
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown light category: \(rawValue)"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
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

enum CareLevel: String, Codable, CaseIterable {
    case easy
    case moderate
    case advanced
}

struct PlantCareProfile: Codable, Hashable {
    var careLevel: CareLevel
    var wateringIntervalDaysMin: Double?
    var wateringIntervalDaysMax: Double?
    var humidityPercentMin: Double?
    var humidityPercentMax: Double?
    var temperatureCelsiusMin: Double?
    var temperatureCelsiusMax: Double?
    var careNotes: [String]
    var extractionConfidence: Double
}

struct PlantProfile: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var scientificName: String
    var shortDescription: String
    var lightEnvelope: LightEnvelope
    var preferredLightCategories: [LightCategory]
    var isBeginnerFriendly: Bool
    var isPetSafe: Bool
    var productID: String
    var productPath: String
    var productImageURL: String?
    var productVariantID: String?
    var productPrice: String?
    var isProductAvailable: Bool?
    var careProfile: PlantCareProfile? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case scientificName
        case shortDescription
        case lightEnvelope
        case preferredLightCategories
        case lightZones
        case isBeginnerFriendly
        case isPetSafe
        case productID
        case productId
        case productPath
        case productImageURL
        case productVariantID
        case productVariantId
        case productPrice
        case isProductAvailable
        case careProfile
    }

    init(
        id: String,
        name: String,
        scientificName: String,
        shortDescription: String,
        lightEnvelope: LightEnvelope,
        preferredLightCategories: [LightCategory] = [],
        isBeginnerFriendly: Bool,
        isPetSafe: Bool,
        productID: String,
        productPath: String,
        productImageURL: String?,
        productVariantID: String? = nil,
        productPrice: String? = nil,
        isProductAvailable: Bool? = nil,
        careProfile: PlantCareProfile? = nil
    ) {
        self.id = id
        self.name = name
        self.scientificName = scientificName
        self.shortDescription = shortDescription
        self.lightEnvelope = lightEnvelope
        self.preferredLightCategories = preferredLightCategories.isEmpty
            ? PlantProfile.inferPreferredLightCategories(from: lightEnvelope)
            : preferredLightCategories
        self.isBeginnerFriendly = isBeginnerFriendly
        self.isPetSafe = isPetSafe
        self.productID = productID
        self.productPath = productPath
        self.productImageURL = productImageURL
        self.productVariantID = productVariantID
        self.productPrice = productPrice
        self.isProductAvailable = isProductAvailable
        self.careProfile = careProfile
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        scientificName = try container.decode(String.self, forKey: .scientificName)
        shortDescription = try container.decode(String.self, forKey: .shortDescription)
        lightEnvelope = try container.decode(LightEnvelope.self, forKey: .lightEnvelope)
        let decodedPreferredLightCategories = try container.decodeIfPresent([LightCategory].self, forKey: .preferredLightCategories)
            ?? container.decodeIfPresent([LightCategory].self, forKey: .lightZones)
            ?? []
        preferredLightCategories = decodedPreferredLightCategories.isEmpty
            ? PlantProfile.inferPreferredLightCategories(from: lightEnvelope)
            : decodedPreferredLightCategories
        isBeginnerFriendly = try container.decode(Bool.self, forKey: .isBeginnerFriendly)
        isPetSafe = try container.decode(Bool.self, forKey: .isPetSafe)
        productID = try container.decodeIfPresent(String.self, forKey: .productID)
            ?? container.decode(String.self, forKey: .productId)
        productPath = try container.decode(String.self, forKey: .productPath)
        productImageURL = try container.decodeIfPresent(String.self, forKey: .productImageURL)
        productVariantID = try container.decodeIfPresent(String.self, forKey: .productVariantID)
            ?? container.decodeIfPresent(String.self, forKey: .productVariantId)
        productPrice = try container.decodeIfPresent(String.self, forKey: .productPrice)
        isProductAvailable = try container.decodeIfPresent(Bool.self, forKey: .isProductAvailable)
        careProfile = try container.decodeIfPresent(PlantCareProfile.self, forKey: .careProfile)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(scientificName, forKey: .scientificName)
        try container.encode(shortDescription, forKey: .shortDescription)
        try container.encode(lightEnvelope, forKey: .lightEnvelope)
        try container.encode(preferredLightCategories, forKey: .preferredLightCategories)
        try container.encode(isBeginnerFriendly, forKey: .isBeginnerFriendly)
        try container.encode(isPetSafe, forKey: .isPetSafe)
        try container.encode(productID, forKey: .productID)
        try container.encode(productPath, forKey: .productPath)
        try container.encodeIfPresent(productImageURL, forKey: .productImageURL)
        try container.encodeIfPresent(productVariantID, forKey: .productVariantID)
        try container.encodeIfPresent(productPrice, forKey: .productPrice)
        try container.encodeIfPresent(isProductAvailable, forKey: .isProductAvailable)
        try container.encodeIfPresent(careProfile, forKey: .careProfile)
    }

    static func inferPreferredLightCategories(from envelope: LightEnvelope) -> [LightCategory] {
        var categories: [LightCategory] = []
        let lowerBound = envelope.minLux * (1 - envelope.tolerancePercent)
        let upperBound = envelope.maxLux * (1 + envelope.tolerancePercent)

        if lowerBound < 700 {
            categories.append(.low)
        }
        if upperBound >= 700 && lowerBound < 1800 {
            categories.append(.medium)
        }
        if upperBound >= 1800 {
            categories.append(.directLight)
        }

        return categories.isEmpty ? [.medium] : categories
    }
}

struct ShoppingCartItem: Codable, Identifiable, Hashable {
    var id: String { plant.id }
    var plant: PlantProfile
    var quantity: Int

    var variantID: String? {
        plant.productVariantID?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
    }

    var linePriceText: String? {
        guard
            let priceText = plant.productPrice,
            let price = Decimal(string: priceText, locale: Locale(identifier: "en_US_POSIX"))
        else {
            return plant.productPrice
        }

        let total = price * Decimal(quantity)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: NSDecimalNumber(decimal: total))
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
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
