import SwiftUI
import SwiftData

/// Item page: image, name and where it's kept at the top, then details.
struct ItemDetailView: View {
    @Bindable var item: Item
    @State private var moving = false
    @State private var editing = false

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
                            Text(line.location?.path ?? "Unknown place")
                            Text(line.location?.code ?? "")
                                .font(.caption.monospaced())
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
                Stepper(item.quantity == 0 ? "Quantity: used up" : "Quantity: \(item.quantity)",
                        value: $item.quantity, in: 0...999)
            }

            if let link = item.productPageURL, let url = URL(string: link) {
                Section {
                    Link(destination: url) {
                        Label("Open product page", systemImage: "safari")
                    }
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
    }
}
