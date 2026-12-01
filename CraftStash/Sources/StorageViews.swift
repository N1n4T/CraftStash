import SwiftUI
import SwiftData

/// Storage tab: rooms and spaces at the top level; drill in to furniture, sections and containers.
struct StorageView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \StorageLocation.name) private var allLocations: [StorageLocation]

    @State private var addingStorage = false
    @State private var pendingDelete: StorageLocation?
    @AppStorage("storage.levelsHintSeen") private var hintSeen = false

    private var rooms: [StorageLocation] {
        allLocations.filter { $0.parent == nil }.sorted(by: StorageLocation.displayOrder)
    }

    var body: some View {
        NavigationStack {
            Group {
                if rooms.isEmpty {
                    ContentUnavailableView {
                        Label("Set up your storage", systemImage: "archivebox")
                    } description: {
                        VStack(spacing: 12) {
                            Text("Start with the room or space where you keep supplies, then add its furniture and boxes.")
                            StorageLevelsHint()
                        }
                    } actions: {
                        Button("Add a room or space") { addingStorage = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        if !hintSeen {
                            Section {
                                HStack(alignment: .top) {
                                    StorageLevelsHint()
                                    Spacer()
                                    Button {
                                        hintSeen = true
                                    } label: {
                                        Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Hide this tip")
                                }
                            }
                        }
                        Section("Rooms and spaces") {
                            ForEach(rooms) { room in
                                NavigationLink(value: room) { LocationRow(location: room, showsSummary: true) }
                            }
                            .onDelete { offsets in
                                if let index = offsets.first { pendingDelete = rooms[index] }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Storage")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        addingStorage = true
                    } label: {
                        Label("Add storage", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $addingStorage) { AddStorageFlow() }
            .task { StorageSetup.colourUncolouredRooms(in: context) }
            .confirmStorageDelete($pendingDelete)
            .navigationDestination(for: StorageLocation.self) { LocationDetailView(location: $0) }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
        }
    }
}

struct LocationRow: View {
    let location: StorageLocation
    var showsSummary = false

    var body: some View {
        HStack(spacing: 12) {
            PlaceIcon(place: location, size: showsSummary ? 40 : 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(location.name)
                if showsSummary {
                    Text(location.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            let count = location.itemCount
            if count > 0 && !showsSummary {
                Text("\(count)")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// One place: what's inside it, the items kept here, and actions.
struct LocationDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var location: StorageLocation

    @State private var showingBuilder = false
    @State private var showingPutAway = false
    @State private var renaming = false
    @State private var styling = false
    @State private var pendingDelete: StorageLocation?

    private var children: [StorageLocation] {
        location.children.sorted(by: StorageLocation.displayOrder)
    }

    private var lines: [StockLine] {
        location.stockLines.sorted { ($0.item?.name ?? "") < ($1.item?.name ?? "") }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Button {
                        styling = true
                    } label: {
                        PlaceIcon(place: location, size: 56)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Change icon\(location.isRoom ? " and colour" : "")")
                    VStack(alignment: .leading, spacing: 3) {
                        if location.isRoom {
                            Text(location.summary)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(location.path)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Text("Tap the icon to change it")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            if !children.isEmpty {
                Section(location.isRoom ? "In this room or space" : "Inside") {
                    ForEach(children) { child in
                        NavigationLink(value: child) { LocationRow(location: child) }
                    }
                    .onDelete { offsets in
                        if let index = offsets.first { pendingDelete = children[index] }
                    }
                }
            }

            Section("Kept here") {
                if lines.isEmpty {
                    Text("Nothing here yet")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(lines) { line in
                        if let item = line.item {
                            NavigationLink(value: item) {
                                HStack {
                                    ItemRow(item: item)
                                    if line.quantity > 1 {
                                        Text("× \(line.quantity)").foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                Button {
                    showingPutAway = true
                } label: {
                    Label("Put items away here", systemImage: "tray.and.arrow.down")
                }
            }
        }
        .navigationTitle(location.name)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingBuilder = true
                    } label: {
                        Label(location.isRoom ? "Add furniture or containers" : "Add storage inside",
                              systemImage: "plus.square.on.square")
                    }
                    Button {
                        renaming = true
                    } label: {
                        Label("Rename", systemImage: "pencil")
                    }
                    Button {
                        styling = true
                    } label: {
                        Label(location.isRoom ? "Change icon and colour" : "Change icon", systemImage: "paintpalette")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
            }
        }
        .confirmStorageDelete($pendingDelete)
        .alert("Rename", isPresented: $renaming) {
            TextField("Name", text: $location.name)
            Button("Done") { try? context.save() }
        }
        .sheet(isPresented: $showingBuilder) {
            if location.isRoom {
                AddStorageFlow(startRoom: location)
            } else {
                StorageBuilderView(parent: location)
            }
        }
        .sheet(isPresented: $styling) {
            PlaceStyleEditor(place: location)
        }
        .sheet(isPresented: $showingPutAway) {
            PutAwayView(location: location)
        }
    }
}

extension StorageLocation {
    /// Order places naturally: "Box 2" before "Box 10".
    static func displayOrder(_ a: StorageLocation, _ b: StorageLocation) -> Bool {
        a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    /// This place's part of a label code: initials plus number, e.g. "Craft room" → "CR", "Box 3" → "B3".
    var codePart: String { Self.codePart(for: name, number: number) }

    static func codePart(for name: String, number: Int?) -> String {
        let words = name.split(separator: " ")
        let initials = words
            .filter { Int($0) == nil }
            .compactMap { $0.first }
            .map { String($0).uppercased() }
            .joined()
        let digits = number.map(String.init) ?? words.last.flatMap { Int($0) }.map(String.init) ?? ""
        return initials + digits
    }

    /// Full label code built from the path, e.g. "CR-W1-S2-B3".
    var code: String {
        var parts = [codePart]
        var current = parent
        while let place = current {
            parts.insert(place.codePart, at: 0)
            current = place.parent
        }
        return parts.joined(separator: "-")
    }

    /// Items kept here and in everything inside.
    var itemCount: Int {
        stockLines.reduce(0) { $0 + $1.quantity } + children.reduce(0) { $0 + $1.itemCount }
    }
}

/// Asks before deleting a place, saying what else goes with it.
struct ConfirmStorageDelete: ViewModifier {
    @Environment(\.modelContext) private var context
    @Binding var place: StorageLocation?

    func body(content: Content) -> some View {
        content.confirmationDialog(
            place.map { "Delete \($0.name)?" } ?? "Delete?",
            isPresented: Binding(get: { place != nil }, set: { if !$0 { place = nil } }),
            titleVisibility: .visible,
            presenting: place
        ) { target in
            Button("Delete", role: .destructive) {
                context.delete(target)
                try? context.save()
                place = nil
            }
            Button("Cancel", role: .cancel) { place = nil }
        } message: { target in
            Text(target.deleteSummary)
        }
    }
}

extension View {
    func confirmStorageDelete(_ place: Binding<StorageLocation?>) -> some View {
        modifier(ConfirmStorageDelete(place: place))
    }
}

extension StorageLocation {
    /// How many places sit inside this one, at any depth.
    var descendantCount: Int {
        children.reduce(0) { $0 + 1 + $1.descendantCount }
    }

    /// How many items are stored here or anywhere inside.
    var itemsInside: Int {
        stockLines.count + children.reduce(0) { $0 + $1.itemsInside }
    }

    var deleteSummary: String {
        var parts: [String] = []
        let places = descendantCount
        if places > 0 {
            parts.append("This also removes the \(places) \(places == 1 ? "place" : "places") inside it.")
        }
        let items = itemsInside
        parts.append(items == 0
                     ? "Nothing is stored here."
                     : "\(items) \(items == 1 ? "item" : "items") stored here will go back to Needs a location.")
        return parts.joined(separator: " ")
    }
}
