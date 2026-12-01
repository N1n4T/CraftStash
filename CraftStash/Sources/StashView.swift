import SwiftUI
import SwiftData

/// Stash tab: search bar with category tiles; results as a grid or rows.
struct StashView: View {
    @Query(sort: \Item.name) private var items: [Item]
    @State private var searchText = ""
    @State private var showingImport = false
    @State private var showingShoppingList = false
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
                    StashHome(items: items)
                } else {
                    ItemResults(items: results)
                }
            }
            .navigationTitle("Stash")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { ShoppingListButton(showing: $showingShoppingList) }
            }
            .sheet(isPresented: $showingImport) { TimHoltzImportView() }
            .sheet(isPresented: $showingShoppingList) { ShoppingListView() }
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

/// Category tiles with counts, shown under the home sections.
struct CategoryGrid: View {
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
        Group {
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
            .padding(.horizontal)
        }
    }
}

/// How a category's items are grouped when you browse it.
enum BrowseGrouping: String, CaseIterable, Identifiable {
    case colour, theme, brandLine, type, none
    var id: String { rawValue }

    var title: String {
        switch self {
        case .colour: "Colour"
        case .theme: "Theme"
        case .brandLine: "Brand and range"
        case .type: "Type"
        case .none: "No grouping"
        }
    }

    /// A sensible starting point for each category; you can change it and it's remembered.
    static func defaultFor(_ category: String) -> BrowseGrouping {
        switch category {
        case "Inks", "Paints and colour": .colour
        case "Stamps", "Stencils and masks", "Dies and embossing", "Paper and cardstock", "Ephemera and stickers": .theme
        default: .type
        }
    }

    func groups(_ items: [Item], category: CategoryDef) -> [BrowseGroup] {
        switch self {
        case .colour:
            let notSet = "Colour not set"
            let byKey = Dictionary(grouping: items) { $0.colourFamily ?? notSet }
            return (Taxonomy.colourFamilies + [notSet]).compactMap { key in
                byKey[key].map { BrowseGroup(title: key, items: $0) }
            }
        case .theme:
            let noTheme = "No theme yet"
            var byTheme: [String: [Item]] = [:]
            for item in items {
                // An item with two themes appears under both.
                for theme in item.themes.isEmpty ? [noTheme] : item.themes {
                    byTheme[theme, default: []].append(item)
                }
            }
            let themes = byTheme.keys.filter { $0 != noTheme }.sorted()
            return (themes + [noTheme]).compactMap { key in
                byTheme[key].map { BrowseGroup(title: key, items: $0) }
            }
        case .brandLine:
            let byKey = Dictionary(grouping: items) { item in
                [item.brand, item.productLine].filter { !$0.isEmpty }.joined(separator: " · ")
            }
            return byKey.keys.sorted().map { BrowseGroup(title: $0.isEmpty ? "Brand not set" : $0, items: byKey[$0]!) }
        case .type:
            let byKey = Dictionary(grouping: items, by: \.typeName)
            let order = category.types + byKey.keys.filter { !category.types.contains($0) }.sorted()
            return order.compactMap { key in byKey[key].map { BrowseGroup(title: key, items: $0) } }
        case .none:
            return items.isEmpty ? [] : [BrowseGroup(title: "", items: items)]
        }
    }
}

struct BrowseGroup: Identifiable {
    let title: String
    let items: [Item]
    var id: String { title }
}

/// Items in one category, grouped the way that suits it, with a filter by type and the same search.
struct CategoryResultsView: View {
    let category: CategoryDef
    @Query private var items: [Item]
    @State private var searchText = ""
    @State private var selectedType: String?
    @AppStorage private var groupingRaw: String

    init(category: CategoryDef) {
        self.category = category
        let name = category.name
        _items = Query(filter: #Predicate<Item> { $0.category == name }, sort: \Item.name)
        _groupingRaw = AppStorage(wrappedValue: BrowseGrouping.defaultFor(name).rawValue,
                                  "browse.groupBy.\(name)")
    }

    private var grouping: BrowseGrouping { BrowseGrouping(rawValue: groupingRaw) ?? .defaultFor(category.name) }

    private var filtered: [Item] {
        let byType = selectedType.map { type in items.filter { $0.typeName == type } } ?? items
        return ItemSearch.filter(byType, text: searchText)
    }

    var body: some View {
        GroupedItemResults(groups: grouping.groups(filtered, category: category))
            .navigationTitle(category.name)
            .searchable(text: $searchText, prompt: "Search \(category.name.lowercased())")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Group by", selection: $groupingRaw) {
                            ForEach(BrowseGrouping.allCases) { option in
                                Text(option.title).tag(option.rawValue)
                            }
                        }
                    } label: {
                        Label("Group by", systemImage: "rectangle.3.group")
                    }
                }
            }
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

/// Like ItemResults, but with a heading for each group.
struct GroupedItemResults: View {
    let groups: [BrowseGroup]
    @AppStorage("showAsGrid") private var showAsGrid = true

    var body: some View {
        Group {
            if groups.isEmpty {
                ContentUnavailableView.search
            } else if showAsGrid {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 12)],
                              spacing: 16, pinnedViews: .sectionHeaders) {
                        ForEach(groups) { group in
                            Section {
                                ForEach(group.items) { item in
                                    NavigationLink(value: item) { ItemTile(item: item) }
                                        .buttonStyle(.plain)
                                }
                            } header: {
                                if !group.title.isEmpty {
                                    GroupHeader(group: group)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                }
            } else {
                List {
                    ForEach(groups) { group in
                        Section {
                            ForEach(group.items) { item in
                                NavigationLink(value: item) { ItemRow(item: item) }
                            }
                        } header: {
                            if !group.title.isEmpty {
                                Text("\(group.title) · \(group.items.count)")
                            }
                        }
                    }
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

private struct GroupHeader: View {
    let group: BrowseGroup

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(group.title).font(.headline)
            Text("\(group.items.count)").font(.subheadline).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.vertical, 6)
        .background(.background)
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
                if let data = item.photoData, let photo = UIImage(data: data) {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else if let link = item.imageURL, let url = URL(string: link) {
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
