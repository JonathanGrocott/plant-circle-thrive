import SwiftUI

struct PlantProductImageView: View {
    let urlString: String?
    var height: CGFloat = 188
    var cornerRadius: CGFloat = 20

    var body: some View {
        Group {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .empty:
                        loadingState
                    case .failure:
                        unavailableState
                    @unknown default:
                        unavailableState
                    }
                }
            } else {
                unavailableState
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .allowsHitTesting(false)
    }

    private var loadingState: some View {
        ZStack {
            PlantCircleTheme.backgroundGradient
            ProgressView()
                .tint(PlantCircleTheme.brand)
        }
    }

    private var unavailableState: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [
                    PlantCircleTheme.brand.opacity(0.18),
                    PlantCircleTheme.surface,
                    PlantCircleTheme.canvas,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: "leaf.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(PlantCircleTheme.brand.opacity(0.85))

            Text("No image available")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.body)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(12)
        }
    }
}
