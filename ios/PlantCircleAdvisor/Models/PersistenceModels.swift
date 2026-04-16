import Foundation
import SwiftData

@Model
final class CachedPlant {
    @Attribute(.unique) var id: String
    var name: String
    var scientificName: String
    var shortDescription: String
    var minLux: Double
    var maxLux: Double
    var preferredDirectionsCSV: String
    var tolerancePercent: Double
    var isBeginnerFriendly: Bool
    var isPetSafe: Bool
    var productID: String
    var productPath: String
    var productImageURL: String?
    var careLevelRaw: String?
    var wateringIntervalDaysMin: Double?
    var wateringIntervalDaysMax: Double?
    var humidityPercentMin: Double?
    var humidityPercentMax: Double?
    var temperatureCelsiusMin: Double?
    var temperatureCelsiusMax: Double?
    var careNotes: String?
    var careExtractionConfidence: Double?
    var updatedAt: Date

    init(
        id: String,
        name: String,
        scientificName: String,
        shortDescription: String,
        minLux: Double,
        maxLux: Double,
        preferredDirectionsCSV: String,
        tolerancePercent: Double,
        isBeginnerFriendly: Bool,
        isPetSafe: Bool,
        productID: String,
        productPath: String,
        productImageURL: String? = nil,
        careLevelRaw: String? = nil,
        wateringIntervalDaysMin: Double? = nil,
        wateringIntervalDaysMax: Double? = nil,
        humidityPercentMin: Double? = nil,
        humidityPercentMax: Double? = nil,
        temperatureCelsiusMin: Double? = nil,
        temperatureCelsiusMax: Double? = nil,
        careNotes: String? = nil,
        careExtractionConfidence: Double? = nil,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.scientificName = scientificName
        self.shortDescription = shortDescription
        self.minLux = minLux
        self.maxLux = maxLux
        self.preferredDirectionsCSV = preferredDirectionsCSV
        self.tolerancePercent = tolerancePercent
        self.isBeginnerFriendly = isBeginnerFriendly
        self.isPetSafe = isPetSafe
        self.productID = productID
        self.productPath = productPath
        self.productImageURL = productImageURL
        self.careLevelRaw = careLevelRaw
        self.wateringIntervalDaysMin = wateringIntervalDaysMin
        self.wateringIntervalDaysMax = wateringIntervalDaysMax
        self.humidityPercentMin = humidityPercentMin
        self.humidityPercentMax = humidityPercentMax
        self.temperatureCelsiusMin = temperatureCelsiusMin
        self.temperatureCelsiusMax = temperatureCelsiusMax
        self.careNotes = careNotes
        self.careExtractionConfidence = careExtractionConfidence
        self.updatedAt = updatedAt
    }

    func asPlantProfile() -> PlantProfile {
        let directions = preferredDirectionsCSV
            .split(separator: ",")
            .compactMap { WindowDirection(rawValue: String($0)) }

        return PlantProfile(
            id: id,
            name: name,
            scientificName: scientificName,
            shortDescription: shortDescription,
            lightEnvelope: LightEnvelope(
                minLux: minLux,
                maxLux: maxLux,
                preferredDirections: directions,
                tolerancePercent: tolerancePercent
            ),
            isBeginnerFriendly: isBeginnerFriendly,
            isPetSafe: isPetSafe,
            productID: productID,
            productPath: productPath,
            productImageURL: productImageURL,
            careProfile: careProfile()
        )
    }

    private func careProfile() -> PlantCareProfile? {
        guard
            let careLevelRaw,
            let careLevel = CareLevel(rawValue: careLevelRaw)
        else {
            return nil
        }

        let notes = careNotes?
            .split(separator: "|")
            .map { String($0) }
            .filter { !$0.isEmpty } ?? []

        return PlantCareProfile(
            careLevel: careLevel,
            wateringIntervalDaysMin: wateringIntervalDaysMin,
            wateringIntervalDaysMax: wateringIntervalDaysMax,
            humidityPercentMin: humidityPercentMin,
            humidityPercentMax: humidityPercentMax,
            temperatureCelsiusMin: temperatureCelsiusMin,
            temperatureCelsiusMax: temperatureCelsiusMax,
            careNotes: notes,
            extractionConfidence: careExtractionConfidence ?? 0
        )
    }
}

@Model
final class StoredScan {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var estimatedLux: Double
    var headingDegrees: Double
    var windowDirectionRaw: String
    var roomTypeRaw: String

    init(
        id: UUID = UUID(),
        createdAt: Date = .now,
        estimatedLux: Double,
        headingDegrees: Double,
        windowDirectionRaw: String,
        roomTypeRaw: String
    ) {
        self.id = id
        self.createdAt = createdAt
        self.estimatedLux = estimatedLux
        self.headingDegrees = headingDegrees
        self.windowDirectionRaw = windowDirectionRaw
        self.roomTypeRaw = roomTypeRaw
    }
}
