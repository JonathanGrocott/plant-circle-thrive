import Foundation

enum DeepLinkService {
    private static let baseStorefrontURL = URL(string: "https://plantcircle.com")!

    static func storefrontHomeURL() -> URL {
        url(for: "/")
    }

    static func storefrontProductURL(path: String) -> URL {
        url(for: path)
    }

    static func fallbackProductURL(path: String) -> URL {
        storefrontProductURL(path: path)
    }

    static func cartURL(items: [ShoppingCartItem]) -> URL? {
        let cartLines = items.compactMap { item -> String? in
            guard let variantID = item.variantID else { return nil }
            return "\(variantID):\(max(1, item.quantity))"
        }

        guard !cartLines.isEmpty, cartLines.count == items.count else { return nil }
        return url(for: "/cart/\(cartLines.joined(separator: ","))")
    }

    private static func url(for path: String) -> URL {
        guard var components = URLComponents(url: resolvedStorefrontURL(from: path), resolvingAgainstBaseURL: false)
            ?? URLComponents(url: baseStorefrontURL, resolvingAgainstBaseURL: false)
        else {
            return baseStorefrontURL
        }
        components.queryItems = [
            URLQueryItem(name: "utm_source", value: "plantcircle_advisor_ios"),
            URLQueryItem(name: "utm_medium", value: "app"),
            URLQueryItem(name: "utm_campaign", value: "indoor_advisor_v1")
        ]
        return components.url ?? baseStorefrontURL
    }

    private static func resolvedStorefrontURL(from path: String) -> URL {
        let trimmedPath = path.trimmingCharacters(in: .whitespacesAndNewlines)

        if
            let absoluteURL = URL(string: trimmedPath),
            let scheme = absoluteURL.scheme?.lowercased(),
            let host = absoluteURL.host?.lowercased(),
            (scheme == "http" || scheme == "https"),
            host.contains("plantcircle.com")
        {
            return absoluteURL
        }

        let normalizedPath = normalized(path: trimmedPath)
        if normalizedPath == "/" {
            return URL(string: "https://plantcircle.com/") ?? baseStorefrontURL
        }
        return baseStorefrontURL.appending(path: normalizedPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
    }

    private static func normalized(path: String) -> String {
        if path.isEmpty || path == "/" {
            return "/"
        }
        return path.hasPrefix("/") ? path : "/\(path)"
    }
}
