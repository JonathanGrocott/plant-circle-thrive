import SwiftUI

struct PermissionsCard: View {
    let requestAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .foregroundStyle(PlantCircleTheme.brand)
                Text("Enable Sensors")
                    .font(.headline)
                    .foregroundStyle(PlantCircleTheme.title)
            }
            Text("Allow camera and location access to estimate indoor light and directional exposure.")
                .foregroundStyle(.secondary)
            Button("Grant Permissions", action: requestAction)
                .buttonStyle(PlantCirclePrimaryButtonStyle())
        }
        .plantCircleCard()
    }
}
