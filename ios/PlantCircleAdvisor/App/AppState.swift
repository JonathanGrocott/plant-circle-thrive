import Foundation
import Observation

@Observable
final class AppState {
    var mode: UserMode = .consumer
    var latestSnapshot: SensorSnapshot?
    var latestARScanSummary: ARScanSummary?
    var latestSpotProfile: SpotProfile?
    var latestRecommendations: [RecommendationScore] = []
    var selectedPlant: PlantProfile?
    var apiBaseURL: URL = URL(string: "https://api.plantcircle.local")!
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
