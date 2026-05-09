import SwiftUI

struct RootTabView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.modelContext) private var modelContext

    private let sensorService = SensorFusionService()
    private let recommendationEngine = RecommendationEngine()

    var body: some View {
        @Bindable var bindableAppState = appState

        TabView(selection: $bindableAppState.selectedRootTab) {
            NavigationStack {
                ARPlacementView(sensorService: sensorService, recommendationEngine: recommendationEngine)
            }
            .tag(RootTab.advisor)
            .tabItem {
                Label("Advisor", systemImage: "camera.viewfinder")
            }

            NavigationStack {
                PlacementGuidanceView()
            }
            .tag(RootTab.places)
            .tabItem {
                Label("Places", systemImage: "mappin.and.ellipse")
            }

            NavigationStack {
                ScanSpotView(sensorService: sensorService, recommendationEngine: recommendationEngine)
            }
            .tag(RootTab.manual)
            .tabItem {
                Label("Manual", systemImage: "dot.radiowaves.left.and.right")
            }

            NavigationStack {
                PlantCheckView(recommendationEngine: recommendationEngine)
            }
            .tag(RootTab.check)
            .tabItem {
                Label("Check", systemImage: "leaf.arrow.triangle.circlepath")
            }

            NavigationStack {
                ShoppingCartView()
            }
            .tag(RootTab.cart)
            .tabItem {
                Label("Cart", systemImage: appState.cartQuantity > 0 ? "cart.fill" : "cart")
            }
            .badge(appState.cartQuantity)

            NavigationStack {
                StaffReportView()
            }
            .tag(RootTab.report)
            .tabItem {
                Label("Report", systemImage: "square.and.arrow.up")
            }

            NavigationStack {
                SettingsView()
            }
            .tag(RootTab.settings)
            .tabItem {
                Label("Settings", systemImage: "gearshape.2")
            }
        }
        .background(PlantCircleTheme.backgroundGradient.ignoresSafeArea())
        .tint(PlantCircleTheme.brand)
        .toolbarBackground(PlantCircleTheme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(PlantCircleTheme.surface, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .fullScreenCover(
            isPresented: Binding(
                get: { appState.isAdvisorOnboardingPresented },
                set: { appState.isAdvisorOnboardingPresented = $0 }
            )
        ) {
            AdvisorOnboardingView(sensorService: sensorService) {
                appState.selectedRootTab = .advisor
            }
        }
        .task {
            do {
                try CatalogCacheService.ensureSeedData(context: modelContext)
            } catch {
                // Keep the app usable with the in-memory seed models if local persistence fails.
            }

            await ShopifyCatalogService.refreshCuratedCatalog(context: modelContext)
        }
    }
}
