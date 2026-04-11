import Foundation

enum DeepLinkService {
    static func fallbackProductURL(path: String) -> URL {
        var components = URLComponents(string: "https://plantcircle.com\(path)")!
        components.queryItems = [
            URLQueryItem(name: "utm_source", value: "plantcircle_advisor_ios"),
            URLQueryItem(name: "utm_medium", value: "app"),
            URLQueryItem(name: "utm_campaign", value: "indoor_advisor_v1")
        ]
        return components.url ?? URL(string: "https://plantcircle.com")!
    }
}
