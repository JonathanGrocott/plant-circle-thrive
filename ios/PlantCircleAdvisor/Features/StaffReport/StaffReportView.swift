import MessageUI
import SwiftUI

struct StaffReportView: View {
    @Environment(AppState.self) private var appState

    @State private var customerName = ""
    @State private var customerEmail = ""
    @State private var staffName = ""
    @State private var notes = ""
    @State private var statusMessage: String?
    @State private var mailDraft: ReportMailDraft?
    @State private var isMailUnavailableAlertPresented = false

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
                Button {
                    composeReportEmail()
                } label: {
                    Label("Compose Email Report", systemImage: "envelope.fill")
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
                .disabled(!canSendReport)

                if let statusMessage {
                    Text(statusMessage)
                        .foregroundStyle(PlantCircleTheme.secondaryText)
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Staff Report")
        .sheet(item: $mailDraft) { draft in
            ReportMailComposeView(draft: draft) { result in
                handleMailResult(result)
            }
        }
        .alert("Mail Is Not Set Up", isPresented: $isMailUnavailableAlertPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Set up an email account in Apple Mail on this iPhone, then try again.")
        }
    }

    @MainActor
    private func composeReportEmail() {
        guard let snapshot = appState.latestSnapshot else {
            statusMessage = "Run a spot scan before generating a report."
            return
        }

        guard canSendReport else {
            statusMessage = "Enter a customer name, valid email, and staff name."
            return
        }

        guard MFMailComposeViewController.canSendMail() else {
            statusMessage = "Mail is not set up on this iPhone. Add your Gmail account to Apple Mail to send the report."
            isMailUnavailableAlertPresented = true
            return
        }

        mailDraft = ReportMailDraft(
            to: customerEmail.trimmed,
            subject: "Your Plant Circle recommendation report",
            bodyHTML: makeReportHTML(snapshot: snapshot)
        )
        statusMessage = "Review the email, then tap Send."
    }

    private var canSendReport: Bool {
        appState.latestSnapshot != nil
            && !customerName.trimmed.isEmpty
            && !staffName.trimmed.isEmpty
            && customerEmail.trimmed.isValidEmailAddress
    }

    private func handleMailResult(_ result: Result<MFMailComposeResult, Error>) {
        switch result {
        case .success(.sent):
            statusMessage = "Report sent to \(customerEmail.trimmed)."
        case .success(.saved):
            statusMessage = "Report saved as a draft."
        case .success(.cancelled):
            statusMessage = "Email was cancelled."
        case .success(.failed):
            statusMessage = "Mail could not send the report."
        case .failure(let error):
            statusMessage = "Mail could not send the report. \(error.localizedDescription)"
        @unknown default:
            statusMessage = "Mail composer closed."
        }
    }

    private func makeReportHTML(snapshot: SensorSnapshot) -> String {
        let recommendationItems = appState.latestRecommendations.isEmpty
            ? "<li>No recommendations were included.</li>"
            : appState.latestRecommendations.map(recommendationHTML).joined()
        let scanDetails = makeScanDetailsHTML(snapshot: snapshot)
        let notesHTML = notes.trimmed.isEmpty ? "" : """
            <h2 style="font-size:18px;margin-top:22px;">Staff notes</h2>
            <p>\(notes.trimmed.escapedHTML)</p>
            """

        return """
        <div style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;color:#191415;line-height:1.45;">
          <h1 style="color:#649084;font-size:24px;margin-bottom:8px;">Your Plant Circle report is ready</h1>
          <p>Hi \(customerName.trimmed.escapedHTML),</p>
          <p>\(staffName.trimmed.escapedHTML) created this indoor plant recommendation report from your latest scan.</p>
          \(scanDetails)
          <h2 style="font-size:18px;margin-top:22px;">Suggested plants</h2>
          <ol style="padding-left:22px;">\(recommendationItems)</ol>
          \(notesHTML)
          <p style="font-size:13px;color:#4a4f4d;margin-top:24px;">Plant Circle recommendations are guidance for indoor placement and care, not a guarantee of plant performance.</p>
        </div>
        """
    }

    private func makeScanDetailsHTML(snapshot: SensorSnapshot) -> String {
        let light = "\(Int(snapshot.estimatedLux.rounded())) lux"
        let confidence = "\(Int((snapshot.lightConfidence * 100).rounded()))%"
        let direction = appState.latestSpotProfile?.context.windowDirection.title ?? appState.advisorContext.windowDirection.title
        let room = appState.latestSpotProfile?.context.roomType.title ?? appState.advisorContext.roomType.title
        let scannedAt = snapshot.timestamp.formatted(date: .abbreviated, time: .shortened)

        return """
        <h2 style="font-size:18px;margin-top:22px;">Scan summary</h2>
        <ul style="padding-left:20px;">
          <li>Room: \(room.escapedHTML)</li>
          <li>Window direction: \(direction.escapedHTML)</li>
          <li>Estimated light: \(light.escapedHTML)</li>
          <li>Confidence: \(confidence.escapedHTML)</li>
          <li>Scanned: \(scannedAt.escapedHTML)</li>
        </ul>
        """
    }

    private func recommendationHTML(_ recommendation: RecommendationScore) -> String {
        let plant = recommendation.plant
        let score = Int((recommendation.score * 100).rounded())
        let reasons = recommendation.reasons.prefix(3).map { "<li>\($0.escapedHTML)</li>" }.joined()
        let productURL = productURL(for: plant)
        let link = productURL.map {
            "<p><a href=\"\($0.absoluteString.escapedHTML)\">View this plant</a></p>"
        } ?? ""
        let image = recommendationImageHTML(for: plant)

        return """
        <li style="margin-bottom:18px;">
          <table role="presentation" cellpadding="0" cellspacing="0" style="border-collapse:collapse;width:100%;">
            <tr>
              \(image)
              <td style="vertical-align:top;">
                <strong>\(plant.name.escapedHTML)</strong> <span style="color:#649084;">\(score)% match</span><br>
                <em>\(plant.scientificName.escapedHTML)</em>
                <p style="margin:8px 0;">\(plant.shortDescription.escapedHTML)</p>
                <ul style="padding-left:20px;margin:8px 0;">\(reasons)</ul>
                \(link)
              </td>
            </tr>
          </table>
        </li>
        """
    }

    private func recommendationImageHTML(for plant: PlantProfile) -> String {
        guard
            let imageURLString = plant.productImageURL?.trimmed,
            !imageURLString.isEmpty,
            URL(string: imageURLString) != nil
        else {
            return ""
        }

        return """
        <td style="vertical-align:top;width:84px;padding-right:12px;">
          <img src="\(imageURLString.escapedHTML)" alt="\(plant.name.escapedHTML)" width="72" height="72" style="display:block;width:72px;height:72px;object-fit:cover;border-radius:10px;border:1px solid #e7e5dc;">
        </td>
        """
    }

    private func productURL(for plant: PlantProfile) -> URL? {
        let path = plant.productPath.hasPrefix("/") ? plant.productPath : "/\(plant.productPath)"
        return URL(string: "https://plantcircle.com\(path)")
    }
}

private struct ReportMailDraft: Identifiable {
    let id = UUID()
    let to: String
    let subject: String
    let bodyHTML: String
}

private struct ReportMailComposeView: UIViewControllerRepresentable {
    let draft: ReportMailDraft
    let completion: (Result<MFMailComposeResult, Error>) -> Void

    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([draft.to])
        controller.setSubject(draft.subject)
        controller.setMessageBody(draft.bodyHTML, isHTML: true)
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(dismiss: dismiss, completion: completion)
    }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        private let dismiss: DismissAction
        private let completion: (Result<MFMailComposeResult, Error>) -> Void

        init(dismiss: DismissAction, completion: @escaping (Result<MFMailComposeResult, Error>) -> Void) {
            self.dismiss = dismiss
            self.completion = completion
        }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            if let error {
                completion(.failure(error))
            } else {
                completion(.success(result))
            }
            dismiss()
        }
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValidEmailAddress: Bool {
        let pattern = #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#
        return range(of: pattern, options: .regularExpression) != nil
    }

    var escapedHTML: String {
        replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#039;")
    }
}
