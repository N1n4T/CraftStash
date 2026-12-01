import SwiftUI
import SwiftData

/// One kind of storage inside a piece of furniture, e.g. "4 shelves, each holding 3 boxes".
struct StorageGroupSpec: Identifiable {
    let id = UUID()
    var word: String
    var count: Int
    var holdsWord: String = "Box"
    var holdsCount: Int = 0
}

enum FurnitureType: String, CaseIterable, Identifiable {
    case cubeUnit = "Cube unit"
    case shelvingUnit = "Shelving unit"
    case wallRack = "Wall rack"
    case wardrobe = "Wardrobe"
    case drawerUnit = "Drawer unit"
    case trolley = "Trolley"
    case other = "Other"

    var id: String { rawValue }

    /// Sensible starting points; you change the numbers to match your own.
    var defaultGroups: [StorageGroupSpec] {
        switch self {
        case .cubeUnit:
            return [StorageGroupSpec(word: "Box", count: 8)]
        case .shelvingUnit:
            return [StorageGroupSpec(word: "Shelf", count: 4)]
        case .wallRack:
            return [StorageGroupSpec(word: "Row", count: 6)]
        case .wardrobe:
            return [StorageGroupSpec(word: "Shelf", count: 4, holdsWord: "Box", holdsCount: 3),
                    StorageGroupSpec(word: "Drawer", count: 4)]
        case .drawerUnit:
            return [StorageGroupSpec(word: "Drawer", count: 6)]
        case .trolley:
            return [StorageGroupSpec(word: "Tier", count: 3)]
        case .other:
            return [StorageGroupSpec(word: "Shelf", count: 2)]
        }
    }
}

/// Adds furniture to a room, or adds storage inside furniture or a section,
/// creating every numbered shelf, drawer and box in one go.
struct StorageBuilderView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let parent: StorageLocation
    /// Shown as a step inside the "Add storage" flow (no sheet of its own).
    var embedded = false
    /// Called after creating, instead of closing the sheet.
    var onCreated: (() -> Void)?

    @State private var furnitureType: FurnitureType
    /// Your own name for the furniture; empty means use the suggestion.
    @State private var customName: String
    @State private var groups: [StorageGroupSpec]

    private static let words = ["Shelf", "Drawer", "Box", "Tier", "Row", "Basket", "Crate", "Bin", "Binder", "Folder", "Pocket"]

    init(parent: StorageLocation, furniture: FurnitureType = .cubeUnit, customName: String = "",
         embedded: Bool = false, onCreated: (() -> Void)? = nil) {
        self.parent = parent
        self.embedded = embedded
        self.onCreated = onCreated
        _furnitureType = State(initialValue: furniture)
        _customName = State(initialValue: customName)
        _groups = State(initialValue: parent.kind == "room"
                        ? furniture.defaultGroups
                        : [StorageGroupSpec(word: "Box", count: 4)])
    }

    private var addingFurniture: Bool { parent.kind == "room" }

    private var furnitureBaseName: String {
        furnitureType == .other ? "Furniture" : furnitureType.rawValue
    }

    /// The suggested name, e.g. "Trolley 2".
    private var suggestedName: String {
        "\(furnitureBaseName) \(Self.nextNumber(for: furnitureBaseName, in: parent))"
    }

    /// Your name if you typed one, otherwise the suggestion.
    private var furnitureName: String {
        let trimmed = customName.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? suggestedName : trimmed
    }

    private var activeGroups: [StorageGroupSpec] {
        groups.filter { $0.count > 0 && !$0.word.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    private var placeCount: Int {
        activeGroups.reduce(addingFurniture ? 1 : 0) { $0 + $1.count * (1 + $1.holdsCount) }
    }

    private var summary: String {
        let inside = activeGroups.map { g -> String in
            let host = addingFurniture ? nil : parent
            let start = host.map { Self.nextNumber(for: g.word, in: $0) } ?? 1
            let range = g.count == 1 ? "\(g.word) \(start)" : "\(g.word) \(start)–\(start + g.count - 1)"
            return g.holdsCount > 0 ? "\(range), each with \(g.holdsWord) 1–\(g.holdsCount)" : range
        }
        let head = addingFurniture ? furnitureName : parent.name
        if inside.isEmpty { return head }
        return head + ": " + inside.joined(separator: "; ")
    }

    var body: some View {
        if embedded {
            form
        } else {
            NavigationStack {
                form
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }
                        }
                    }
            }
        }
    }

    private var form: some View {
            Form {
                if embedded {
                    Section {
                        StorageTrail(names: [parent.name, furnitureName])
                    } header: {
                        StepHeader(step: 3, title: "What's inside?")
                    }
                }
                if addingFurniture {
                    Section {
                        Picker("Type", selection: $furnitureType) {
                            ForEach(FurnitureType.allCases) { Text($0.rawValue).tag($0) }
                        }
                        LabeledContent("Name") {
                            TextField("Name", text: $customName, prompt: Text(suggestedName))
                                .multilineTextAlignment(.trailing)
                        }
                    } header: {
                        Text("Furniture")
                    } footer: {
                        Text("Call it anything, e.g. Ink trolley or Big blue unit. Leave it blank to use the suggestion.")
                    }
                }

                ForEach($groups) { $group in
                    Section {
                        WordField(title: "What's inside", text: $group.word, words: Self.words)
                        Stepper("How many: \(group.count)", value: $group.count, in: 0...50)
                        Stepper(group.holdsCount == 0
                                ? "Each holds nothing else"
                                : "Each holds \(group.holdsCount)",
                                value: $group.holdsCount, in: 0...20)
                        if group.holdsCount > 0 {
                            WordField(title: "Held inside each", text: $group.holdsWord, words: Self.words)
                        }
                    } header: {
                        Text("Inside")
                    } footer: {
                        if group.count == 0 { Text("Set to 0 to leave this out.") }
                    }
                }

                Section {
                    Button {
                        groups.append(StorageGroupSpec(word: "Drawer", count: 2))
                    } label: {
                        Label("Add another kind of storage inside", systemImage: "plus")
                    }
                }

                Section("Will create \(placeCount) places") {
                    Text(summary)
                }
            }
            .navigationTitle(addingFurniture ? "What's inside?" : "Add inside \(parent.name)")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: furnitureType) { _, newType in
                groups = newType.defaultGroups
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }
                        .disabled(placeCount == 0)
                }
            }
    }

    private func create() {
        let host: StorageLocation
        if addingFurniture {
            let name = furnitureName
            // Keep a number only if the name ends in one, e.g. "Trolley 2".
            let number = name.split(separator: " ").last.flatMap { Int($0) }
            host = makePlace(name: name, kind: "furniture", number: number, parent: parent)
        } else {
            host = parent
        }
        for group in activeGroups {
            let word = group.word.trimmingCharacters(in: .whitespaces)
            let holdsWord = group.holdsWord.trimmingCharacters(in: .whitespaces)
            let start = Self.nextNumber(for: word, in: host)
            for offset in 0..<group.count {
                let number = start + offset
                let holds = group.holdsCount > 0 && !holdsWord.isEmpty
                let place = makePlace(name: "\(word) \(number)", kind: holds ? "section" : "container",
                                      number: number, parent: host)
                if holds {
                    for inner in 1...group.holdsCount {
                        _ = makePlace(name: "\(holdsWord) \(inner)", kind: "container", number: inner, parent: place)
                    }
                }
            }
        }
        try? context.save()
        if let onCreated { onCreated() } else { dismiss() }
    }

    /// Insert first, then attach to the parent, so SwiftData links them in the same context.
    private func makePlace(name: String, kind: String, number: Int?, parent: StorageLocation) -> StorageLocation {
        let place = StorageLocation(name: name, kind: kind, number: number)
        context.insert(place)
        place.parent = parent
        return place
    }

    /// The next free number for a word among a place's children, e.g. "Box" after Box 1–8 → 9.
    static func nextNumber(for word: String, in host: StorageLocation) -> Int {
        let prefix = word.lowercased() + " "
        let used = host.children.compactMap { child -> Int? in
            let name = child.name.lowercased()
            guard name.hasPrefix(prefix) else { return nil }
            return Int(name.dropFirst(prefix.count))
        }
        return (used.max() ?? 0) + 1
    }
}

/// A text field with a menu of common words.
private struct WordField: View {
    let title: String
    @Binding var text: String
    let words: [String]

    var body: some View {
        HStack {
            TextField(title, text: $text)
            Menu {
                ForEach(words, id: \.self) { word in
                    Button(word) { text = word }
                }
            } label: {
                Image(systemName: "chevron.down.circle")
            }
        }
    }
}
