import Foundation

struct APIClient {
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    func fetchCatalog(baseURL: URL, since: String? = nil) async throws -> [PlantProfile] {
        var components = URLComponents(url: baseURL.appending(path: "/v1/catalog/plants"), resolvingAgainstBaseURL: false)
        if let since {
            components?.queryItems = [URLQueryItem(name: "since", value: since)]
        }

        guard let url = components?.url else {
            throw APIClientError.invalidURL
        }

        let (data, response) = try await URLSession.shared.data(from: url)
        try validate(response: response)

        let payload = try decoder.decode(CatalogResponse.self, from: data)
        return payload.plants
    }

    func createReport(baseURL: URL, payload: ReportPayload) async throws -> URL {
        let url = baseURL.appending(path: "/v1/reports")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try encoder.encode(payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        try validate(response: response)

        let report = try decoder.decode(ReportResponse.self, from: data)
        guard let reportURL = URL(string: report.shareUrl) else {
            throw APIClientError.invalidResponse
        }
        return reportURL
    }

    func deepLinkForProduct(baseURL: URL, productID: String) async throws -> URL {
        let url = baseURL.appending(path: "/v1/products/\(productID)/deeplink")
        let (data, response) = try await URLSession.shared.data(from: url)
        try validate(response: response)

        let deeplink = try decoder.decode(DeepLinkResponse.self, from: data)
        guard let link = URL(string: deeplink.url) else {
            throw APIClientError.invalidResponse
        }
        return link
    }

    private func validate(response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw APIClientError.server(httpResponse.statusCode)
        }
    }
}

private struct CatalogResponse: Decodable {
    let plants: [PlantProfile]
}

private struct ReportResponse: Decodable {
    let reportId: String
    let shareUrl: String
}

private struct DeepLinkResponse: Decodable {
    let productId: String
    let url: String
}

enum APIClientError: Error {
    case invalidURL
    case invalidResponse
    case server(Int)
}
