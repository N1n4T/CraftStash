import SwiftUI
import SwiftData

/// Stash tab: search bar with category tiles; results as a grid or rows.
struct StashView: View {
    @Query(sort: \Item.name) private var items: [Item]
    @State private var searchText = ""
    @State private var showingImport = false
    var goToStorage: () -> Void = {}

    private var results: [Item] { ItemSearch.filter(items, text: searchText) }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("Welcome to CraftStash", systemImage: "square.grid.2x2")
                    } description: {
                        Text("Bring in your supplies first, or start by setting up where you keep them. You can do the other any time.")
                    } actions: {
                        Button {
                            showingImport = true
                        } label: {
                            Label("Import Tim Holtz inventory", systemImage: "envelope.open")
                        }
                        .buttonStyle(.borderedProminent)
                        Button {
                            goToStorage()
                        } label: {
                            Label("Set up storage", systemImage: "archivebox")
                        }
                        .buttonStyle(.bordered)
                    }
                } else if searchText.isEmpty {
                    CategoryTiles(items: items)
                } else {
                    ItemResults(items: results)
                }
            }
            .navigationTitle("Stash")
            .sheet(isPresented: $showingImport) { TimHoltzImportView() }
            .searchable(text: $searchText, prompt: "Name, code, brand or theme")
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
            .navigationDestination(for: CategoryDef.self) { category in
                CategoryResultsView(category: category)
            }
        }
    }
}

enum ItemSearch {
    /// Every word typed must appear in the name, code, brand, product line, type or themes.
    static func filter(_ items: [Item], text: String) -> [Item] {
        let words = text.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return items }
        return items.filter { item in
            let haystack = ([item.name, item.productCode, item.brand, item.productLine,
                             item.category, item.typeName] + item.themes)
                .joined(separator: " ")
                .lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
    }
}

struct CategoryTiles: View {
    let items: [Item]

    private var counts: [String: Int] {
        Dictionary(grouping: items, by: \.category).mapValues(\.count)
    }

    var body: some View {
        // Count once per redraw, not once per tile.
        let counts = self.counts
        // Categories with items first; empty ones at the end.
        let ordered = Taxonomy.categories.filter { (counts[$0.name] ?? 0) > 0 }
            + Taxonomy.categories.filter { (counts[$0.name] ?? 0) == 0 }
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                ForEach(ordered) { category in
                    let count = counts[category.name] ?? 0
                    NavigationLink(value: category) {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: category.symbol)
                                .font(.title2)
                                .foregroundStyle(.tint)
                            Text(category.name)
                                .font(.headline)
                                .multilineTextAlignment(.leading)
                            Text("\(count) items")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .padding(12)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .opacity(count == 0 ? 0.5 : 1)
                }
            }
            .padding()
        }
    }
}

/// Items in one category, with a filter by type and the same search.
struct CategoryResultsView: View {
    let category: CategoryDef
    @Query private var items: [Item]
    @State private var searchText = ""
    @State private var selectedType: String?

    init(category: CategoryDef) {
        self.category = category
        let name = category.name
        _items = Query(filter: #Predicate<Item> { $0.category == name }, sort: \Item.name)
    }

    private var filtered: [Item] {
        let byType = selectedType.map { type in items.filter { $0.typeName == type } } ?? items
        return ItemSearch.filter(byType, text: searchText)
    }

    var body: some View {
        ItemResults(items: filtered)
            .navigationTitle(category.name)
            .searchable(text: $searchText, prompt: "Search \(category.name.lowercased())")
            .safeAreaInset(edge: .top) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        TypeChip(title: "All", selected: selectedType == nil) { selectedType = nil }
                        ForEach(category.types, id: \.self) { type in
                            TypeChip(title: type, selected: selectedType == type) { selectedType = type }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 6)
                }
                .background(.bar)
            }
    }
}

struct TypeChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(.bordered)
            .tint(selected ? .accentColor : .secondary)
            .controlSize(.small)
    }
}

/// Results as an image grid or as rows; the choice is remembered.
struct ItemResults: View {
    let items: [Item]
    @AppStorage("showAsGrid") private var showAsGrid = true

    var body: some View {
        Group {
            if items.isEmpty {
                ContentUnavailableView.search
            } else if showAsGrid {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)], spacing: 16) {
                        ForEach(items) { item in
                            NavigationLink(value: item) { ItemTile(item: item) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding()
                }
            } else {
                List(items) { item in
                    NavigationLink(value: item) { ItemRow(item: item) }
                }
                .listStyle(.plain)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAsGrid.toggle()
                } label: {
                    Label(showAsGrid ? "Show as rows" : "Show as grid",
                          systemImage: showAsGrid ? "list.bullet" : "square.grid.2x2")
                }
            }
        }
    }
}

struct ItemTile: View {
    let item: Item

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ItemImage(item: item)
                .aspectRatio(1, contentMode: .fit)
            Text(item.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        HStack(spacing: 12) {
            ItemImage(item: item)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .lineLimit(1)
                Text([item.brand, item.productLine].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(item.locationSummary)
                    .font(.caption2)
                    .foregroundStyle(item.needsLocation ? .orange : .secondary)
                    .lineLimit(1)
            }
        }
    }
}

/// Loads the linked product image; shows the category symbol while loading or if there is none.
struct ItemImage: View {
    let item: Item

    var body: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color.white)
            .overlay {
                if let link = item.imageURL, let url = URL(string: link) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFit().padding(4)
                        case .failure:
                            placeholder
                        default:
                            ProgressView()
                        }
                    }
                } else {
                    placeholder
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.quaternary))
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var placeholder: some View {
        Image(systemName: Taxonomy.symbol(for: item.category))
            .font(.title2)
            .foregroundStyle(.tertiary)
    }
}

extension Item {
    var locationSummary: String {
        if stockLines.isEmpty { return "Needs a location" }
        if stockLines.count == 1, let path = stockLines.first?.location?.path { return path }
        return "In \(stockLines.count) places"
    }
}
