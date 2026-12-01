import SwiftUI
import SwiftData

/// Things to buy: consumables you've used up, plus anything you added by hand.
/// Pictures help you spot them in a shop. Later this grows into the wishlist (see roadmap).
struct ShoppingListView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(filter: #Predicate<Item> { $0.onShoppingList },
           sort: \Item.name) private var items: [Item]

    var body: some View {
        NavigationStack {
            List {
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        ItemImage(item: item)
                            .frame(width: 64, height: 64)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.name)
                                .lineLimit(2)
                            Text([item.brand, item.productLine].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Text(item.isUsedUp ? "Used up" : "You have \(item.quantity)")
                                .font(.caption)
                                .foregroundStyle(item.isUsedUp ? .orange : .secondary)
                        }
                        Spacer(minLength: 0)
                        Button("Bought") { item.markBought() }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    }
                    .swipeActions {
                        Button("Remove") { item.removeFromShoppingList() }
                            .tint(.gray)
                    }
                }
            }
            .listStyle(.plain)
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView("Nothing to buy",
                                           systemImage: "cart",
                                           description: Text("When you use up paper, ink or anything else that runs out, it's added here."))
                }
            }
            .navigationTitle("Shopping list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

/// Cart button with a count, for the top of the Stash tab. The screen that owns the
/// toolbar shows the list: a sheet attached inside a toolbar item doesn't present.
struct ShoppingListButton: View {
    @Query(filter: #Predicate<Item> { $0.onShoppingList }) private var items: [Item]
    @Binding var showing: Bool

    var body: some View {
        Button {
            showing = true
        } label: {
            Image(systemName: "cart")
                .overlay(alignment: .topTrailing) {
                    if !items.isEmpty {
                        Text("\(items.count)")
                            .font(.caption2.bold())
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(.red, in: Capsule())
                            .offset(x: 10, y: -8)
                    }
                }
        }
        .accessibilityLabel(items.isEmpty ? "Shopping list" : "Shopping list, \(items.count) items")
    }
}
