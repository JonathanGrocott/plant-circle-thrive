import SwiftUI

struct StaffReportView: View {
    @Environment(AppState.self) private var appState

    let apiClient: APIClient

    @State private var customerName = ""
    @State private var customerEmail = ""
    @State private var staffName = ""
    @State private var notes = ""
    @State private var shareURL: URL?
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section {
                PlantCircleHeroCard(
                    title: "Share Recommendation Report",
                    subtitle: "Generate a branded Plant Circle summary from the latest scan session.",
                    symbol: "square.and.arrow.up.circle"
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(Visibility.hidden)
                .listRowBackground(Color.clear)
            }

            Section("Client") {
                TextField("Customer Name", text: $customerName)
                    .plantCircleField()
                TextField("Customer Email", text: $customerEmail)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .plantCircleField()
                TextField("Staff Name", text: $staffName)
                    .plantCircleField()
            }

            Section("Notes") {
                TextField("Placement notes", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                    .plantCircleField()
            }

            Section("Share") {
                Button("Create Recommendation Report") {
                    Task {
                        await createReport()
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(appState.latestSnapshot == nil || customerName.isEmpty || customerEmail.isEmpty)

                if let shareURL {
                    ShareLink("Share Report", item: shareURL)
                        .buttonStyle(PlantCircleSecondaryButtonStyle())
                }

                if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Staff Report")
    }

    @MainActor
    private func createReport() async {
        guard let snapshot = appState.latestSnapshot else {
            statusMessage = "Run a spot scan before generating a report."
            return
        }

        let payload = ReportPayload(
            customerName: customerName,
            customerEmail: customerEmail,
            staffName: staffName,
            notes: notes,
            snapshot: snapshot,
            topRecommendations: appState.latestRecommendations.map { $0.plant.id }
        )

        do {
            shareURL = try await apiClient.createReport(baseURL: appState.apiBaseURL, payload: payload)
            statusMessage = "Report generated successfully."
        } catch {
            // Fallback when API is offline: produce deterministic share link in app.
            shareURL = URL(string: "https://plantcircle.com/pages/indoor-advisor-report?customer=\(customerName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "guest")")
            statusMessage = "API unavailable. Created fallback share link."
        }
    }
}
