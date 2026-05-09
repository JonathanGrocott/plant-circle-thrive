import XCTest
@testable import PlantCircleAdvisor

final class RecommendationEngineTests: XCTestCase {
    private let engine = RecommendationEngine()

    func testClassifySpotLowLight() {
        let snapshot = SensorSnapshot(
            timestamp: .now,
            compassHeadingDegrees: 90,
            estimatedLux: 400,
            lightConfidence: 0.8,
            isLiDARAvailable: false,
            hasDepthMesh: false
        )
        let context = SpotContext(
            roomType: .bedroom,
            windowDistanceMeters: 2,
            windowDirection: .north,
            obstructionLevel: .moderate
        )

        let profile = engine.classifySpot(snapshot: snapshot, context: context)
        XCTAssertEqual(profile.lightCategory, .low)
    }

    func testRecommendSortsByScoreThenName() {
        let snapshot = SensorSnapshot(
            timestamp: .now,
            compassHeadingDegrees: 90,
            estimatedLux: 1500,
            lightConfidence: 0.9,
            isLiDARAvailable: true,
            hasDepthMesh: true
        )
        let context = SpotContext(
            roomType: .livingRoom,
            windowDistanceMeters: 1,
            windowDirection: .east,
            obstructionLevel: .none
        )
        let profile = engine.classifySpot(snapshot: snapshot, context: context)

        let recommendations = engine.recommend(for: profile, plants: SeedCatalog.plants)

        XCTAssertFalse(recommendations.isEmpty)
        XCTAssertGreaterThanOrEqual(recommendations[0].score, recommendations[1].score)
    }

    func testEvaluateReturnsFailForOutOfRange() {
        let snapshot = SensorSnapshot(
            timestamp: .now,
            compassHeadingDegrees: 0,
            estimatedLux: 80,
            lightConfidence: 0.7,
            isLiDARAvailable: false,
            hasDepthMesh: false
        )
        let context = SpotContext(
            roomType: .office,
            windowDistanceMeters: 5,
            windowDirection: .north,
            obstructionLevel: .heavy
        )
        let profile = engine.classifySpot(snapshot: snapshot, context: context)

        let monstera = SeedCatalog.plants.first { $0.id == "monstera-deliciosa" }!
        let result = engine.evaluate(plant: monstera, for: profile)

        XCTAssertEqual(result.result, .fail)
    }

    func testDirectLightZoneBoostsDirectLightPlants() {
        let snapshot = SensorSnapshot(
            timestamp: .now,
            compassHeadingDegrees: 180,
            estimatedLux: 2600,
            lightConfidence: 0.9,
            isLiDARAvailable: true,
            hasDepthMesh: true
        )
        let context = SpotContext(
            roomType: .livingRoom,
            windowDistanceMeters: 0.8,
            windowDirection: .south,
            obstructionLevel: .none
        )
        let profile = engine.classifySpot(snapshot: snapshot, context: context)
        let mediumPlant = makePlant(id: "medium", name: "Medium Plant", zones: [.medium])
        let directPlant = makePlant(id: "direct", name: "Direct Plant", zones: [.directLight])

        let recommendations = engine.recommend(for: profile, plants: [mediumPlant, directPlant])

        XCTAssertEqual(profile.lightCategory, .directLight)
        XCTAssertEqual(recommendations.first?.plant.id, "direct")
    }

    private func makePlant(id: String, name: String, zones: [LightCategory]) -> PlantProfile {
        PlantProfile(
            id: id,
            name: name,
            scientificName: name,
            shortDescription: name,
            lightEnvelope: LightEnvelope(
                minLux: 900,
                maxLux: 3200,
                preferredDirections: [.south],
                tolerancePercent: 0.3
            ),
            preferredLightCategories: zones,
            isBeginnerFriendly: true,
            isPetSafe: true,
            productID: id,
            productPath: "/products/\(id)",
            productImageURL: nil
        )
    }
}
