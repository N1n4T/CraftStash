import SwiftUI
import SwiftData

/// Inspire tab: the app opens here. Everything comes from your own stash for now;
/// curated tutorials and new launches arrive in a later iteration (see roadmap).
struct InspireView: View {
    @Query(sort: \Item.name) private var items: [Item]
    @State private var webPage: WebPage?

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView("Nothing to inspire you yet",
                                           systemImage: "sparkles",
                                           description: Text("Add your supplies on the Add tab, and ideas from your own stash will appear here."))
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 32) {
                            TodaysPicksSection(items: items)
                            ChallengeSection(items: items, webPage: $webPage)
                            ColourStorySection(items: items, webPage: $webPage)
                            ThemeOfTheDaySection(items: items, webPage: $webPage)
                            VideoPreviewSection(webPage: $webPage)
                            GoesWellTogetherSection()
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("Inspire")
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
            .inAppBrowser($webPage)
        }
    }
}

/// A number that's the same all day, so daily sections don't change each time you look.
enum Daily {
    static var today: String { Date().formatted(.iso8601.year().month().day()) }

    /// Stable across launches (Swift's hashValue isn't), different for each `salt`.
    static func seed(_ salt: String, offset: Int = 0) -> UInt64 {
        (today + salt + String(offset)).utf8.reduce(1469598103934665603) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }
}

/// A card-shaped background shared by the Inspire sections.
private struct InspireCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)
    }
}

private struct FindIdeasButton: View {
    let query: String
    @Binding var page: WebPage?

    var body: some View {
        FindIdeasMenu(query: query, page: $page) {
            Label("Find ideas", systemImage: "lightbulb")
                .font(.subheadline.weight(.medium))
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
    }
}

// MARK: - Small challenge

/// A small make for today, using three of today's picks.
struct ChallengeSection: View {
    let items: [Item]
    @Binding var webPage: WebPage?
    @AppStorage("todaysPicks.keys") private var pickedKeys = ""

    private static let makes = [
        ("tag", "Make a tag"),
        ("card", "Make a card"),
        ("art journal page", "Fill an art journal page"),
        ("artist trading card", "Make an artist trading card"),
        ("mini canvas", "Decorate a mini canvas"),
        ("bookmark", "Make a bookmark"),
    ]

    private var picks: [Item] {
        let byKey = Dictionary(items.map { ($0.matchKey, $0) }, uniquingKeysWith: { a, _ in a })
        return pickedKeys.split(separator: "\n").compactMap { byKey[String($0)] }
    }

    var body: some View {
        let use = Array(picks.prefix(3))
        var rng = SeededGenerator(seed: Daily.seed("challenge"))
        let make = Self.makes.randomElement(using: &rng)!
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Today's challenge", subtitle: "Small, quick, no pressure")
            InspireCard {
                Text("\(make.1) using these \(use.count == 1 ? "" : "\(use.count) ")things")
                    .font(.title3.bold())
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(use) { item in
                        NavigationLink(value: item) {
                            HStack(spacing: 10) {
                                ItemImage(item: item).frame(width: 44, height: 44)
                                Text(item.name).foregroundStyle(.primary).lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                Text("Add anything else you like. Shuffle Today's picks for a different set.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                FindIdeasButton(query: "\(make.0) ideas mixed media", page: $webPage)
            }
        }
    }
}

// MARK: - Colour story

/// Three of your inks whose colours sit together, e.g. red, orange and brown.
struct ColourStorySection: View {
    let items: [Item]
    @Binding var webPage: WebPage?
    @State private var shuffles = 0

    /// Families that sit well next to each one.
    private static let neighbours: [String: [String]] = [
        "Red": ["Orange", "Pink", "Brown"], "Orange": ["Red", "Yellow", "Brown"],
        "Yellow": ["Orange", "Green", "Brown"], "Green": ["Yellow", "Blue", "Brown"],
        "Blue": ["Green", "Purple", "Neutral"], "Purple": ["Blue", "Pink"],
        "Pink": ["Red", "Purple"], "Brown": ["Orange", "Neutral", "Red"],
        "Neutral": ["Brown", "Blue", "Black"], "Black": ["Neutral", "Brown"],
    ]

    var body: some View {
        let story = Self.story(from: items, seed: Daily.seed("colour", offset: shuffles))
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Colour story", subtitle: "Three of your inks that blend well") {
                Button {
                    shuffles += 1
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            if story.isEmpty {
                InspireCard {
                    Text("Once your inks have colours, a colour story appears here.")
                        .foregroundStyle(.secondary)
                }
            } else {
                ItemStrip(items: story, tileWidth: 110)
                HStack {
                    Text(Self.families(of: story))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    FindIdeasButton(query: Self.query(for: story), page: $webPage)
                }
                .padding(.horizontal)
            }
        }
    }

    static func story(from items: [Item], seed: UInt64) -> [Item] {
        let inks = items.filter { $0.category == "Inks" && $0.quantity > 0 && neighbours[$0.colourFamily ?? ""] != nil }
        let byFamily = Dictionary(grouping: inks) { $0.colourFamily! }
        var rng = SeededGenerator(seed: seed)
        guard let base = byFamily.keys.sorted().randomElement(using: &rng) else { return [] }
        let families = [base] + (neighbours[base] ?? []).filter { byFamily[$0] != nil }.shuffled(using: &rng)

        var chosen: [Item] = []
        var colours = Set<String>()
        // One per family first, then fill from the base family; never two of the same colour.
        for family in families + [base, base] where chosen.count < 3 {
            let options = (byFamily[family] ?? []).shuffled(using: &rng)
            if let pick = options.first(where: { colours.insert($0.colourName ?? $0.name).inserted }) {
                chosen.append(pick)
            }
        }
        return chosen.count >= 2 ? chosen : []
    }

    static func families(of story: [Item]) -> String {
        var seen = Set<String>()
        let names = story.compactMap(\.colourFamily).filter { seen.insert($0).inserted }
        guard let first = names.first else { return "" }
        if names.count == 1 { return "Shades of \(first.lowercased())" }
        // "Green, yellow and blue"
        let rest = names.dropFirst().map { $0.lowercased() }
        return ([first] + rest.dropLast()).joined(separator: ", ") + " and " + rest.last!
    }

    static func query(for story: [Item]) -> String {
        let colours = story.map { $0.colourName ?? $0.name }.joined(separator: " ")
        return "\(colours) ink blending ideas"
    }
}

// MARK: - Theme of the day

/// One theme you own plenty of, with your stamps, dies and stencils for it side by side.
struct ThemeOfTheDaySection: View {
    let items: [Item]
    @Binding var webPage: WebPage?

    private static let toolCategories: Set<String> = ["Stamps", "Dies and embossing", "Stencils and masks",
                                                       "Paper and cardstock", "Ephemera and stickers"]
    /// Only themes with at least this many items, so the section is worth opening.
    private static let minimum = 4

    var body: some View {
        if let (theme, themed) = Self.theme(from: items) {
            VStack(alignment: .leading, spacing: 12) {
                HomeSectionHeader(title: "Theme of the day: \(theme)",
                                  subtitle: Self.summary(of: themed)) {
                    FindIdeasButton(query: "\(theme.lowercased()) card ideas", page: $webPage)
                }
                ItemStrip(items: Array(themed.prefix(20)))
            }
        }
    }

    static func theme(from items: [Item]) -> (String, [Item])? {
        let pool = items.filter { toolCategories.contains($0.category) && $0.quantity > 0 }
        var byTheme: [String: [Item]] = [:]
        for item in pool { for theme in item.themes { byTheme[theme, default: []].append(item) } }
        let eligible = byTheme.filter { $0.value.count >= minimum }.keys.sorted()
        var rng = SeededGenerator(seed: Daily.seed("theme"))
        guard let theme = eligible.randomElement(using: &rng) else { return nil }
        // Mix categories: stamps, then dies, then stencils, and so on.
        let order = ["Stamps", "Dies and embossing", "Stencils and masks", "Paper and cardstock", "Ephemera and stickers"]
        let themed = byTheme[theme]!.shuffled(using: &rng)
            .sorted { (order.firstIndex(of: $0.category) ?? 9) < (order.firstIndex(of: $1.category) ?? 9) }
        return (theme, themed)
    }

    static func summary(of items: [Item]) -> String {
        let counts = Dictionary(grouping: items, by: \.category).mapValues(\.count)
        let words: [(String, String, String)] = [("Stamps", "stamp set", "stamp sets"),
                                                 ("Dies and embossing", "die or folder", "dies and folders"),
                                                 ("Stencils and masks", "stencil", "stencils"),
                                                 ("Paper and cardstock", "paper", "papers"),
                                                 ("Ephemera and stickers", "ephemera pack", "ephemera packs")]
        let parts = words.compactMap { key, one, many in
            counts[key].map { "\($0) \($0 == 1 ? one : many)" }
        }
        return parts.joined(separator: " · ")
    }
}
