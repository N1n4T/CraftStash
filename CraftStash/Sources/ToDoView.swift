import SwiftUI
import SwiftData

/// Items grouped by brand and product line, so they can be handled in batches.
struct ItemGroup: Identifiable {
    let id: String
    let title: String
    let items: [Item]

    static func byProductLine(_ items: [Item]) -> [ItemGroup] {
        Dictionary(grouping: items) { "\($0.brand) · \($0.productLine)" }
            .map { ItemGroup(id: $0.key, title: $0.key, items: $0.value) }
            .sorted { $0.items.count > $1.items.count }
    }
}

/// To do tab: progress and small batches, not one long list of jobs.
struct ToDoView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Item.name) private var items: [Item]

    @State private var groupToPutAway: ItemGroup?

    private var unplaced: [Item] { items.filter(\.needsLocation) }
    private var toCheck: [Item] { items.filter(\.needsDetails) }

    /// Only items you added yourself count towards the tab badge;
    /// a bulk import shows as progress instead.
    private var badgeCount: Int {
        toCheck.filter { $0.source != "Tim Holtz import" }.count
    }

    var body: some View {
        NavigationStack {
            List {
                if items.isEmpty {
                    ContentUnavailableView("Nothing to do yet",
                                           systemImage: "checkmark.circle",
                                           description: Text("Things that need your attention will show up here."))
                } else {
                    putAwaySection
                    checkSection
                }
            }
            .navigationTitle("To do")
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
            .sheet(item: $groupToPutAway) { group in
                NavigationStack {
                    LocationPickerView { place in putAway(group, in: place) }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { groupToPutAway = nil }
                            }
                        }
                }
            }
        }
        .badge(badgeCount)
    }

    // MARK: - Putting things away

    @ViewBuilder
    private var putAwaySection: some View {
        let total = items.count
        let placed = total - unplaced.count
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(placed) of \(total) put away")
                    .font(.headline)
                ProgressView(value: Double(placed), total: Double(max(total, 1)))
            }
            .padding(.vertical, 4)
        } header: {
            Text("Putting things away")
        } footer: {
            Text(unplaced.isEmpty
                 ? "Everything has a place."
                 : "No rush. Put away a product line or a drawer at a time, whenever suits you.")
        }

        if !unplaced.isEmpty {
            Section("Put away by product line") {
                ForEach(ItemGroup.byProductLine(unplaced)) { group in
                    HStack {
                        NavigationLink {
                            ItemResults(items: group.items).navigationTitle(group.title)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.title)
                                Text("\(group.items.count) items")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Button("Put away") { groupToPutAway = group }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            }
        }
    }

    private func putAway(_ group: ItemGroup, in place: StorageLocation) {
        for item in group.items where item.needsLocation {
            let line = StockLine(quantity: max(item.quantity, 1))
            context.insert(line)
            line.item = item
            line.location = place
        }
        try? context.save()
        groupToPutAway = nil
    }

    // MARK: - Checking categories

    @ViewBuilder
    private var checkSection: some View {
        let groups = ItemGroup.byProductLine(toCheck)
        if !groups.isEmpty {
            Section {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        NavigationLink {
                            ItemResults(items: group.items).navigationTitle(group.title)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.title)
                                if let first = group.items.first {
                                    Text("\(group.items.count) items · guessed as \(first.category) › \(first.typeName)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Button("Looks right") { confirm(group) }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            } header: {
                Text("Check categories")
            } footer: {
                Text("These are best guesses. Confirm a whole line in one tap, or open it to change items one by one.")
            }
        }
    }

    private func confirm(_ group: ItemGroup) {
        for item in group.items { item.needsDetails = false }
        try? context.save()
    }
}
