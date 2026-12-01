import SwiftUI
import SwiftData
import PhotosUI

/// Add one item by hand: name and category, plus whatever else you know.
/// Themes and colour family are filled in from the name if you leave them.
struct AddItemView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Item.name) private var items: [Item]

    var onAdded: (Item) -> Void = { _ in }

    @State private var name = ""
    @State private var brand = ""
    @State private var productLine = ""
    @State private var category = "Inks"
    @State private var typeName = "Ink pads"
    @State private var colourFamily = ""
    @State private var quantity = 1
    @State private var photoItem: PhotosPickerItem?
    @State private var photoData: Data?

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    /// Things you may already own with a similar name, so you don't add a duplicate.
    private var possibleDuplicates: [Item] {
        guard trimmedName.count >= 3 else { return [] }
        return Array(ItemSearch.filter(items, text: trimmedName).prefix(3))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Group {
                                if let photoData, let image = UIImage(data: photoData) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                } else {
                                    VStack(spacing: 4) {
                                        Image(systemName: "camera").font(.title2)
                                        Text("Photo").font(.caption)
                                    }
                                    .foregroundStyle(.tint)
                                }
                            }
                            .frame(width: 84, height: 84)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(photoData == nil ? "Add a photo" : "Change photo")

                        VStack(alignment: .leading) {
                            TextField("Name, e.g. Faded Jeans ink pad", text: $name, axis: .vertical)
                                .font(.headline)
                            TextField("Brand (optional)", text: $brand)
                                .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 4)
                } footer: {
                    if !possibleDuplicates.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Already in your stash:").bold()
                            ForEach(possibleDuplicates) { item in
                                Text("• \(item.name)\(item.brand.isEmpty ? "" : " (\(item.brand))")")
                            }
                        }
                        .foregroundStyle(.orange)
                    }
                }

                Section("Category") {
                    CategoryTypePicker(category: $category, typeName: $typeName)
                }

                Section {
                    TextField("Product line, e.g. Distress Oxide", text: $productLine)
                    Picker("Colour family", selection: $colourFamily) {
                        Text("Work it out from the name").tag("")
                        ForEach(Taxonomy.colourFamilies, id: \.self) { Text($0).tag($0) }
                    }
                    Stepper("How many: \(quantity)", value: $quantity, in: 1...999)
                } header: {
                    Text("More details (optional)")
                }
            }
            .navigationTitle("Add an item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onChange(of: photoItem) { _, newItem in
                Task {
                    guard let data = try? await newItem?.loadTransferable(type: Data.self) else { return }
                    photoData = PhotoShrinker.jpeg(from: data)
                }
            }
        }
    }

    private func save() {
        let item = Item(
            name: trimmedName,
            brand: brand.trimmingCharacters(in: .whitespaces),
            productLine: productLine.trimmingCharacters(in: .whitespaces),
            category: category,
            typeName: typeName,
            productCode: "",
            themes: ThemeSuggester.suggest(for: trimmedName),
            source: "Added by hand",
            quantity: quantity
        )
        item.photoData = photoData
        if !colourFamily.isEmpty {
            item.colourFamily = colourFamily
        } else {
            ColourGuesser.fill(item)
        }
        context.insert(item)
        try? context.save()
        onAdded(item)
        dismiss()
    }
}

/// Keeps photos small: at most 1200 px on the long side, saved as JPEG.
enum PhotoShrinker {
    static func jpeg(from data: Data, maxSide: CGFloat = 1200) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}
