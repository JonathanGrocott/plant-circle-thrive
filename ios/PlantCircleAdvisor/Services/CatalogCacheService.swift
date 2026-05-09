import Foundation
import SwiftData

enum CatalogCacheService {
    @MainActor
    static func ensureSeedData(context: ModelContext) throws {
        var descriptor = FetchDescriptor<CachedPlant>()
        descriptor.fetchLimit = 1
        let existing = try context.fetch(descriptor)
        guard existing.isEmpty else { return }

        for plant in SeedCatalog.plants {
            context.insert(cacheModel(from: plant))
        }

        try context.save()
    }

    @MainActor
    static func loadPlantProfiles(context: ModelContext) throws -> [PlantProfile] {
        let descriptor = FetchDescriptor<CachedPlant>(
            sortBy: [SortDescriptor(\CachedPlant.name, order: .forward)]
        )
        return try context.fetch(descriptor).map { $0.asPlantProfile() }
    }

    @MainActor
    static func upsert(plants: [PlantProfile], context: ModelContext) throws {
        for plant in plants {
            let predicate = #Predicate<CachedPlant> { $0.id == plant.id }
            var descriptor = FetchDescriptor<CachedPlant>(predicate: predicate)
            descriptor.fetchLimit = 1
            let existing = try context.fetch(descriptor).first

            if let existing {
                existing.name = plant.name
                existing.scientificName = plant.scientificName
                existing.shortDescription = plant.shortDescription
                existing.minLux = plant.lightEnvelope.minLux
                existing.maxLux = plant.lightEnvelope.maxLux
                existing.preferredLightCategoriesCSV = plant.preferredLightCategories.map(\.rawValue).joined(separator: ",")
                existing.preferredDirectionsCSV = plant.lightEnvelope.preferredDirections.map(\.rawValue).joined(separator: ",")
                existing.tolerancePercent = plant.lightEnvelope.tolerancePercent
                existing.isBeginnerFriendly = plant.isBeginnerFriendly
                existing.isPetSafe = plant.isPetSafe
                existing.productID = plant.productID
                existing.productPath = plant.productPath
                existing.productImageURL = plant.productImageURL
                existing.productVariantID = plant.productVariantID
                existing.productPrice = plant.productPrice
                existing.isProductAvailable = plant.isProductAvailable
                existing.careLevelRaw = plant.careProfile?.careLevel.rawValue
                existing.wateringIntervalDaysMin = plant.careProfile?.wateringIntervalDaysMin
                existing.wateringIntervalDaysMax = plant.careProfile?.wateringIntervalDaysMax
                existing.humidityPercentMin = plant.careProfile?.humidityPercentMin
                existing.humidityPercentMax = plant.careProfile?.humidityPercentMax
                existing.temperatureCelsiusMin = plant.careProfile?.temperatureCelsiusMin
                existing.temperatureCelsiusMax = plant.careProfile?.temperatureCelsiusMax
                existing.careNotes = plant.careProfile?.careNotes.joined(separator: "|")
                existing.careExtractionConfidence = plant.careProfile?.extractionConfidence
                existing.updatedAt = .now
            } else {
                context.insert(cacheModel(from: plant))
            }
        }

        try context.save()
    }

    private static func cacheModel(from plant: PlantProfile) -> CachedPlant {
        CachedPlant(
            id: plant.id,
            name: plant.name,
            scientificName: plant.scientificName,
            shortDescription: plant.shortDescription,
            minLux: plant.lightEnvelope.minLux,
            maxLux: plant.lightEnvelope.maxLux,
            preferredLightCategoriesCSV: plant.preferredLightCategories.map(\.rawValue).joined(separator: ","),
            preferredDirectionsCSV: plant.lightEnvelope.preferredDirections.map(\.rawValue).joined(separator: ","),
            tolerancePercent: plant.lightEnvelope.tolerancePercent,
            isBeginnerFriendly: plant.isBeginnerFriendly,
            isPetSafe: plant.isPetSafe,
            productID: plant.productID,
            productPath: plant.productPath,
            productImageURL: plant.productImageURL,
            productVariantID: plant.productVariantID,
            productPrice: plant.productPrice,
            isProductAvailable: plant.isProductAvailable,
            careLevelRaw: plant.careProfile?.careLevel.rawValue,
            wateringIntervalDaysMin: plant.careProfile?.wateringIntervalDaysMin,
            wateringIntervalDaysMax: plant.careProfile?.wateringIntervalDaysMax,
            humidityPercentMin: plant.careProfile?.humidityPercentMin,
            humidityPercentMax: plant.careProfile?.humidityPercentMax,
            temperatureCelsiusMin: plant.careProfile?.temperatureCelsiusMin,
            temperatureCelsiusMax: plant.careProfile?.temperatureCelsiusMax,
            careNotes: plant.careProfile?.careNotes.joined(separator: "|"),
            careExtractionConfidence: plant.careProfile?.extractionConfidence
        )
    }
}
