import SwiftUI

struct RootTabView: View {
    private let apiClient = APIClient()
    private let sensorService = SensorFusionService()
    private let recommendationEngine = RecommendationEngine()

    var body: some View {
        TabView {
            NavigationStack {
                ARPlacementView(sensorService: sensorService, recommendationEngine: recommendationEngine)
            }
            .tabItem {
                Label("Advisor", systemImage: "camera.viewfinder")
            }

            NavigationStack {
                ScanSpotView(sensorService: sensorService, recommendationEngine: recommendationEngine)
            }
            .tabItem {
                Label("Manual", systemImage: "dot.radiowaves.left.and.right")
            }

            NavigationStack {
                PlantCheckView(recommendationEngine: recommendationEngine)
            }
            .tabItem {
                Label("Check", systemImage: "leaf.arrow.triangle.circlepath")
            }

            NavigationStack {
                StaffReportView(apiClient: apiClient)
            }
            .tabItem {
                Label("Report", systemImage: "square.and.arrow.up")
            }

            NavigationStack {
                SettingsView(apiClient: apiClient)
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape.2")
            }
        }
        .background(PlantCircleTheme.backgroundGradient.ignoresSafeArea())
        .tint(PlantCircleTheme.brand)
        .toolbarBackground(PlantCircleTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}
