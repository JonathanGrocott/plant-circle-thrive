import Foundation
import Observation
import Security

enum RootTab: String, Codable, Hashable {
    case advisor
    case places
    case manual
    case check
    case cart
    case report
    case settings
}

@Observable
final class AppState {
    private enum StorageKey {
        static let advisorContext = "plantcircle.advisor.context"
        static let advisorOnboardingComplete = "plantcircle.advisor.onboardingComplete"
        static let aiRecommendationsEnabled = "plantcircle.ai.enabled"
        static let aiModel = "plantcircle.ai.model"
        static let aiAPIKeyAccount = "openai_api_key"
        static let userMode = "plantcircle.user.mode"
        static let shoppingCart = "plantcircle.shopping.cart"
    }

    var mode: UserMode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: StorageKey.userMode)
        }
    }
    var selectedRootTab: RootTab = .advisor
    var advisorContext: SpotContext {
        didSet { persistAdvisorContext() }
    }
    var hasCompletedAdvisorOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedAdvisorOnboarding, forKey: StorageKey.advisorOnboardingComplete)
        }
    }
    var isAdvisorOnboardingPresented: Bool
    var isARSessionActive = false
    var latestSnapshot: SensorSnapshot?
    var latestARScanSummary: ARScanSummary?
    var latestARSnapshotImageData: Data?
    var latestSpotProfile: SpotProfile?
    var latestRecommendations: [RecommendationScore] = []
    var latestRecommendationsUsedAI = false
    var latestRecommendationsAIModel: String?
    var selectedPlant: PlantProfile?
    var cartItems: [ShoppingCartItem] {
        didSet { persistCart() }
    }
    var aiRecommendationsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(aiRecommendationsEnabled, forKey: StorageKey.aiRecommendationsEnabled)
            if !aiRecommendationsEnabled {
                latestRecommendationsUsedAI = false
                latestRecommendationsAIModel = nil
            }
        }
    }
    var openAIModel: String {
        didSet {
            let normalized = openAIModel.trimmingCharacters(in: .whitespacesAndNewlines)
            let valueToPersist = normalized.isEmpty ? "gpt-4o-mini" : normalized
            UserDefaults.standard.set(valueToPersist, forKey: StorageKey.aiModel)
        }
    }
    var openAIAPIKey: String {
        didSet {
            let trimmed = openAIAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                KeychainService.delete(account: StorageKey.aiAPIKeyAccount)
            } else {
                KeychainService.write(trimmed, account: StorageKey.aiAPIKeyAccount)
            }
        }
    }

    init() {
        let defaults = UserDefaults.standard
        let hasCompletedOnboarding = defaults.bool(forKey: StorageKey.advisorOnboardingComplete)

        if
            let data = defaults.data(forKey: StorageKey.advisorContext),
            let decoded = try? JSONDecoder().decode(SpotContext.self, from: data)
        {
            advisorContext = decoded
        } else {
            advisorContext = .default
        }

        hasCompletedAdvisorOnboarding = hasCompletedOnboarding
        isAdvisorOnboardingPresented = !hasCompletedOnboarding
        mode = defaults.string(forKey: StorageKey.userMode)
            .flatMap(UserMode.init(rawValue:))
            ?? .consumer
        aiRecommendationsEnabled = defaults.bool(forKey: StorageKey.aiRecommendationsEnabled)
        openAIModel = defaults.string(forKey: StorageKey.aiModel) ?? "gpt-4o-mini"
        openAIAPIKey = KeychainService.read(account: StorageKey.aiAPIKeyAccount) ?? ""
        if
            let data = defaults.data(forKey: StorageKey.shoppingCart),
            let decoded = try? JSONDecoder().decode([ShoppingCartItem].self, from: data)
        {
            cartItems = decoded
        } else {
            cartItems = []
        }
    }

    func completeAdvisorOnboarding() {
        hasCompletedAdvisorOnboarding = true
        isAdvisorOnboardingPresented = false
        isARSessionActive = true
    }

    func reopenAdvisorOnboarding() {
        isARSessionActive = false
        isAdvisorOnboardingPresented = true
    }

    func activateARSession() {
        isARSessionActive = true
    }

    func deactivateARSession() {
        isARSessionActive = false
    }

    var aiRecommendationSettings: AIRecommendationSettings {
        AIRecommendationSettings(
            enabled: aiRecommendationsEnabled,
            apiKey: openAIAPIKey.trimmingCharacters(in: .whitespacesAndNewlines),
            model: openAIModel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "gpt-4o-mini" : openAIModel.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var cartQuantity: Int {
        cartItems.reduce(0) { $0 + $1.quantity }
    }

    func addToCart(_ plant: PlantProfile, quantity: Int = 1) {
        let normalizedQuantity = max(1, quantity)
        if let index = cartItems.firstIndex(where: { $0.plant.id == plant.id }) {
            cartItems[index].plant = plant
            cartItems[index].quantity += normalizedQuantity
        } else {
            cartItems.append(ShoppingCartItem(plant: plant, quantity: normalizedQuantity))
        }
    }

    func cartQuantity(for plant: PlantProfile) -> Int {
        cartItems.first(where: { $0.plant.id == plant.id })?.quantity ?? 0
    }

    func updateCartQuantity(for itemID: ShoppingCartItem.ID, quantity: Int) {
        guard let index = cartItems.firstIndex(where: { $0.id == itemID }) else { return }
        if quantity <= 0 {
            cartItems.remove(at: index)
        } else {
            cartItems[index].quantity = quantity
        }
    }

    func removeCartItem(_ item: ShoppingCartItem) {
        cartItems.removeAll { $0.id == item.id }
    }

    func clearCart() {
        cartItems = []
    }

    private func persistAdvisorContext() {
        guard let encoded = try? JSONEncoder().encode(advisorContext) else { return }
        UserDefaults.standard.set(encoded, forKey: StorageKey.advisorContext)
    }

    private func persistCart() {
        guard let encoded = try? JSONEncoder().encode(cartItems) else { return }
        UserDefaults.standard.removeObject(forKey: StorageKey.shoppingCart)
        UserDefaults.standard.set(encoded, forKey: StorageKey.shoppingCart)
    }
}

enum UserMode: String, CaseIterable, Identifiable {
    case consumer
    case staff

    var id: String { rawValue }

    var title: String {
        switch self {
        case .consumer: "Consumer"
        case .staff: "Staff"
        }
    }
}

private enum KeychainService {
    private static let service = "com.plantcircle.advisor"

    static func read(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    static func write(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]

        let update: [String: Any] = [
            kSecValueData as String: data,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        var insert = query
        insert[kSecValueData as String] = data
        SecItemAdd(insert as CFDictionary, nil)
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
