import Foundation
import SwiftData

enum ShopifyCatalogService {
    private static let storefrontBaseURL = URL(string: "https://plantcircle.com")!
    private static let pageSize = 100
    private static let maxPagesSafety = 60
    private static let brightDirectionDefaults: [WindowDirection] = [.east, .south, .southeast, .southwest]
    private static let mediumDirectionDefaults: [WindowDirection] = [.north, .east, .west, .northeast, .northwest]
    private static let lowDirectionDefaults: [WindowDirection] = [.north, .east, .west, .northwest]
    private static let excludedTitleTerms = [
        "bundle", "set", "duo", "trio", "soil", "potting soil", "soil mix",
        "pot", "cachepot", "planter", "watering can", "packaging", "moss mat",
        "capsules", "substrate", "bark", "fibre", "fiber", "balcony", "outdoor",
        "garden", "perennial", "tuber", "herb", "window box", "shears",
        "support pole", "plant saucer", "saucer", "mister", "sprayer",
        "grow light", "soltech", "fertilizer", "fertiliser"
    ]
    private static let indoorPlantTerms = [
        "monstera", "philodendron", "alocasia", "anthurium", "ficus", "pachira",
        "ctenanthe", "goeppertia", "calathea", "maranta", "epipremnum", "zamioculcas",
        "zz plant", "sansevieria", "dracaena", "tillandsia", "strelitzia", "beaucarnea",
        "aeschynanthus", "aglaonema", "scindapsus", "hoya", "syngonium", "begonia",
        "peperomia", "pilea", "rhipsalis", "ceropegia", "tradescantia", "spathiphyllum",
        "chlorophytum", "yucca", "fern", "indoor plant", "houseplant", "palm"
    ]

    @MainActor
    static func refreshCuratedCatalog(context: ModelContext) async {
        do {
            let storefrontProducts = try await fetchStorefrontProducts()
            let mergedPlants = buildCatalog(from: storefrontProducts, curatedSeeds: SeedCatalog.plants)
            try CatalogCacheService.upsert(plants: mergedPlants, context: context)
        } catch {
            // Keep the seeded offline catalog when the storefront is unreachable.
        }
    }

    static func buildCatalog(from storefrontProducts: [ShopifyProduct], curatedSeeds: [PlantProfile]) -> [PlantProfile] {
        let productByHandle = Dictionary(uniqueKeysWithValues: storefrontProducts.map { ($0.handle, $0) })
        let curatedHandles = Set(curatedSeeds.map(handle(for:)))

        let curatedProducts = curatedSeeds.map { merge(seed: $0, product: productByHandle[handle(for: $0)]) }
        let inferredProducts = storefrontProducts
            .filter(shouldInclude)
            .filter { !curatedHandles.contains($0.handle) }
            .compactMap(inferPlantProfile)

        return (curatedProducts + inferredProducts)
            .uniqued(by: \.id)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func fetchStorefrontProducts() async throws -> [ShopifyProduct] {
        var allProducts: [ShopifyProduct] = []
        var page = 1

        while page <= maxPagesSafety {
            let components = URLComponents(
                url: storefrontBaseURL.appending(path: "products.json"),
                resolvingAgainstBaseURL: false
            )

            var queryItems = components?.queryItems ?? []
            queryItems.append(URLQueryItem(name: "limit", value: String(pageSize)))
            queryItems.append(URLQueryItem(name: "page", value: String(page)))

            var pageComponents = components
            pageComponents?.queryItems = queryItems

            guard let url = pageComponents?.url else { break }

            let (data, response) = try await URLSession.shared.data(from: url)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else { break }

            let payload = try JSONDecoder().decode(ShopifyProductsPayload.self, from: data)
            if payload.products.isEmpty {
                break
            }

            allProducts.append(contentsOf: payload.products)

            if payload.products.count < pageSize {
                break
            }

            page += 1
        }

        return allProducts
    }

    static func shouldInclude(_ product: ShopifyProduct) -> Bool {
        let haystack = searchableText(for: product)
        let exclusionHaystack = ([product.title, product.handle] + product.tags)
            .joined(separator: " ")
            .lowercased()

        guard indoorPlantTerms.contains(where: haystack.contains) else {
            return false
        }

        guard !excludedTitleTerms.contains(where: exclusionHaystack.contains) else {
            return false
        }

        return true
    }

    static func inferPlantProfile(from product: ShopifyProduct) -> PlantProfile? {
        guard shouldInclude(product) else { return nil }

        let searchable = searchableText(for: product)
        let plainText = htmlToPlainText(product.bodyHTML)
        let bodySummary = summaryText(fromHTML: product.bodyHTML) ?? product.title
        let lightEnvelope = inferLightEnvelope(for: searchable)
        let scientificName = inferScientificName(for: product) ?? product.title
        let shortDescription = bodySummary.isEmpty ? product.title : bodySummary
        let careProfile = inferCareProfile(
            searchableText: searchable,
            plainText: plainText
        )

        return PlantProfile(
            id: product.handle,
            name: product.title,
            scientificName: scientificName,
            shortDescription: shortDescription,
            lightEnvelope: lightEnvelope,
            preferredLightCategories: inferPreferredLightCategories(for: searchable, envelope: lightEnvelope),
            isBeginnerFriendly: inferBeginnerFriendly(for: searchable),
            isPetSafe: inferPetSafety(for: searchable),
            productID: String(product.id),
            productPath: "/products/\(product.handle)",
            productImageURL: product.primaryImageURL,
            productVariantID: product.cartVariant?.idString,
            productPrice: product.cartVariant?.price,
            isProductAvailable: product.cartVariant?.available,
            careProfile: careProfile
        )
    }

    static func inferLightEnvelope(for text: String) -> LightEnvelope {
        let normalized = text.lowercased()

        if normalized.contains("low light") || normalized.contains("shade") || normalized.contains("dark corner") {
            return LightEnvelope(
                minLux: 250,
                maxLux: 1800,
                preferredDirections: lowDirectionDefaults,
                tolerancePercent: 0.35
            )
        }

        if normalized.contains("medium indirect") || normalized.contains("filtered light") || normalized.contains("bright to medium") {
            return LightEnvelope(
                minLux: 700,
                maxLux: 2400,
                preferredDirections: mediumDirectionDefaults,
                tolerancePercent: 0.24
            )
        }

        if normalized.contains("bright indirect") || normalized.contains("indirect light") || normalized.contains("avoid direct sunlight") {
            return LightEnvelope(
                minLux: 1100,
                maxLux: 4200,
                preferredDirections: brightDirectionDefaults,
                tolerancePercent: 0.22
            )
        }

        if normalized.contains("direct sun") || normalized.contains("full sun") || normalized.contains("sunny spot") {
            return LightEnvelope(
                minLux: 2200,
                maxLux: 6500,
                preferredDirections: [.south, .southeast, .southwest, .west],
                tolerancePercent: 0.18
            )
        }

        return LightEnvelope(
            minLux: 650,
            maxLux: 2600,
            preferredDirections: mediumDirectionDefaults,
            tolerancePercent: 0.28
        )
    }

    static func inferPreferredLightCategories(for text: String, envelope: LightEnvelope) -> [LightCategory] {
        let normalized = text.lowercased()

        if normalized.contains("direct sun") || normalized.contains("full sun") || normalized.contains("sunny spot") {
            return [.directLight]
        }

        if normalized.contains("low light") || normalized.contains("shade") || normalized.contains("dark corner") {
            return normalized.contains("medium") ? [.low, .medium] : [.low]
        }

        if normalized.contains("medium indirect") || normalized.contains("filtered light") || normalized.contains("bright to medium") {
            return [.medium]
        }

        if normalized.contains("bright indirect") || normalized.contains("indirect light") || normalized.contains("avoid direct sunlight") {
            return [.medium]
        }

        return PlantProfile.inferPreferredLightCategories(from: envelope)
    }

    private static func merge(seed: PlantProfile, product: ShopifyProduct?) -> PlantProfile {
        guard let product else { return seed }

        let bodySummary = summaryText(fromHTML: product.bodyHTML) ?? seed.shortDescription

        return PlantProfile(
            id: seed.id,
            name: seed.name,
            scientificName: seed.scientificName,
            shortDescription: bodySummary,
            lightEnvelope: seed.lightEnvelope,
            preferredLightCategories: seed.preferredLightCategories,
            isBeginnerFriendly: seed.isBeginnerFriendly,
            isPetSafe: seed.isPetSafe,
            productID: String(product.id),
            productPath: "/products/\(product.handle)",
            productImageURL: product.primaryImageURL,
            productVariantID: product.cartVariant?.idString,
            productPrice: product.cartVariant?.price,
            isProductAvailable: product.cartVariant?.available,
            careProfile: inferCareProfile(
                searchableText: searchableText(for: product),
                plainText: htmlToPlainText(product.bodyHTML)
            ) ?? seed.careProfile
        )
    }

    private static func inferCareProfile(searchableText: String, plainText: String) -> PlantCareProfile? {
        let careLevel = inferCareLevel(for: searchableText)
        let watering = inferWateringIntervalDays(from: searchableText, plainText: plainText)
        let humidity = inferHumidityRange(from: searchableText, plainText: plainText)
        let temperature = inferTemperatureRangeCelsius(from: searchableText, plainText: plainText)
        let notes = inferCareNotes(from: searchableText, plainText: plainText)

        let signalCount = [
            watering != nil,
            humidity != nil,
            temperature != nil,
            !notes.isEmpty,
        ].filter { $0 }.count

        guard signalCount > 0 || careLevel != .moderate else {
            return nil
        }

        let confidence = min(0.95, 0.35 + (Double(signalCount) * 0.18) + (careLevel == .moderate ? 0 : 0.12))
        return PlantCareProfile(
            careLevel: careLevel,
            wateringIntervalDaysMin: watering?.0,
            wateringIntervalDaysMax: watering?.1,
            humidityPercentMin: humidity?.0,
            humidityPercentMax: humidity?.1,
            temperatureCelsiusMin: temperature?.0,
            temperatureCelsiusMax: temperature?.1,
            careNotes: notes,
            extractionConfidence: confidence
        )
    }

    private static func inferCareLevel(for text: String) -> CareLevel {
        let advancedTerms = [
            "advanced", "experienced grower", "expert", "challenging", "finicky", "high maintenance", "difficult"
        ]
        if advancedTerms.contains(where: text.contains) {
            return .advanced
        }

        let easyTerms = [
            "beginner", "easy care", "easy-care", "low maintenance", "low-maintenance",
            "resilient", "minimal care", "easy to care", "easy to maintain", "minimal water needs"
        ]
        if easyTerms.contains(where: text.contains) {
            return .easy
        }

        return .moderate
    }

    private static func inferWateringIntervalDays(from searchableText: String, plainText: String) -> (Double, Double)? {
        let lower = searchableText.lowercased()
        if lower.contains("every week") || lower.contains("once a week") || lower.contains("weekly") {
            return (7, 7)
        }
        if lower.contains("every two weeks") || lower.contains("biweekly") {
            return (14, 14)
        }
        if lower.contains("keep soil moist") || lower.contains("consistently moist") {
            return (3, 5)
        }
        if lower.contains("moderate watering") || lower.contains("water moderately") {
            return (7, 10)
        }
        if lower.contains("minimal water needs") || lower.contains("low water needs") || lower.contains("water sparingly") {
            return (12, 18)
        }
        if lower.contains("let the soil dry out") || lower.contains("allow soil to dry") {
            return (10, 14)
        }
        if lower.contains("dry out between waterings") || lower.contains("dry between waterings") {
            return (7, 12)
        }
        if lower.contains("water when the top") && lower.contains("dry") {
            return (7, 10)
        }
        if lower.contains("water deeply when the top") && lower.contains("dry") {
            return (7, 12)
        }

        let patterns = [
            #"(?:water|soak|mist)(?:ing)?(?:\s+\w+){0,6}\s+every\s+(\d{1,2})\s*(?:-|to|–)\s*(\d{1,2})\s*(day|days|week|weeks)"#,
            #"(?:water|soak|mist)(?:ing)?(?:\s+\w+){0,6}\s+every\s+(\d{1,2})\s*(day|days|week|weeks)"#,
            #"water(?:ing)?(?:\s+\w+){0,5}\s+every\s+(\d{1,2})\s*(?:-|to|–)\s*(\d{1,2})\s*(day|days|week|weeks)"#,
            #"water(?:ing)?(?:\s+\w+){0,5}\s+every\s+(\d{1,2})\s*(day|days|week|weeks)"#,
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let nsRange = NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)
            guard let match = regex.firstMatch(in: plainText, options: [], range: nsRange) else { continue }

            if match.numberOfRanges >= 4,
               let minRange = Range(match.range(at: 1), in: plainText),
               let maxRange = Range(match.range(at: 2), in: plainText),
               let unitRange = Range(match.range(at: 3), in: plainText),
               let minVal = Double(plainText[minRange]),
               let maxVal = Double(plainText[maxRange])
            {
                let unit = plainText[unitRange].lowercased()
                let multiplier = unit.hasPrefix("week") ? 7.0 : 1.0
                return (minVal * multiplier, maxVal * multiplier)
            }

            if match.numberOfRanges >= 3,
               let singleRange = Range(match.range(at: 1), in: plainText),
               let unitRange = Range(match.range(at: 2), in: plainText),
               let singleVal = Double(plainText[singleRange])
            {
                let unit = plainText[unitRange].lowercased()
                let multiplier = unit.hasPrefix("week") ? 7.0 : 1.0
                return (singleVal * multiplier, singleVal * multiplier)
            }
        }

        return nil
    }

    private static func inferHumidityRange(from searchableText: String, plainText: String) -> (Double, Double)? {
        let lower = searchableText.lowercased()
        if lower.contains("high humidity") || lower.contains("loves humidity") {
            return (60, 80)
        }
        if lower.contains("moderate to high humidity") {
            return (45, 75)
        }
        if lower.contains("moderate humidity") {
            return (40, 60)
        }
        if lower.contains("higher humidity helps") || lower.contains("extra humidity") {
            return (50, 75)
        }
        if lower.contains("prefers humidity")
            || lower.contains("preference for humidity")
            || lower.contains("thrives in humidity")
            || lower.contains("humid environment")
        {
            return (50, 75)
        }
        if lower.contains("average room humidity") || lower.contains("normal room humidity") {
            return (35, 55)
        }

        guard let regex = try? NSRegularExpression(pattern: #"(\d{2})\s*(?:-|to|–)\s*(\d{2})\s*%"#, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)
        let matches = regex.matches(in: plainText, options: [], range: nsRange)

        for match in matches {
            guard
                let minRange = Range(match.range(at: 1), in: plainText),
                let maxRange = Range(match.range(at: 2), in: plainText),
                let minVal = Double(plainText[minRange]),
                let maxVal = Double(plainText[maxRange])
            else {
                continue
            }

            let contextRangeStart = max(0, match.range.location - 28)
            let contextLength = min(56, plainText.utf16.count - contextRangeStart)
            let contextRange = NSRange(location: contextRangeStart, length: contextLength)
            let context = (plainText as NSString).substring(with: contextRange).lowercased()
            if context.contains("humidity") || context.contains("rh") {
                return (minVal, maxVal)
            }
        }

        return nil
    }

    private static func inferTemperatureRangeCelsius(from searchableText: String, plainText: String) -> (Double, Double)? {
        let lower = searchableText.lowercased()
        if lower.contains("room temperature") {
            return (18, 26)
        }
        if
            let aboveRegex = try? NSRegularExpression(pattern: #"(?:above|over)\s+(\d{1,2})\s*°?\s*c"#, options: [.caseInsensitive]),
            let match = aboveRegex.firstMatch(in: plainText, options: [], range: NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)),
            let minRange = Range(match.range(at: 1), in: plainText),
            let minVal = Double(plainText[minRange])
        {
            return (minVal, minVal + 10)
        }
        if
            let aboveFRegex = try? NSRegularExpression(pattern: #"(?:above|over)\s+(\d{2,3})\s*°?\s*f"#, options: [.caseInsensitive]),
            let match = aboveFRegex.firstMatch(in: plainText, options: [], range: NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)),
            let minRange = Range(match.range(at: 1), in: plainText),
            let minF = Double(plainText[minRange])
        {
            let minC = (minF - 32) * (5.0 / 9.0)
            return (round(minC * 10) / 10, round((minC + 10) * 10) / 10)
        }

        let cRegex = try? NSRegularExpression(pattern: #"(\d{1,2})\s*(?:-|to|–)\s*(\d{1,2})\s*°?\s*c"#, options: [.caseInsensitive])
        if
            let regex = cRegex,
            let match = regex.firstMatch(in: plainText, options: [], range: NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)),
            let minRange = Range(match.range(at: 1), in: plainText),
            let maxRange = Range(match.range(at: 2), in: plainText),
            let minVal = Double(plainText[minRange]),
            let maxVal = Double(plainText[maxRange])
        {
            return (minVal, maxVal)
        }

        let fRegex = try? NSRegularExpression(pattern: #"(\d{2,3})\s*(?:-|to|–)\s*(\d{2,3})\s*°?\s*f"#, options: [.caseInsensitive])
        if
            let regex = fRegex,
            let match = regex.firstMatch(in: plainText, options: [], range: NSRange(plainText.startIndex..<plainText.endIndex, in: plainText)),
            let minRange = Range(match.range(at: 1), in: plainText),
            let maxRange = Range(match.range(at: 2), in: plainText),
            let minF = Double(plainText[minRange]),
            let maxF = Double(plainText[maxRange])
        {
            let minC = (minF - 32) * (5.0 / 9.0)
            let maxC = (maxF - 32) * (5.0 / 9.0)
            return (round(minC * 10) / 10, round(maxC * 10) / 10)
        }

        return nil
    }

    private static func inferCareNotes(from searchableText: String, plainText: String) -> [String] {
        var notes: [String] = []
        let heuristics: [(String, String)] = [
            ("avoid direct sunlight", "Prefers bright, indirect light and should avoid harsh direct sun."),
            ("let the soil dry", "Allow the top layer of soil to dry between waterings."),
            ("toxic", "Potentially toxic to pets if ingested."),
            ("pet-safe", "Generally considered pet-safe."),
            ("high humidity", "Benefits from elevated humidity."),
            ("well-draining", "Use well-draining potting mix to avoid root rot."),
        ]

        for (needle, note) in heuristics where searchableText.contains(needle) {
            notes.append(note)
        }

        let firstSentence = plainText
            .split(separator: ".")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty && $0.count > 30 && $0.count < 220 })
        if let firstSentence {
            notes.append(firstSentence)
        }

        return Array(Set(notes)).prefix(3).map { $0 }
    }

    private static func handle(for seed: PlantProfile) -> String {
        seed.productPath
            .replacingOccurrences(of: "/products/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private static func summaryText(fromHTML html: String) -> String? {
        guard let data = html.data(using: .utf8) else { return nil }

        let attributedString = try? NSAttributedString(
            data: data,
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ],
            documentAttributes: nil
        )

        let plainText = attributedString?.string
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })

        return plainText?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func inferBeginnerFriendly(for text: String) -> Bool {
        let normalized = text.lowercased()
        return [
            "beginner", "easy-care", "easy care", "low-maintenance",
            "low maintenance", "perfect for beginners", "resilient", "adaptable"
        ].contains(where: normalized.contains)
    }

    private static func inferPetSafety(for text: String) -> Bool {
        let normalized = text.lowercased()
        if normalized.contains("not pet-safe") || normalized.contains("not pet safe") || normalized.contains("toxic") {
            return false
        }
        return normalized.contains("pet-safe") || normalized.contains("pet safe") || normalized.contains("non-toxic")
    }

    private static func inferScientificName(for product: ShopifyProduct) -> String? {
        let normalizedBody = htmlToPlainText(product.bodyHTML)
        let patterns = ["Botanical Name:", "Latin name:", "Scientific name:"]

        for pattern in patterns {
            if let value = value(after: pattern, in: normalizedBody) {
                return value
            }
        }

        return scientificCandidate(in: product.title)
    }

    private static func htmlToPlainText(_ html: String) -> String {
        guard let data = html.data(using: .utf8) else { return html }

        let attributedString = try? NSAttributedString(
            data: data,
            options: [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue,
            ],
            documentAttributes: nil
        )

        return attributedString?.string ?? html
    }

    private static func value(after label: String, in text: String) -> String? {
        guard let range = text.range(of: label, options: .caseInsensitive) else { return nil }
        let remainder = text[range.upperBound...]
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let line = remainder.split(whereSeparator: \.isNewline).first?.trimmingCharacters(in: .whitespacesAndNewlines)
        return line?.split(separator: "•").first?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func scientificCandidate(in title: String) -> String? {
        let cleaned = title
            .replacingOccurrences(of: " by Plant Circle", with: "", options: .caseInsensitive)
            .split(separator: "–")
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return cleaned
    }

    private static func searchableText(for product: ShopifyProduct) -> String {
        ([product.title, product.handle, product.bodyHTML] + product.tags)
            .joined(separator: " ")
            .lowercased()
    }
}

private struct ShopifyProductsPayload: Decodable {
    let products: [ShopifyProduct]
}

struct ShopifyProduct: Decodable {
    let id: Int64
    let title: String
    let handle: String
    let bodyHTML: String
    let tags: [String]
    let image: ShopifyImage?
    let images: [ShopifyImage]
    let variants: [ShopifyVariant]

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case handle
        case bodyHTML = "body_html"
        case tags
        case image
        case images
        case variants
    }

    init(
        id: Int64,
        title: String,
        handle: String,
        bodyHTML: String,
        tags: [String],
        image: ShopifyImage?,
        images: [ShopifyImage],
        variants: [ShopifyVariant] = []
    ) {
        self.id = id
        self.title = title
        self.handle = handle
        self.bodyHTML = bodyHTML
        self.tags = tags
        self.image = image
        self.images = images
        self.variants = variants
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int64.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        handle = try container.decode(String.self, forKey: .handle)
        bodyHTML = try container.decode(String.self, forKey: .bodyHTML)
        image = try container.decodeIfPresent(ShopifyImage.self, forKey: .image)
        images = try container.decodeIfPresent([ShopifyImage].self, forKey: .images) ?? []
        variants = try container.decodeIfPresent([ShopifyVariant].self, forKey: .variants) ?? []

        if let arrayTags = try? container.decode([String].self, forKey: .tags) {
            tags = arrayTags
        } else if let stringTags = try? container.decode(String.self, forKey: .tags) {
            tags = stringTags
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        } else {
            tags = []
        }
    }

    var primaryImageURL: String? {
        image?.sourceURL ?? images.first?.sourceURL
    }

    var cartVariant: ShopifyVariant? {
        variants.first(where: \.available) ?? variants.first
    }
}

struct ShopifyVariant: Decodable, Hashable {
    let id: Int64
    let title: String
    let available: Bool
    let price: String

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case available
        case price
    }

    var idString: String {
        String(id)
    }
}

struct ShopifyImage: Decodable {
    let sourceURL: String

    enum CodingKeys: String, CodingKey {
        case sourceURL = "src"
    }

    init(sourceURL: String) {
        self.sourceURL = sourceURL
    }
}

private extension Array {
    func uniqued<Key: Hashable>(by keyPath: KeyPath<Element, Key>) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert($0[keyPath: keyPath]).inserted }
    }
}
