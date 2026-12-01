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

/// What was just put away, so it can be undone.
struct PutAwayReceipt: Identifiable {
    let id = UUID()
    let message: String
    let lines: [StockLine]
}

/// To do tab: progress and small batches, not one long list of jobs.
struct ToDoView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Item.name) private var items: [Item]

    @State private var groupToPutAway: ItemGroup?
    @State private var groupToRecategorise: ItemGroup?
    @State private var receipt: PutAwayReceipt?

    var body: some View {
        // Work these out once per redraw, not once per row.
        let unplaced = items.filter(\.needsLocation)
        let toCheck = items.filter(\.needsDetails)
        // Only items you added yourself count towards the badge; a bulk import shows as progress.
        let badgeCount = toCheck.filter { $0.source != "Tim Holtz import" }.count

        NavigationStack {
            List {
                if items.isEmpty {
                    ContentUnavailableView("Nothing to do yet",
                                           systemImage: "checkmark.circle",
                                           description: Text("Things that need your attention will show up here."))
                } else {
                    progressSection(total: items.count, unplaced: unplaced.count)
                    if !unplaced.isEmpty {
                        putAwaySection(ItemGroup.byProductLine(unplaced))
                    }
                    let checkGroups = ItemGroup.byProductLine(toCheck)
                    if !checkGroups.isEmpty {
                        checkSection(checkGroups)
                    }
                }
            }
            .navigationTitle("Put away")
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
            .sheet(item: $groupToPutAway) { group in
                GroupPutAwayView(group: group) { chosen, place in
                    putAway(chosen, in: place)
                }
            }
            .sheet(item: $groupToRecategorise) { group in
                GroupCategoryView(group: group)
            }
            .overlay(alignment: .bottom) {
                if let receipt {
                    UndoBanner(message: receipt.message) { undo(receipt) }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: receipt.id) {
                            try? await Task.sleep(for: .seconds(6))
                            if self.receipt?.id == receipt.id {
                                withAnimation { self.receipt = nil }
                            }
                        }
                }
            }
        }
        .badge(badgeCount)
    }

    // MARK: - Sections

    private func progressSection(total: Int, unplaced: Int) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(total - unplaced) of \(total) put away")
                    .font(.headline)
                ProgressView(value: Double(total - unplaced), total: Double(max(total, 1)))
            }
            .padding(.vertical, 4)
        } header: {
            Text("Putting things away")
        } footer: {
            Text(unplaced == 0
                 ? "Everything has a place."
                 : "No rush. Put away a few items or a drawer at a time, whenever suits you.")
        }
    }

    private func putAwaySection(_ groups: [ItemGroup]) -> some View {
        Section("Put away by product line") {
            ForEach(groups) { group in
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

    private func checkSection(_ groups: [ItemGroup]) -> some View {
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
                    HStack {
                        Button("Looks right") { confirm(group) }
                        Button("Change") { groupToRecategorise = group }
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        } header: {
            Text("Check categories")
        } footer: {
            Text("These are best guesses. Confirm or change a whole line in one tap, or open it to fix single items.")
        }
    }

    // MARK: - Actions

    private func putAway(_ chosen: [Item], in place: StorageLocation) {
        var lines: [StockLine] = []
        for item in chosen where item.needsLocation {
            let line = StockLine(quantity: max(item.quantity, 1))
            context.insert(line)
            line.item = item
            line.location = place
            lines.append(line)
        }
        try? context.save()
        withAnimation {
            receipt = PutAwayReceipt(message: "\(lines.count) put away in \(place.name)", lines: lines)
        }
    }

    private func undo(_ receipt: PutAwayReceipt) {
        for line in receipt.lines { context.delete(line) }
        try? context.save()
        withAnimation { self.receipt = nil }
    }

    private func confirm(_ group: ItemGroup) {
        for item in group.items { item.needsDetails = false }
        try? context.save()
    }
}

/// Tick the items in a product line to put away, then choose where.
struct GroupPutAwayView: View {
    @Environment(\.dismiss) private var dismiss

    let group: ItemGroup
    let onPutAway: ([Item], StorageLocation) -> Void

    @State private var selection = Set<PersistentIdentifier>()
    @State private var choosingPlace = false

    private var unplaced: [Item] { group.items.filter(\.needsLocation) }
    private var allSelected: Bool { !unplaced.isEmpty && selection.count == unplaced.count }

    var body: some View {
        NavigationStack {
            List(unplaced, selection: $selection) { item in
                ItemRow(item: item)
            }
            .listStyle(.plain)
            .environment(\.editMode, .constant(.active))
            .navigationTitle(group.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(allSelected ? "Select none" : "Select all") {
                        selection = allSelected ? [] : Set(unplaced.map(\.persistentModelID))
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    choosingPlace = true
                } label: {
                    Text(selection.isEmpty ? "Tick the items going in one place" : "Choose a place for \(selection.count)")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(selection.isEmpty)
                .padding()
                .background(.bar)
            }
            .navigationDestination(isPresented: $choosingPlace) {
                LocationPickerView { place in
                    let chosen = unplaced.filter { selection.contains($0.persistentModelID) }
                    onPutAway(chosen, place)
                    dismiss()
                }
            }
        }
    }
}

/// A short message with an Undo button, shown at the bottom of the screen.
struct UndoBanner: View {
    let message: String
    let undo: () -> Void

    var body: some View {
        HStack {
            Text(message)
                .font(.subheadline)
            Spacer()
            Button("Undo", action: undo)
                .fontWeight(.semibold)
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding()
    }
}
