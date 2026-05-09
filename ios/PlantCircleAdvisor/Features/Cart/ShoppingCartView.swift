import SwiftUI

struct ShoppingCartView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                PlantCircleHeroCard(
                    title: "Shopping Cart",
                    subtitle: "Review your selected plants before checking out with Plant Circle.",
                    symbol: "cart.fill"
                )
                .listRowInsets(EdgeInsets())
                .listRowSeparator(Visibility.hidden)
                .listRowBackground(Color.clear)
            }

            if appState.cartItems.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your cart is empty.")
                            .font(.headline)
                            .foregroundStyle(PlantCircleTheme.title)
                        Text("Add plants from Suggested Plants or Check Plant.")
                            .font(.subheadline)
                            .foregroundStyle(PlantCircleTheme.secondaryText)
                    }
                    .padding(.vertical, 8)
                }
            } else {
                Section("Items") {
                    ForEach(appState.cartItems) { item in
                        cartRow(item)
                    }
                    .onDelete(perform: removeItems)
                }

                Section {
                    Button {
                        checkout()
                    } label: {
                        Text("Checkout")
                    }
                    .buttonStyle(PlantCirclePrimaryButtonStyle())
                    .disabled(checkoutURL == nil)

                    if checkoutURL == nil {
                        Text("One or more cart items is missing a Shopify variant. Open the product page to complete the purchase.")
                            .font(.caption)
                            .foregroundStyle(PlantCircleTheme.secondaryText)
                    }

                    Button("Open Storefront") {
                        openURL(DeepLinkService.storefrontHomeURL())
                    }
                    .buttonStyle(PlantCircleSecondaryButtonStyle())
                }

                Section {
                    Button("Clear Cart", role: .destructive) {
                        appState.clearCart()
                    }
                }
            }
        }
        .plantCircleForm()
        .plantCircleScreen()
        .navigationTitle("Cart")
    }

    @ViewBuilder
    private func cartRow(_ item: ShoppingCartItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                PlantProductImageView(urlString: item.plant.productImageURL, height: 86, cornerRadius: 14)
                    .frame(width: 96)

                VStack(alignment: .leading, spacing: 5) {
                    Text(item.plant.name)
                        .font(.headline)
                        .foregroundStyle(PlantCircleTheme.title)
                    Text(item.plant.scientificName)
                        .font(.caption)
                        .foregroundStyle(PlantCircleTheme.secondaryText)

                    if let price = item.plant.productPrice {
                        Text(item.quantity > 1 ? "\(item.quantity)x EUR \(price)" : "EUR \(price)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PlantCircleTheme.body)
                    }

                    availabilityLabel(for: item.plant)
                }
            }

            Stepper(
                "Quantity: \(item.quantity)",
                value: quantityBinding(for: item),
                in: 1...9
            )

            HStack(spacing: 10) {
                if let linePrice = item.linePriceText {
                    Text(linePrice)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(PlantCircleTheme.body)
                    Spacer()
                }

                Button("Remove", role: .destructive) {
                    appState.removeCartItem(item)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func availabilityLabel(for plant: PlantProfile) -> some View {
        if plant.isProductAvailable == false {
            Label("Unavailable", systemImage: "exclamationmark.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
        } else if plant.productVariantID == nil {
            Label("Product page checkout", systemImage: "link")
                .font(.caption.weight(.semibold))
                .foregroundStyle(PlantCircleTheme.secondaryText)
        } else {
            Label("Available", systemImage: "checkmark.circle")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.green)
        }
    }

    private var checkoutURL: URL? {
        DeepLinkService.cartURL(items: appState.cartItems)
    }

    private func quantityBinding(for item: ShoppingCartItem) -> Binding<Int> {
        Binding(
            get: {
                appState.cartItems.first(where: { $0.id == item.id })?.quantity ?? item.quantity
            },
            set: { newValue in
                appState.updateCartQuantity(for: item.id, quantity: newValue)
            }
        )
    }

    private func checkout() {
        guard let checkoutURL else { return }
        openURL(checkoutURL)
    }

    private func removeItems(at offsets: IndexSet) {
        for index in offsets {
            guard appState.cartItems.indices.contains(index) else { continue }
            appState.removeCartItem(appState.cartItems[index])
        }
    }
}
