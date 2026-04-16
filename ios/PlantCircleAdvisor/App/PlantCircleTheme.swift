import SwiftUI

enum PlantCircleTheme {
    static let logoURL = URL(string: "https://plantcircle.com/cdn/shop/files/PlantCircle_Logo_black_733c9781-3208-44ac-b6ce-ccdfba199d57.png?v=1724519384&width=320")
    static let brand = Color(red: 100.0 / 255.0, green: 144.0 / 255.0, blue: 132.0 / 255.0)
    static let accent = Color(red: 190.0 / 255.0, green: 136.0 / 255.0, blue: 104.0 / 255.0)
    static let sage = Color(red: 223.0 / 255.0, green: 232.0 / 255.0, blue: 226.0 / 255.0)
    static let canvas = Color(red: 247.0 / 255.0, green: 247.0 / 255.0, blue: 246.0 / 255.0)
    static let surface = Color.white
    static let border = Color(red: 231.0 / 255.0, green: 229.0 / 255.0, blue: 220.0 / 255.0)
    static let title = Color.black
    static let body = Color(red: 25.0 / 255.0, green: 20.0 / 255.0, blue: 21.0 / 255.0)
    static let secondaryText = Color(red: 74.0 / 255.0, green: 79.0 / 255.0, blue: 77.0 / 255.0)
    static let tertiaryText = Color(red: 98.0 / 255.0, green: 104.0 / 255.0, blue: 101.0 / 255.0)
    static let fieldFill = Color(red: 252.0 / 255.0, green: 251.0 / 255.0, blue: 248.0 / 255.0)

    static let cardCornerRadius: CGFloat = 16
    static let buttonCornerRadius: CGFloat = 12

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [canvas, sage.opacity(0.55), canvas, accent.opacity(0.07)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct PlantCirclePrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [PlantCircleTheme.brand.opacity(configuration.isPressed ? 0.92 : 1), PlantCircleTheme.brand.opacity(0.88)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: PlantCircleTheme.buttonCornerRadius)
            )
            .overlay(
                RoundedRectangle(cornerRadius: PlantCircleTheme.buttonCornerRadius)
                    .stroke(PlantCircleTheme.brand.opacity(0.45), lineWidth: 1)
            )
    }
}

struct PlantCircleSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .foregroundStyle(PlantCircleTheme.body)
            .frame(maxWidth: .infinity)
            .background(PlantCircleTheme.surface.opacity(configuration.isPressed ? 0.82 : 0.96), in: RoundedRectangle(cornerRadius: PlantCircleTheme.buttonCornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: PlantCircleTheme.buttonCornerRadius)
                    .stroke(PlantCircleTheme.brand, lineWidth: 1)
            )
    }
}

struct PlantCircleCardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding()
            .background(PlantCircleTheme.surface, in: RoundedRectangle(cornerRadius: PlantCircleTheme.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PlantCircleTheme.cardCornerRadius, style: .continuous)
                    .stroke(PlantCircleTheme.border, lineWidth: 1)
            )
            .shadow(color: PlantCircleTheme.brand.opacity(0.08), radius: 12, x: 0, y: 6)
    }
}

struct PlantCircleFieldModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .foregroundStyle(PlantCircleTheme.body)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(PlantCircleTheme.fieldFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(PlantCircleTheme.border, lineWidth: 1)
            )
    }
}

struct PlantCircleFormModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(PlantCircleTheme.canvas)
    }
}

struct PlantCircleScreenModifier: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            PlantCircleTheme.backgroundGradient
                .ignoresSafeArea()
            PlantCircleBotanicalBackground()
                .ignoresSafeArea()
            content
        }
    }
}

struct PlantCircleBotanicalBackground: View {
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Circle()
                    .fill(PlantCircleTheme.brand.opacity(0.08))
                    .frame(width: geometry.size.width * 0.8)
                    .offset(x: geometry.size.width * 0.35, y: -geometry.size.height * 0.38)

                Circle()
                    .fill(PlantCircleTheme.accent.opacity(0.08))
                    .frame(width: geometry.size.width * 0.65)
                    .offset(x: -geometry.size.width * 0.35, y: geometry.size.height * 0.42)

                Image(systemName: "leaf.fill")
                    .font(.system(size: 150, weight: .semibold))
                    .foregroundStyle(PlantCircleTheme.brand.opacity(0.07))
                    .rotationEffect(.degrees(-18))
                    .offset(x: geometry.size.width * 0.38, y: -geometry.size.height * 0.32)

                Image(systemName: "leaf")
                    .font(.system(size: 120, weight: .regular))
                    .foregroundStyle(PlantCircleTheme.accent.opacity(0.07))
                    .rotationEffect(.degrees(20))
                    .offset(x: -geometry.size.width * 0.4, y: geometry.size.height * 0.3)
            }
        }
        .allowsHitTesting(false)
    }
}

struct PlantCircleLogoView: View {
    var height: CGFloat = 28

    var body: some View {
        Group {
            if let logoURL = PlantCircleTheme.logoURL {
                AsyncImage(url: logoURL) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    default:
                        fallbackLogo
                    }
                }
            } else {
                fallbackLogo
            }
        }
        .frame(height: height)
        .accessibilityLabel("Plant Circle")
    }

    private var fallbackLogo: some View {
        Text("Plant Circle")
            .font(.headline.weight(.semibold))
            .foregroundStyle(PlantCircleTheme.body)
    }
}

struct PlantCircleHeroCard: View {
    let title: String
    let subtitle: String
    var symbol: String = "leaf.circle.fill"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                PlantCircleLogoView(height: 26)

                Spacer()

                ZStack {
                    Circle()
                        .fill(PlantCircleTheme.brand.opacity(0.14))
                        .frame(width: 40, height: 40)
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(PlantCircleTheme.brand)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(PlantCircleTheme.title)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(PlantCircleTheme.secondaryText)
            }
        }
        .plantCircleCard()
    }
}

extension View {
    func plantCircleCard() -> some View {
        modifier(PlantCircleCardModifier())
    }

    func plantCircleForm() -> some View {
        modifier(PlantCircleFormModifier())
    }

    func plantCircleScreen() -> some View {
        modifier(PlantCircleScreenModifier())
    }

    func plantCircleField() -> some View {
        modifier(PlantCircleFieldModifier())
    }
}
