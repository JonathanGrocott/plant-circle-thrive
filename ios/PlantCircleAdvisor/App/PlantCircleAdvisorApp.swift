import SwiftData
import SwiftUI

@main
struct PlantCircleAdvisorApp: App {
    var container: ModelContainer = {
        let schema = Schema([
            CachedPlant.self,
            StoredScan.self,
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create model container: \(error)")
        }
    }()

    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(appState)
                .modelContainer(container)
                .preferredColorScheme(.light)
        }
    }
}
