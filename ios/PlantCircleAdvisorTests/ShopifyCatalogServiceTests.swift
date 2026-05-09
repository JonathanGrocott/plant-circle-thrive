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
        XCTAssertEqual(profile?.preferredLightCategories, [.medium])
    }

    func testInferPlantProfileUsesDirectLightZoneFromProductText() {
        let product = makeProduct(
            title: "Sunny Cactus",
            handle: "sunny-cactus",
            bodyHTML: "<p>Loves direct sun and a sunny spot indoors.</p>",
            tags: ["Indoor Plants"]
        )

        let profile = ShopifyCatalogService.inferPlantProfile(from: product)

        XCTAssertEqual(profile?.preferredLightCategories, [.directLight])
    }

    func testInferPlantProfileCarriesCartVariantDetails() {
        let product = makeProduct(
            title: "Ficus Lyrata (Fiddle Fig) Medium",
            handle: "ficus-lyrata-fiddle-fig-medium",
            bodyHTML: "<p>Thrives in bright, indirect light and is perfect for beginners.</p>",
            tags: ["Indoor Plants"],
            variants: [
                ShopifyVariant(id: 123, title: "Default Title", available: true, price: "29.00")
            ]
        )

        let profile = ShopifyCatalogService.inferPlantProfile(from: product)

        XCTAssertEqual(profile?.productVariantID, "123")
        XCTAssertEqual(profile?.productPrice, "29.00")
        XCTAssertEqual(profile?.isProductAvailable, true)
    }

    private func makeProduct(
        title: String,
        handle: String,
        bodyHTML: String,
        tags: [String],
        variants: [ShopifyVariant] = []
    ) -> ShopifyProduct {
        ShopifyProduct(
            id: 1,
            title: title,
            handle: handle,
            bodyHTML: bodyHTML,
            tags: tags,
            image: nil,
            images: [],
            variants: variants
        )
    }
}
