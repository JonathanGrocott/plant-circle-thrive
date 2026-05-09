import XCTest
@testable import PlantCircleAdvisor

final class DeepLinkServiceTests: XCTestCase {
    func testStorefrontHomeURLAddsCampaignParams() {
        let url = DeepLinkService.storefrontHomeURL()

        XCTAssertEqual(url.host, "plantcircle.com")
        XCTAssertEqual(url.path, "/")

        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_source", value: "plantcircle_advisor_ios")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_medium", value: "app")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_campaign", value: "indoor_advisor_v1")))
    }

    func testStorefrontProductURLNormalizesPathAndAddsCampaignParams() {
        let url = DeepLinkService.storefrontProductURL(path: "products/epipremnum-aureum-medium")

        XCTAssertEqual(url.host, "plantcircle.com")
        XCTAssertEqual(url.path, "/products/epipremnum-aureum-medium")

        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_source", value: "plantcircle_advisor_ios")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_medium", value: "app")))
        XCTAssertTrue(queryItems.contains(URLQueryItem(name: "utm_campaign", value: "indoor_advisor_v1")))
    }

    func testCartURLUsesVariantIDsAndQuantities() {
        let items = [
            ShoppingCartItem(
                plant: makePlant(id: "ficus", variantID: "123"),
                quantity: 2
            ),
            ShoppingCartItem(
                plant: makePlant(id: "pothos", variantID: "456"),
                quantity: 1
            )
        ]

        let url = DeepLinkService.cartURL(items: items)

        XCTAssertEqual(url?.host, "plantcircle.com")
        XCTAssertEqual(url?.path, "/cart/123:2,456:1")
    }

    func testCartURLRequiresEveryItemToHaveVariantID() {
        let items = [
            ShoppingCartItem(plant: makePlant(id: "ficus", variantID: "123"), quantity: 1),
            ShoppingCartItem(plant: makePlant(id: "mystery", variantID: nil), quantity: 1)
        ]

        XCTAssertNil(DeepLinkService.cartURL(items: items))
    }

    private func makePlant(id: String, variantID: String?) -> PlantProfile {
        PlantProfile(
            id: id,
            name: id.capitalized,
            scientificName: id.capitalized,
            shortDescription: "Bright indirect light.",
            lightEnvelope: LightEnvelope(
                minLux: 700,
                maxLux: 2400,
                preferredDirections: [.east],
                tolerancePercent: 0.25
            ),
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: id,
            productPath: "/products/\(id)",
            productImageURL: nil,
            productVariantID: variantID,
            productPrice: "29.00",
            isProductAvailable: true
        )
    }
}
