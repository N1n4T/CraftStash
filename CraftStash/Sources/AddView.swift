import SwiftUI
import SwiftData
import UniformTypeIdentifiers

/// Add tab. General ways to add come first (most are on the way; see the roadmap),
/// then imports for particular brands.
struct AddView: View {
    @State private var showingImport = false
    @State private var addingItem = false
    /// What you've added this visit, newest first, so you can see it worked.
    @State private var justAdded: [Item] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        addingItem = true
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Add an item").font(.headline)
                                Text("Type its name, pick a category, add a photo if you like.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "plus.circle.fill").font(.title2)
                        }
                        .padding(.vertical, 4)
                    }
                }

                if !justAdded.isEmpty {
                    Section("Just added") {
                        ForEach(justAdded) { item in
                            NavigationLink(value: item) { ItemRow(item: item) }
                        }
                    }
                }

                Section {
                    ComingSoonRow(title: "Photograph a pile",
                                  detail: "Snap several supplies at once; the app identifies each one.",
                                  symbol: "camera.viewfinder")
                    ComingSoonRow(title: "Import from your inbox",
                                  detail: "Finds your past order confirmations. Outlook and Hotmail first.",
                                  symbol: "tray.and.arrow.down")
                    ComingSoonRow(title: "Search by name",
                                  detail: "Type a product name and pick it from the results.",
                                  symbol: "magnifyingglass")
                    ComingSoonRow(title: "Add a whole container",
                                  detail: "Everything in one drawer or box in one go.",
                                  symbol: "square.stack.3d.up")
                } header: {
                    Text("Faster ways to add")
                }

                Section {
                    Button {
                        showingImport = true
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Tim Holtz")
                                Text("Import your Tim Holtz product inventory")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "envelope.open")
                        }
                    }
                } header: {
                    Text("Brand imports")
                } footer: {
                    Text("For now this reads the inventory email you saved from outlook.com. Signing in to the Tim Holtz website to import directly is coming.")
                }
            }
            .navigationTitle("Add")
            .sheet(isPresented: $showingImport) {
                TimHoltzImportView()
            }
            .sheet(isPresented: $addingItem) {
                AddItemView { item in justAdded.insert(item, at: 0) }
            }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
        }
    }
}

/// A way of adding that isn't built yet, shown so you know it's coming.
private struct ComingSoonRow: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                    Text("Coming soon")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.quaternary, in: Capsule())
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: symbol)
        }
        .foregroundStyle(.secondary)
    }
}

/// Pick the email, preview what will be added, then import.
struct TimHoltzImportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var pickingFile = false
    @State private var products: [ImportedProduct] = []
    @State private var errorMessage: String?
    @State private var isImporting = false
    @State private var importDone = 0
    @State private var importedCount: Int?

    // Worked out once when the file is read, not on every redraw.
    @State private var newProducts: [ImportedProduct] = []
    @State private var countsByCategory: [CategoryCount] = []
    @State private var reviewCount = 0

    struct CategoryCount: Identifiable {
        let name: String
        let count: Int
        var id: String { name }
    }

    /// Compares the email with what's already in the stash, and counts by category.
    private func computePreview() {
        let existing = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let keys = Set(existing.map(\.matchKey))
        var seen = Set<String>()
        let fresh = products.filter { p in
            let key = Item.makeMatchKey(code: p.code, name: p.name)
            guard !keys.contains(key), !seen.contains(key) else { return false }
            seen.insert(key)
            return true
        }
        var counts: [String: Int] = [:]
        var review = 0
        for p in fresh {
            let mapped = TimHoltzMapping.map(brand: p.brand, line: p.line)
            counts[mapped.category, default: 0] += 1
            if mapped.needsReview { review += 1 }
        }
        newProducts = fresh
        countsByCategory = counts
            .map { CategoryCount(name: $0.key, count: $0.value) }
            .sorted { $0.count > $1.count }
        reviewCount = review
    }

    var body: some View {
        NavigationStack {
            Group {
                if isImporting {
                    VStack(spacing: 16) {
                        ProgressView(value: Double(importDone), total: Double(max(newProducts.count, 1)))
                        Text("Importing \(importDone) of \(newProducts.count)…")
                            .font(.headline)
                        Text("You can keep the app open; this takes a few seconds.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(32)
                } else if let importedCount {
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
                        .disabled(isImporting)
                }
            }
            .interactiveDismissDisabled(isImporting)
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
                    computePreview()
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Saves in batches, pausing between them so the screen can show progress
    /// instead of appearing frozen.
    private func importAll() {
        let toAdd = newProducts
        importDone = 0
        isImporting = true
        Task {
            for (index, p) in toAdd.enumerated() {
                context.insert(makeItem(from: p))
                if (index + 1) % 150 == 0 {
                    try? context.save()
                    importDone = index + 1
                    try? await Task.sleep(for: .milliseconds(15))
                }
            }
            try? context.save()
            importDone = toAdd.count
            isImporting = false
            importedCount = toAdd.count
        }
    }

    private func makeItem(from p: ImportedProduct) -> Item {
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
        ColourGuesser.fill(item)
        return item
    }
}
