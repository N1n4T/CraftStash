import SwiftUI
import SwiftData

/// The one way to add storage: where is it (room or space) › what is it (furniture,
/// or a container on its own) › what's inside. Starting from a room skips the first step.
struct AddStorageFlow: View {
    @Environment(\.dismiss) private var dismiss
    /// Start inside this room or space instead of asking where.
    var startRoom: StorageLocation?

    @State private var path: [Step] = []

    enum Step: Hashable {
        case what(StorageLocation)
        case furniture(StorageLocation, FurnitureType, String)
        case containers(StorageLocation, String)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let startRoom {
                    WhatStep(room: startRoom, path: $path, finish: finish)
                } else {
                    WhereStep(path: $path, finish: finish)
                }
            }
            .navigationDestination(for: Step.self) { step in
                switch step {
                case .what(let room):
                    WhatStep(room: room, path: $path, finish: finish)
                case .furniture(let room, let type, let name):
                    StorageBuilderView(parent: room, furniture: type, customName: name,
                                       embedded: true, onCreated: finish)
                case .containers(let room, let word):
                    ContainersStep(room: room, word: word, finish: finish)
                }
            }
        }
    }

    private func finish() { dismiss() }
}

/// "Craft room › Cube unit 1": where you are in the flow.
struct StorageTrail: View {
    let names: [String]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(names.enumerated()), id: \.offset) { index, name in
                if index > 0 {
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                }
                Text(name)
                    .font(.subheadline.weight(index == names.count - 1 ? .semibold : .regular))
                    .foregroundStyle(index == names.count - 1 ? .primary : .secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// Explains the levels: Room or space › Furniture (optional) › Boxes.
struct StorageLevelsHint: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("Room or space", systemImage: "house")
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                Label("Furniture", systemImage: "square.grid.3x3")
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                Label("Boxes", systemImage: "shippingbox")
            }
            .font(.caption.weight(.medium))
            .labelStyle(.titleAndIcon)
            Text("Furniture is optional: a binder or basket can sit straight in a room.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct StepHeader: View {
    let step: Int
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Step \(step) of 3").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(title).font(.title2.bold()).foregroundStyle(.primary)
        }
        .textCase(nil)
        .padding(.bottom, 4)
    }
}

// MARK: - Step 1: where is it?

private struct WhereStep: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var locations: [StorageLocation]
    @Binding var path: [AddStorageFlow.Step]
    let finish: () -> Void
    @State private var customName = ""

    private static let suggestions = ["Craft room", "Spare bedroom", "Office", "Loft", "Under-stairs cupboard"]

    private var rooms: [StorageLocation] {
        locations.filter { $0.parent == nil }.sorted(by: StorageLocation.displayOrder)
    }

    private var freshSuggestions: [String] {
        let taken = Set(rooms.map { $0.name.lowercased() })
        return Self.suggestions.filter { !taken.contains($0.lowercased()) }
    }

    var body: some View {
        List {
            Section {
                StorageLevelsHint()
            } header: {
                StepHeader(step: 1, title: "Where is it?")
            }

            if !rooms.isEmpty {
                Section("Your rooms and spaces") {
                    ForEach(rooms) { room in
                        Button {
                            path.append(.what(room))
                        } label: {
                            HStack(spacing: 12) {
                                PlaceIcon(place: room)
                                Text(room.name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                    }
                }
            }

            Section {
                ForEach(freshSuggestions, id: \.self) { name in
                    Button {
                        add(name)
                    } label: {
                        Label(name, systemImage: StorageStyle.guessSymbol(name: name, kind: "room"))
                    }
                }
                HStack {
                    TextField("Somewhere else, e.g. Dining room", text: $customName)
                        .submitLabel(.done)
                        .onSubmit { add(customName) }
                    Button("Add") { add(customName) }
                        .disabled(customName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text(rooms.isEmpty ? "Add a room or space" : "Or add a new room or space")
            }
        }
        .navigationTitle("Add storage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private func add(_ name: String) {
        guard let room = StorageSetup.addRoom(named: name, in: context) else { return }
        customName = ""
        path.append(.what(room))
    }
}

// MARK: - Step 2: what is it?

private struct WhatStep: View {
    @Environment(\.dismiss) private var dismiss
    let room: StorageLocation
    @Binding var path: [AddStorageFlow.Step]
    let finish: () -> Void
    @State private var otherFurniture = ""
    @State private var otherContainer = ""

    private static let furniture: [FurnitureType] = [.cubeUnit, .shelvingUnit, .drawerUnit, .wardrobe, .trolley]
    private static let containers = ["Binder", "Box", "Basket", "Folder"]

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    PlaceIcon(place: room, size: 28)
                    StorageTrail(names: [room.name])
                }
            } header: {
                StepHeader(step: 2, title: "What's in \(room.name)?")
            }

            Section {
                ForEach(Self.furniture) { type in
                    Button {
                        path.append(.furniture(room, type, ""))
                    } label: {
                        Label(type.rawValue, systemImage: StorageStyle.guessSymbol(name: type.rawValue, kind: "furniture"))
                    }
                }
                HStack {
                    TextField("Other furniture, e.g. Ink trolley", text: $otherFurniture)
                    Button("Next") { path.append(.furniture(room, .other, otherFurniture.trimmingCharacters(in: .whitespaces))) }
                        .disabled(otherFurniture.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Furniture")
            } footer: {
                Text("Next you'll say what's inside it: shelves, drawers or boxes.")
            }

            Section {
                ForEach(Self.containers, id: \.self) { word in
                    Button {
                        path.append(.containers(room, word))
                    } label: {
                        Label(word, systemImage: StorageStyle.guessSymbol(name: word, kind: "container"))
                    }
                }
                HStack {
                    TextField("Something else, e.g. Jar", text: $otherContainer)
                    Button("Next") { path.append(.containers(room, otherContainer.trimmingCharacters(in: .whitespaces))) }
                        .disabled(otherContainer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: {
                Text("Or a container on its own")
            } footer: {
                Text("For things kept straight in the room, like a binder on the desk.")
            }
        }
        .navigationTitle("Add storage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done for now") { finish() }
            }
        }
    }
}

// MARK: - Step 3 for containers: how many?

private struct ContainersStep: View {
    @Environment(\.modelContext) private var context
    let room: StorageLocation
    let word: String
    let finish: () -> Void
    @State private var count = 1

    private var range: String {
        let start = StorageBuilderView.nextNumber(for: word, in: room)
        return count == 1 ? "\(word) \(start)" : "\(word) \(start)–\(start + count - 1)"
    }

    var body: some View {
        Form {
            Section {
                StorageTrail(names: [room.name, range])
            } header: {
                StepHeader(step: 3, title: "How many?")
            }
            Section {
                Stepper("\(count) \(count == 1 ? word.lowercased() : word.lowercased() + "s")", value: $count, in: 1...50)
            } footer: {
                Text("They're numbered for you, e.g. \(range). You can rename any of them later.")
            }
        }
        .navigationTitle("Add storage")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create") {
                    StorageSetup.addContainers(word: word, count: count, to: room, in: context)
                    finish()
                }
            }
        }
    }
}
