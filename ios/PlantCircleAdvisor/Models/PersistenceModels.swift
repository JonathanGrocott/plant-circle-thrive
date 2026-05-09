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
    var preferredLightCategoriesCSV: String?
    var preferredDirectionsCSV: String
    var tolerancePercent: Double
    var isBeginnerFriendly: Bool
    var isPetSafe: Bool
    var productID: String
    var productPath: String
    var productImageURL: String?
    var productVariantID: String?
    var productPrice: String?
    var isProductAvailable: Bool?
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
        preferredLightCategoriesCSV: String? = nil,
        preferredDirectionsCSV: String,
        tolerancePercent: Double,
        isBeginnerFriendly: Bool,
        isPetSafe: Bool,
        productID: String,
        productPath: String,
        productImageURL: String? = nil,
        productVariantID: String? = nil,
        productPrice: String? = nil,
        isProductAvailable: Bool? = nil,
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
        self.preferredLightCategoriesCSV = preferredLightCategoriesCSV
        self.preferredDirectionsCSV = preferredDirectionsCSV
        self.tolerancePercent = tolerancePercent
        self.isBeginnerFriendly = isBeginnerFriendly
        self.isPetSafe = isPetSafe
        self.productID = productID
        self.productPath = productPath
        self.productImageURL = productImageURL
        self.productVariantID = productVariantID
        self.productPrice = productPrice
        self.isProductAvailable = isProductAvailable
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
        let lightCategories = preferredLightCategoriesCSV?
            .split(separator: ",")
            .compactMap { LightCategory(rawValue: String($0)) } ?? []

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
            preferredLightCategories: lightCategories,
            isBeginnerFriendly: isBeginnerFriendly,
            isPetSafe: isPetSafe,
            productID: productID,
            productPath: productPath,
            productImageURL: productImageURL,
            productVariantID: productVariantID,
            productPrice: productPrice,
            isProductAvailable: isProductAvailable,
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
