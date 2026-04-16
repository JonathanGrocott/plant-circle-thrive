import SwiftUI

struct PermissionsCard: View {
    let status: SensorFusionService.PermissionStatus
    let isRequesting: Bool
    let requestAction: () -> Void
    let openSettingsAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .foregroundStyle(PlantCircleTheme.brand)
                Text("Enable Sensors")
                    .font(.headline)
                    .foregroundStyle(PlantCircleTheme.title)
            }
            Text("Enable camera before AR starts so the scan opens ready to go. Location improves heading accuracy, but the app can still work without it.")
                .foregroundStyle(PlantCircleTheme.secondaryText)

            permissionRow(
                title: "Camera",
                detail: "Required for the live AR scan.",
                isReady: status.isCameraAuthorized,
                isWarning: status.isCameraDenied
            )

            permissionRow(
                title: "Location",
                detail: "Recommended for compass heading and directional context.",
                isReady: status.isLocationAuthorized,
                isWarning: status.isLocationDenied
            )

            if status.isCameraDenied || status.isLocationDenied {
                Button("Open Settings", action: openSettingsAction)
                    .buttonStyle(PlantCircleSecondaryButtonStyle())
            } else {
                Button(action: requestAction) {
                    if isRequesting {
                        ProgressView("Enabling Permissions...")
                            .frame(maxWidth: .infinity)
                    } else if status.canStartAR {
                        Text("Continue to Spot Setup")
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Enable Camera & Location")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(PlantCirclePrimaryButtonStyle())
            }
        }
        .plantCircleCard()
    }

    @ViewBuilder
    private func permissionRow(title: String, detail: String, isReady: Bool, isWarning: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isReady ? "checkmark.circle.fill" : (isWarning ? "exclamationmark.triangle.fill" : "circle.dashed"))
                .foregroundStyle(isReady ? .green : (isWarning ? .orange : PlantCircleTheme.accent))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(PlantCircleTheme.title)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }

            Spacer()

            Text(isReady ? "Ready" : (isWarning ? "Needs Settings" : "Not Enabled"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.body)
        }
    }
}
