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
}
