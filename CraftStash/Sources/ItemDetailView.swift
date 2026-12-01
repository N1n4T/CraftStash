import SwiftUI
import SwiftData

/// Item page: image, name and (for consumables) how many you have at the top,
/// then where it's kept, what goes with it, ideas, and details.
struct ItemDetailView: View {
    @Bindable var item: Item
    @State private var moving = false
    @State private var editing = false
    @State private var showingQuantity = false
    @State private var webPage: WebPage?

    var body: some View {
        List {
            Section {
                ItemImage(item: item)
                    .frame(maxWidth: .infinity)
                    .frame(height: 240)
                    .listRowInsets(EdgeInsets())
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.title2.bold())
                    Text([item.brand, item.productLine].filter { !$0.isEmpty }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                }
                if item.isConsumable {
                    QuantityCard(item: item)
                } else if item.quantity > 1 || showingQuantity {
                    Stepper("You have \(item.quantity)", value: quantityBinding, in: 1...999)
                } else {
                    Button("I have more than one") { showingQuantity = true }
                        .font(.subheadline)
                }
            }

            Section("Where it's kept") {
                if item.stockLines.isEmpty {
                    Label("Needs a location", systemImage: "mappin.slash")
                        .foregroundStyle(.orange)
                } else {
                    ForEach(item.stockLines) { line in
                        LabeledContent {
                            Text("× \(line.quantity)")
                        } label: {
                            PlaceLabel(place: line.location)
                        }
                    }
                }
                Button {
                    moving = true
                } label: {
                    Label(item.stockLines.isEmpty ? "Put away" : "Move",
                          systemImage: "arrow.right.square")
                }
            }

            GoesWithSection(item: item)

            Section("Ideas") {
                FindIdeasMenu(query: IdeaSearch.query(for: item), page: $webPage) {
                    Label("Find ideas using this", systemImage: "lightbulb")
                }
                if let link = item.productPageURL, let url = URL(string: link) {
                    Button {
                        webPage = WebPage(url: url)
                    } label: {
                        Label("Open product page", systemImage: "safari")
                    }
                }
            }

            Section("Details") {
                if item.needsDetails {
                    Button {
                        editing = true
                    } label: {
                        Label("Category is a best guess. Tap to check.", systemImage: "exclamationmark.circle")
                            .foregroundStyle(.orange)
                    }
                }
                LabeledContent("Category", value: "\(item.category) › \(item.typeName)")
                if !item.productCode.isEmpty {
                    LabeledContent("Product code", value: item.productCode)
                }
                let colour = [item.colourName, item.colourFamily].compactMap { $0 }.joined(separator: " · ")
                if !colour.isEmpty {
                    LabeledContent("Colour", value: colour)
                }
                if !item.themes.isEmpty {
                    LabeledContent("Themes", value: item.themes.joined(separator: ", "))
                }
            }

            Section {
                LabeledContent("Added from", value: item.source)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { item.lastSeenAt = Date() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { editing = true }
            }
        }
        .sheet(isPresented: $moving) {
            MoveItemView(item: item)
        }
        .sheet(isPresented: $editing) {
            ItemEditView(item: item)
        }
        .inAppBrowser($webPage)
    }

    private var quantityBinding: Binding<Int> {
        Binding(get: { item.quantity }, set: { item.setQuantity($0) })
    }
}

/// The big "how many have I got" control for things that get used up.
struct QuantityCard: View {
    @Bindable var item: Item

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 20) {
                Button {
                    item.setQuantity(item.quantity - 1)
                } label: {
                    Image(systemName: "minus")
                        .font(.title2.weight(.semibold))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .disabled(item.quantity == 0)
                .accessibilityLabel("One fewer")

                VStack(spacing: 0) {
                    Text("\(item.quantity)")
                        .font(.system(size: 44, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(item.isUsedUp ? "Used up" : "in stock")
                        .font(.subheadline.weight(item.isUsedUp ? .semibold : .regular))
                        .foregroundStyle(item.isUsedUp ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
                }
                .frame(minWidth: 90)

                Button {
                    item.setQuantity(item.quantity + 1)
                } label: {
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .accessibilityLabel("One more")
            }
            .frame(maxWidth: .infinity)
            .animation(.snappy, value: item.quantity)

            Button {
                if item.onShoppingList { item.removeFromShoppingList() } else { item.addToShoppingList() }
            } label: {
                Label(item.onShoppingList ? "On your shopping list" : "Add to shopping list",
                      systemImage: item.onShoppingList ? "cart.fill" : "cart.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(item.onShoppingList ? .green : .accentColor)
        }
        .padding(.vertical, 8)
    }
}
