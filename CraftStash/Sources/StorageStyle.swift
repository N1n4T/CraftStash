import SwiftUI
import SwiftData

/// Icons and colours for storage places, so a box in the craft room looks different
/// from one in the loft at a glance.
enum StorageStyle {
    /// Room colours, assigned in turn to each new room or space. You can change them.
    static let palette: [(name: String, color: Color)] = [
        ("Teal", .teal), ("Orange", .orange), ("Purple", .purple), ("Pink", .pink),
        ("Blue", .blue), ("Green", .green), ("Indigo", .indigo), ("Brown", .brown),
        ("Red", .red), ("Mint", .mint),
    ]

    static func color(named name: String?) -> Color? {
        palette.first { $0.name == name }?.color
    }

    /// The first palette colour no room uses yet (or the next in turn once all are used).
    static func nextColour(existingRooms: [StorageLocation]) -> String {
        let used = existingRooms.compactMap(\.colourName)
        return palette.first { !used.contains($0.name) }?.name
            ?? palette[existingRooms.count % palette.count].name
    }

    /// Words in a place's name → icon. Checked in order, first match wins.
    private static let rules: [(words: [String], symbol: String)] = [
        // Rooms and spaces
        (["craft", "studio", "hobby", "sewing"], "paintpalette"),
        (["bedroom", "bed", "guest", "nursery"], "bed.double"),
        (["office", "study"], "desktopcomputer"),
        (["loft", "attic"], "house.lodge"),
        (["garage"], "car"),
        (["shed", "garden", "summerhouse"], "leaf"),
        (["kitchen"], "fork.knife"),
        (["living", "lounge", "sitting"], "sofa"),
        (["dining"], "chair"),
        (["cupboard", "closet", "stairs", "pantry", "wardrobe", "cabinet"], "cabinet"),
        // Furniture
        (["cube", "kallax", "grid"], "square.grid.3x3"),
        (["shelving", "shelves", "bookcase", "bookshelf"], "books.vertical"),
        (["trolley", "cart", "raskog"], "cart"),
        (["rack", "pegboard", "wall"], "rectangle.split.3x1"),
        (["desk", "table", "bench"], "lamp.desk"),
        // Containers and sections
        (["binder", "folder", "album", "file"], "book.closed"),
        (["basket"], "basket"),
        (["drawer", "drawers"], "tray"),
        (["jar", "tub", "pot"], "cylinder"),
        (["bag", "pouch"], "bag"),
        (["envelope", "pocket", "sleeve"], "envelope"),
        (["tin", "case"], "suitcase"),
        (["shelf", "tier", "row", "level"], "square.stack"),
        (["box", "crate", "bin", "tote", "container"], "shippingbox"),
    ]

    static func guessSymbol(name: String, kind: String) -> String {
        let words = Set(name.lowercased().components(separatedBy: CharacterSet.letters.inverted))
        // A drawer *unit* is furniture, not a single drawer.
        if kind == "furniture", words.contains("drawer") || words.contains("drawers") { return "archivebox" }
        if let rule = rules.first(where: { !Set($0.words).isDisjoint(with: words) }) { return rule.symbol }
        switch kind {
        case "room": return "house"
        case "furniture": return "square.split.2x2"
        case "section": return "square.stack"
        default: return "shippingbox"
        }
    }

    /// Icons to choose from when you change one.
    static let choices = [
        "paintpalette", "house", "bed.double", "desktopcomputer", "house.lodge", "car", "leaf", "sofa",
        "cabinet", "square.grid.3x3", "books.vertical", "archivebox", "cart", "rectangle.split.3x1",
        "lamp.desk", "square.split.2x2", "square.stack", "tray", "shippingbox", "book.closed",
        "basket", "cylinder", "bag", "envelope", "suitcase", "scissors", "seal", "drop",
    ]
}

extension StorageLocation {
    /// Your icon if you chose one, otherwise one that fits the name.
    var symbol: String { symbolName ?? StorageStyle.guessSymbol(name: name, kind: kind) }

    /// The room or space this place is in (itself, for a room).
    var room: StorageLocation {
        var place = self
        while let up = place.parent { place = up }
        return place
    }

    /// The room's colour, shared by everything inside it.
    var tint: Color { StorageStyle.color(named: room.colourName) ?? .accentColor }

    var isRoom: Bool { parent == nil }

    /// e.g. "3 pieces of furniture · 42 boxes · 310 items".
    var summary: String {
        let furniture = children.filter { $0.kind == "furniture" }.count
        let containers = containerCount
        let items = itemCount
        var parts: [String] = []
        if furniture > 0 { parts.append("\(furniture) \(furniture == 1 ? "piece" : "pieces") of furniture") }
        if containers > 0 { parts.append("\(containers) \(containers == 1 ? "place" : "places") to put things") }
        parts.append(items == 0 ? "empty" : "\(items) \(items == 1 ? "item" : "items")")
        return parts.joined(separator: " · ")
    }

    /// Containers anywhere inside (boxes, drawers, binders…).
    var containerCount: Int {
        children.reduce(0) { $0 + ($1.kind == "container" ? 1 : 0) + $1.containerCount }
    }
}

/// A place's icon on a tile in its room's colour.
struct PlaceIcon: View {
    let place: StorageLocation
    var size: CGFloat = 32

    var body: some View {
        Image(systemName: place.symbol)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(place.tint)
            .frame(width: size, height: size)
            .background(place.tint.opacity(0.15), in: RoundedRectangle(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }
}

/// Icon plus full path, e.g. [🎨] Craft room › Cube unit 1 › Box 4.
struct PlaceLabel: View {
    let place: StorageLocation?

    var body: some View {
        if let place {
            HStack(spacing: 10) {
                PlaceIcon(place: place, size: 28)
                Text(place.path)
            }
        } else {
            Text("Unknown place")
        }
    }
}

/// Change a place's icon, and for a room or space, its colour.
struct PlaceStyleEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Bindable var place: StorageLocation

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        PlaceIcon(place: place, size: 72)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                if place.isRoom {
                    Section("Colour") {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: 12) {
                            ForEach(StorageStyle.palette, id: \.name) { entry in
                                Button {
                                    place.colourName = entry.name
                                } label: {
                                    Circle()
                                        .fill(entry.color)
                                        .frame(width: 36, height: 36)
                                        .overlay {
                                            if place.colourName == entry.name {
                                                Image(systemName: "checkmark").font(.headline).foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(entry.name)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 12) {
                        ForEach(StorageStyle.choices, id: \.self) { symbol in
                            Button {
                                place.symbolName = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(place.symbol == symbol ? .white : place.tint)
                                    .background(place.symbol == symbol ? AnyShapeStyle(place.tint) : AnyShapeStyle(place.tint.opacity(0.12)),
                                                in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                    if place.symbolName != nil {
                        Button("Pick automatically from the name") { place.symbolName = nil }
                    }
                } header: {
                    Text("Icon")
                } footer: {
                    if !place.isRoom {
                        Text("Places share the colour of the room or space they're in.")
                    }
                }
            }
            .navigationTitle(place.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}

enum StorageSetup {
    /// Rooms made before colours existed get one, in turn.
    @MainActor
    static func colourUncolouredRooms(in context: ModelContext) {
        let rooms = ((try? context.fetch(FetchDescriptor<StorageLocation>())) ?? []).filter { $0.parent == nil }
        var changed = false
        for room in rooms.sorted(by: StorageLocation.displayOrder) where room.colourName == nil {
            room.colourName = StorageStyle.nextColour(existingRooms: rooms)
            changed = true
        }
        if changed { try? context.save() }
    }

    /// Adds a room or space with the next free colour.
    @MainActor
    @discardableResult
    static func addRoom(named name: String, in context: ModelContext) -> StorageLocation? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let rooms = ((try? context.fetch(FetchDescriptor<StorageLocation>())) ?? []).filter { $0.parent == nil }
        let room = StorageLocation(name: trimmed, kind: "room")
        room.colourName = StorageStyle.nextColour(existingRooms: rooms)
        context.insert(room)
        try? context.save()
        return room
    }

    /// Adds `count` numbered containers (e.g. Binder 1–3) straight into a place.
    @MainActor
    static func addContainers(word: String, count: Int, to parent: StorageLocation, in context: ModelContext) {
        let word = word.trimmingCharacters(in: .whitespaces)
        guard !word.isEmpty, count > 0 else { return }
        let start = StorageBuilderView.nextNumber(for: word, in: parent)
        for number in start..<(start + count) {
            let place = StorageLocation(name: "\(word) \(number)", kind: "container", number: number)
            context.insert(place)
            place.parent = parent
        }
        try? context.save()
    }
}
