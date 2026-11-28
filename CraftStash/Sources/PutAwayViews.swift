import SwiftUI
import SwiftData

/// From a container: tick items to put away here. Shows items that need a location,
/// and optionally everything (items already elsewhere are then moved here).
struct PutAwayView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let location: StorageLocation

    @Query(sort: \Item.name) private var items: [Item]
    @State private var searchText = ""
    @State private var includePlaced = false
    @State private var selection = Set<PersistentIdentifier>()

    private var candidates: [Item] {
        let pool = includePlaced ? items : items.filter(\.needsLocation)
        return ItemSearch.filter(pool, text: searchText)
    }

    var body: some View {
        NavigationStack {
            List(candidates, selection: $selection) { item in
                ItemRow(item: item)
            }
            .listStyle(.plain)
            .environment(\.editMode, .constant(.active))
            .searchable(text: $searchText, prompt: "Name, code, brand or theme")
            .safeAreaInset(edge: .top) {
                Toggle("Include items already put away", isOn: $includePlaced)
                    .font(.subheadline)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
            }
            .overlay {
                if candidates.isEmpty {
                    ContentUnavailableView("Nothing to put away",
                                           systemImage: "checkmark.circle",
                                           description: Text("Every item has a place."))
                }
            }
            .navigationTitle("Put away in \(location.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selection.isEmpty ? "Put away" : "Put away \(selection.count)") { putAway() }
                        .disabled(selection.isEmpty)
                }
            }
        }
    }

    private func putAway() {
        for item in items where selection.contains(item.persistentModelID) {
            // Putting an item away here moves all of it here.
            for line in item.stockLines { context.delete(line) }
            let line = StockLine(quantity: max(item.quantity, 1))
            context.insert(line)
            line.item = item
            line.location = location
        }
        try? context.save()
        dismiss()
    }
}

/// From an item: move some or all of it to another place.
struct MoveItemView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Bindable var item: Item

    /// nil means "not yet put away".
    @State private var source: StockLine?
    @State private var quantity = 1
    @State private var destination: StorageLocation?

    private var placed: Int { item.stockLines.reduce(0) { $0 + $1.quantity } }
    private var unplaced: Int { max(item.quantity - placed, 0) }
    private var available: Int { source?.quantity ?? unplaced }

    var body: some View {
        NavigationStack {
            Form {
                // Only ask where it's coming from if there's more than one choice.
                if (unplaced > 0 ? 1 : 0) + item.stockLines.count > 1 {
                Section("From") {
                    Picker("From", selection: $source) {
                        if unplaced > 0 {
                            Text("Not put away yet (\(unplaced))").tag(StockLine?.none)
                        }
                        ForEach(item.stockLines) { line in
                            Text("\(line.location?.path ?? "Unknown place") (\(line.quantity))")
                                .tag(Optional(line))
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                }

                if available > 1 {
                    Section("How many") {
                        Stepper("\(quantity) of \(available)", value: $quantity, in: 1...available)
                    }
                }

                Section("To") {
                    NavigationLink {
                        LocationPickerView { destination = $0 }
                    } label: {
                        LabeledContent("Place", value: destination?.path ?? "Choose")
                    }
                }
            }
            .navigationTitle(unplaced == item.quantity ? "Put away" : "Move")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { apply() }
                        .disabled(destination == nil || available == 0)
                }
            }
            .onAppear {
                if unplaced == 0 { source = item.stockLines.first }
                quantity = max(available, 1)
            }
            .onChange(of: source) { _, _ in
                quantity = max(available, 1)
            }
        }
    }

    private func apply() {
        guard let destination else { return }
        let amount = min(quantity, available)
        guard amount > 0 else { return }
        if let source, source.location == destination {
            dismiss()
            return
        }
        // Find any line already at the destination before changing the source.
        let existing = item.stockLines.first { $0.location == destination && $0 != source }
        if let source {
            source.quantity -= amount
            if source.quantity <= 0 { context.delete(source) }
        }
        if let existing {
            existing.quantity += amount
        } else {
            let line = StockLine(quantity: amount)
            context.insert(line)
            line.item = item
            line.location = destination
        }
        try? context.save()
        dismiss()
    }
}

/// Pick any place from a searchable list of full paths, and create new
/// storage on the spot: a room (then its furniture), or more storage inside
/// any existing place.
struct LocationPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var locations: [StorageLocation]
    @State private var searchText = ""
    @State private var addingRoom = false
    @State private var newRoomName = ""
    /// Opens the furniture/storage builder inside this place.
    @State private var buildingInside: StorageLocation?

    let onPick: (StorageLocation) -> Void

    private static let suggestedRooms = ["Craft room", "Loft", "Garage", "Cupboard"]

    private var matches: [StorageLocation] {
        let words = searchText.lowercased().split(separator: " ").map(String.init)
        return locations
            .filter { place in
                let text = (place.path + " " + place.code).lowercased()
                return words.allSatisfy { text.contains($0) }
            }
            .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    var body: some View {
        Group {
            if locations.isEmpty {
                ContentUnavailableView {
                    Label("Where will it go?", systemImage: "archivebox")
                } description: {
                    Text("Start with the room. You'll add the furniture and boxes next.")
                } actions: {
                    ForEach(Self.suggestedRooms, id: \.self) { name in
                        Button("Add \(name.lowercased())") { createRoom(named: name) }
                    }
                    Button("Add another room…") { addingRoom = true }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    Section {
                        Button {
                            addingRoom = true
                        } label: {
                            Label("Add a room", systemImage: "plus")
                        }
                    } footer: {
                        Text("Or tap + next to any place to add furniture, shelves or boxes inside it.")
                    }
                    Section {
                        ForEach(matches) { place in
                            HStack {
                                Button {
                                    onPick(place)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(place.path)
                                            .foregroundStyle(.primary)
                                        Text(place.code)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)

                                Button {
                                    buildingInside = place
                                } label: {
                                    Image(systemName: "plus.circle")
                                        .imageScale(.large)
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Add storage inside \(place.name)")
                            }
                        }
                    }
                }
                .searchable(text: $searchText, prompt: "Place or code")
            }
        }
        .navigationTitle("Choose a place")
        .alert("New room", isPresented: $addingRoom) {
            TextField("e.g. Craft room", text: $newRoomName)
            Button("Add") {
                createRoom(named: newRoomName)
                newRoomName = ""
            }
            Button("Cancel", role: .cancel) { newRoomName = "" }
        }
        .sheet(item: $buildingInside) { place in
            StorageBuilderView(parent: place)
        }
    }

    /// Creates the room, then opens the furniture builder for it.
    private func createRoom(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let room = StorageLocation(name: trimmed, kind: "room")
        context.insert(room)
        try? context.save()
        Task {
            // Let the alert finish closing before the builder opens.
            try? await Task.sleep(for: .milliseconds(350))
            buildingInside = room
        }
    }
}
