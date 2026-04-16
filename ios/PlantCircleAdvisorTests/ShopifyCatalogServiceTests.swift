import XCTest
@testable import PlantCircleAdvisor

final class ShopifyCatalogServiceTests: XCTestCase {
    func testShouldIncludeRejectsAccessoriesAndOutdoorProducts() {
        let accessory = makeProduct(
            title: "Universal Potting Soil 10L",
            handle: "universal-potting-soil-10l",
            bodyHTML: "<p>Potting soil for balcony plants.</p>",
            tags: ["Soil"]
        )

        let outdoor = makeProduct(
            title: "Ajuga reptans – Shade Ground Cover Balcony Plant",
            handle: "ajuga-reptans",
            bodyHTML: "<p>Outdoor perennial for balcony plantings.</p>",
            tags: ["Outdoor"]
        )

        XCTAssertFalse(ShopifyCatalogService.shouldInclude(accessory))
        XCTAssertFalse(ShopifyCatalogService.shouldInclude(outdoor))
    }

    func testInferPlantProfileBuildsCatalogPlantFromIndoorProduct() {
        let product = makeProduct(
            title: "Ficus Lyrata (Fiddle Fig) Medium",
            handle: "ficus-lyrata-fiddle-fig-medium",
            bodyHTML: "<p>Thrives in bright, indirect light and is perfect for beginners.</p>",
            tags: ["Indoor Plants"]
        )

        let profile = ShopifyCatalogService.inferPlantProfile(from: product)

        XCTAssertNotNil(profile)
        XCTAssertEqual(profile?.id, "ficus-lyrata-fiddle-fig-medium")
        XCTAssertEqual(profile?.productPath, "/products/ficus-lyrata-fiddle-fig-medium")
        XCTAssertTrue(profile?.isBeginnerFriendly == true)
        XCTAssertEqual(profile?.lightEnvelope.preferredDirections, [.east, .south, .southeast, .southwest])
    }

    private func makeProduct(
        title: String,
        handle: String,
        bodyHTML: String,
        tags: [String]
    ) -> ShopifyProduct {
        ShopifyProduct(
            id: 1,
            title: title,
            handle: handle,
            bodyHTML: bodyHTML,
            tags: tags,
            image: nil,
            images: []
        )
    }
}
