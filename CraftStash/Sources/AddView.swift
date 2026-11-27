import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Add tab. This first slice has the Tim Holtz import; Google Lens and typed
/// search come in the next slice.
struct AddView: View {
    @State private var showingImport = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showingImport = true
                    } label: {
                        Label("Import Tim Holtz inventory", systemImage: "envelope.open")
                    }
                } footer: {
                    Text("Pick the .eml file you downloaded from outlook.com.")
                }
                Section("Coming next") {
                    Label("Search with Google Lens", systemImage: "camera.viewfinder")
                        .foregroundStyle(.secondary)
                    Label("Typed search", systemImage: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    Label("Bulk add a container", systemImage: "square.stack.3d.up")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Add")
            .sheet(isPresented: $showingImport) {
                TimHoltzImportView()
            }
        }
    }
}

/// Pick the email, preview what will be added, then import.
struct TimHoltzImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var existingItems: [Item]

    @State private var pickingFile = false
    @State private var products: [ImportedProduct] = []
    @State private var errorMessage: String?
    @State private var isImporting = false
    @State private var importedCount: Int?

    private var existingKeys: Set<String> { Set(existingItems.map(\.matchKey)) }

    private var newProducts: [ImportedProduct] {
        let keys = existingKeys
        var seen = Set<String>()
        return products.filter { p in
            let key = Item.makeMatchKey(code: p.code, name: p.name)
            guard !keys.contains(key), !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
    }

    private struct CategoryCount: Identifiable {
        let name: String
        let count: Int
        var id: String { name }
    }

    private var countsByCategory: [CategoryCount] {
        var counts: [String: Int] = [:]
        for p in newProducts {
            counts[TimHoltzMapping.map(brand: p.brand, line: p.line).category, default: 0] += 1
        }
        return counts
            .map { CategoryCount(name: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
    }

    private var reviewCount: Int {
        newProducts.filter { TimHoltzMapping.map(brand: $0.brand, line: $0.line).needsReview }.count
    }

    var body: some View {
        NavigationStack {
            Group {
                if let importedCount {
                    ContentUnavailableView {
                        Label("Imported \(importedCount) items", systemImage: "checkmark.circle")
                    } description: {
                        Text("They're in your stash, and on Needs a location in the To do tab, ready to put away.")
                    } actions: {
                        Button("Done") { dismiss() }
                            .buttonStyle(.borderedProminent)
                    }
                } else if let errorMessage {
                    ContentUnavailableView {
                        Label("Couldn't read that file", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(errorMessage)
                    } actions: {
                        Button("Choose another file") { pickingFile = true }
                    }
                } else if products.isEmpty {
                    ContentUnavailableView {
                        Label("Choose the inventory email", systemImage: "envelope")
                    } description: {
                        Text("The .eml file you downloaded from outlook.com.")
                    } actions: {
                        Button("Choose file") { pickingFile = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    preview
                }
            }
            .navigationTitle("Tim Holtz import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .fileImporter(isPresented: $pickingFile,
                          allowedContentTypes: [.emailMessage, .data]) { result in
                load(result)
            }
            .task {
                // A file copied into the app's own folder is used straight away.
                if let copied = Self.copiedEmailFile() {
                    load(.success(copied))
                    return
                }
                // Otherwise open the file picker once the sheet has finished appearing.
                try? await Task.sleep(for: .milliseconds(400))
                if products.isEmpty { pickingFile = true }
            }
        }
    }

    /// An .eml file placed in the app's Documents folder (for example copied
    /// there on a Mac while testing in the simulator).
    private static func copiedEmailFile() -> URL? {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let files = try? FileManager.default.contentsOfDirectory(at: documents, includingPropertiesForKeys: nil)
        else { return nil }
        return files
            .filter { $0.pathExtension.lowercased() == "eml" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .last
    }

    private var preview: some View {
        List {
            Section {
                LabeledContent("Found in the email", value: "\(products.count)")
                LabeledContent("Already in your stash", value: "\(products.count - newProducts.count)")
                LabeledContent("To import", value: "\(newProducts.count)")
                if reviewCount > 0 {
                    LabeledContent("Category to check", value: "\(reviewCount)")
                }
            } footer: {
                Text("Each item comes in with quantity 1 and no location yet. Items whose category is a best guess go on Needs details so you can check them.")
            }
            Section {
                Button {
                    importAll()
                } label: {
                    if isImporting {
                        ProgressView()
                    } else {
                        Text("Import \(newProducts.count) items")
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(newProducts.isEmpty || isImporting)
                .listRowBackground(Color.clear)
            }
            Section("By category") {
                ForEach(countsByCategory) { entry in
                    LabeledContent {
                        Text("\(entry.count)")
                    } label: {
                        Label(entry.name, systemImage: Taxonomy.symbol(for: entry.name))
                    }
                }
            }
        }
    }

    private func load(_ result: Result<URL, Error>) {
        switch result {
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let parsed = TimHoltzEmailParser.parse(data: data)
                if parsed.isEmpty {
                    errorMessage = "No products were found. Make sure it's the inventory email saved as an .eml file."
                } else {
                    errorMessage = nil
                    products = parsed
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func importAll() {
        isImporting = true
        let toAdd = newProducts
        for p in toAdd {
            let mapped = TimHoltzMapping.map(brand: p.brand, line: p.line)
            let item = Item(
                name: p.name,
                brand: mapped.brand,
                productLine: mapped.productLine,
                category: mapped.category,
                typeName: mapped.type,
                productCode: p.code,
                themes: ThemeSuggester.suggest(for: p.name),
                imageURL: p.imageURL,
                productPageURL: p.productURL,
                source: "Tim Holtz import",
                needsDetails: mapped.needsReview || p.code.isEmpty || p.code == "0"
            )
            context.insert(item)
        }
        try? context.save()
        isImporting = false
        importedCount = toAdd.count
    }
}
