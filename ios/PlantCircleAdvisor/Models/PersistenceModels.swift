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
            productPath: productPath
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
