import SwiftUI
import SwiftData

/// "Goes well together" on an item's page: the items you linked, and a button to link more.
struct GoesWithSection: View {
    let item: Item
    @State private var linking = false

    var body: some View {
        Section {
            ForEach(item.companions) { other in
                NavigationLink(value: other) { ItemRow(item: other) }
                    .swipeActions {
                        Button("Unlink", role: .destructive) { item.unlink(other) }
                    }
            }
            Button {
                linking = true
            } label: {
                Label(item.companions.isEmpty ? "Link items that go with this" : "Link more items",
                      systemImage: "link.badge.plus")
            }
        } header: {
            Text("Goes well together")
        } footer: {
            if item.companions.isEmpty {
                Text("For example, a stamp set with its matching dies and stencil, or inks you like to blend.")
            }
        }
        .sheet(isPresented: $linking) {
            LinkItemsView(item: item)
        }
    }
}

/// Pick the items that go with one item. Ticks apply when you tap Done.
struct LinkItemsView: View {
    let item: Item
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Item.name) private var allItems: [Item]
    @State private var searchText = ""
    @State private var picked: Set<PersistentIdentifier> = []
    /// What was linked when the sheet opened. The list order uses this, not the live ticks,
    /// so rows don't jump around as you tick them.
    @State private var linkedAtStart: Set<PersistentIdentifier> = []
    @State private var loaded = false

    private var candidates: [Item] {
        let others = allItems.filter { $0 !== item }
        if searchText.isEmpty {
            // Before you search: what's already linked, then items sharing a theme,
            // so likely matches are near the top. (Not the same product line: one line
            // can be hundreds of dies.)
            let themes = Set(item.themes)
            let linked = others.filter { linkedAtStart.contains($0.persistentModelID) }
            let related = themes.isEmpty ? [] : others.filter { other in
                !linkedAtStart.contains(other.persistentModelID) && !themes.isDisjoint(with: other.themes)
            }
            return linked + related
        }
        return ItemSearch.filter(others, text: searchText)
    }

    var body: some View {
        NavigationStack {
            List {
                if searchText.isEmpty && candidates.isEmpty {
                    Text("Search for the items that go with \(item.name): its matching stamps, dies, stencils or colours.")
                        .foregroundStyle(.secondary)
                }
                ForEach(candidates) { other in
                    let isPicked = picked.contains(other.persistentModelID)
                    Button {
                        if isPicked {
                            picked.remove(other.persistentModelID)
                        } else {
                            picked.insert(other.persistentModelID)
                        }
                    } label: {
                        HStack {
                            ItemRow(item: other)
                            Spacer()
                            Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isPicked ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.plain)
            .searchable(text: $searchText,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Name, code, brand or theme")
            .navigationTitle("Goes with \(item.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        apply()
                        dismiss()
                    }
                }
            }
            .onAppear {
                guard !loaded else { return }
                picked = Set(item.companions.map(\.persistentModelID))
                linkedAtStart = picked
                loaded = true
            }
        }
    }

    private func apply() {
        for other in allItems where other !== item {
            let wanted = picked.contains(other.persistentModelID)
            if wanted && !item.isLinked(to: other) {
                item.link(other)
            } else if !wanted && item.isLinked(to: other) {
                item.unlink(other)
            }
        }
    }
}
