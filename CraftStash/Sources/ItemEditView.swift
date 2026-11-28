import SwiftUI
import SwiftData

/// Edit an item's details. Changes are kept in a copy until you tap Save,
/// so Cancel always leaves the item as it was.
struct ItemEditView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let item: Item

    @State private var name: String
    @State private var brand: String
    @State private var productLine: String
    @State private var productCode: String
    @State private var category: String
    @State private var typeName: String
    @State private var colourName: String
    @State private var colourFamily: String
    @State private var themes: [String]
    @State private var newTheme = ""

    init(item: Item) {
        self.item = item
        _name = State(initialValue: item.name)
        _brand = State(initialValue: item.brand)
        _productLine = State(initialValue: item.productLine)
        _productCode = State(initialValue: item.productCode)
        _category = State(initialValue: item.category)
        _typeName = State(initialValue: item.typeName)
        _colourName = State(initialValue: item.colourName ?? "")
        _colourFamily = State(initialValue: item.colourFamily ?? "")
        _themes = State(initialValue: item.themes)
    }

    private var unusedThemes: [String] {
        ThemeSuggester.allThemes.filter { !themes.contains($0) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $name)
                    TextField("Brand", text: $brand)
                    TextField("Product line, e.g. Distress Oxide", text: $productLine)
                    TextField("Product code", text: $productCode)
                }

                Section("Category") {
                    CategoryTypePicker(category: $category, typeName: $typeName)
                }

                Section("Colour") {
                    TextField("Colour name, e.g. Faded Jeans", text: $colourName)
                    Picker("Colour family", selection: $colourFamily) {
                        Text("None").tag("")
                        ForEach(Taxonomy.colourFamilies, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section("Themes") {
                    ForEach(themes, id: \.self) { Text($0) }
                        .onDelete { themes.remove(atOffsets: $0) }
                    HStack {
                        TextField("Add a theme", text: $newTheme)
                            .onSubmit(addTheme)
                        if !unusedThemes.isEmpty {
                            Menu {
                                ForEach(unusedThemes, id: \.self) { theme in
                                    Button(theme) { themes.append(theme) }
                                }
                            } label: {
                                Image(systemName: "chevron.down.circle")
                            }
                        }
                        Button("Add", action: addTheme)
                            .disabled(newTheme.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .navigationTitle("Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func addTheme() {
        let theme = newTheme.trimmingCharacters(in: .whitespaces)
        guard !theme.isEmpty, !themes.contains(theme) else { return }
        themes.append(theme)
        newTheme = ""
    }

    private func save() {
        item.name = name.trimmingCharacters(in: .whitespaces)
        item.brand = brand.trimmingCharacters(in: .whitespaces)
        item.productLine = productLine.trimmingCharacters(in: .whitespaces)
        item.productCode = productCode.trimmingCharacters(in: .whitespaces)
        item.category = category
        item.typeName = typeName
        item.colourName = colourName.isEmpty ? nil : colourName
        item.colourFamily = colourFamily.isEmpty ? nil : colourFamily
        item.themes = themes
        // You've looked at it, so it no longer needs checking.
        item.needsDetails = false
        try? context.save()
        dismiss()
    }
}

/// Category and type pickers; the type list follows the chosen category.
struct CategoryTypePicker: View {
    @Binding var category: String
    @Binding var typeName: String

    private var types: [String] {
        Taxonomy.categories.first { $0.name == category }?.types ?? []
    }

    var body: some View {
        Picker("Category", selection: $category) {
            ForEach(Taxonomy.categories) { Text($0.name).tag($0.name) }
        }
        .onChange(of: category) { _, _ in
            if !types.contains(typeName) { typeName = types.first ?? "" }
        }
        Picker("Type", selection: $typeName) {
            ForEach(types, id: \.self) { Text($0).tag($0) }
        }
    }
}

/// Change the category of every item in a product line at once.
struct GroupCategoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let group: ItemGroup

    @State private var category: String
    @State private var typeName: String

    init(group: ItemGroup) {
        self.group = group
        _category = State(initialValue: group.items.first?.category ?? Taxonomy.categories[0].name)
        _typeName = State(initialValue: group.items.first?.typeName ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    CategoryTypePicker(category: $category, typeName: $typeName)
                } footer: {
                    Text("Applies to all \(group.items.count) items in \(group.title). You can still change single items afterwards.")
                }
            }
            .navigationTitle("Change category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        for item in group.items {
                            item.category = category
                            item.typeName = typeName
                            item.needsDetails = false
                        }
                        try? context.save()
                        dismiss()
                    }
                }
            }
        }
    }
}
