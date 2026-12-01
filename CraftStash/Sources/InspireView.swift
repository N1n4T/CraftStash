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
    @AppStorage(PicksStore.keys) private var pickedKeys = ""
    @AppStorage(PicksStore.mode) private var mode = "theme"

    /// (verb, thing): "Make" + "tag" → "Make a Christmas tag".
    private static let makes = [
        ("Make", "tag"), ("Make", "card"), ("Fill", "art journal page"),
        ("Make", "artist trading card"), ("Decorate", "mini canvas"), ("Make", "bookmark"),
    ]

    /// How a theme reads in front of the thing you make.
    private static func adjective(for theme: String) -> String {
        switch theme {
        case "Winter": "wintry"
        case "Autumn": "autumn"
        case "Love": "Valentine's"
        case "Easter and spring": "spring"
        case "Botanical": "botanical"
        case "Birds and nature": "nature"
        case "Birthday": "birthday"
        case "Holiday": "holiday"
        case "Vintage": "vintage"
        case "Steampunk": "steampunk"
        case "Lettering": "lettering"
        default: theme // Christmas, Halloween
        }
    }

    private func title(verb: String, thing: String, count: Int) -> String {
        var words = thing
        if mode != "wildcard", let theme = DailyTheme.choose(from: items) {
            words = "\(Self.adjective(for: theme.name)) \(thing)"
        }
        let article = "aeiou".contains(words.lowercased().first ?? "x") ? "an" : "a"
        let things = count == 1 ? "this" : "these \(count) things"
        return "\(verb) \(article) \(words) using \(things)"
    }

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
                Text(title(verb: make.0, thing: make.1, count: use.count))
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
                FindIdeasButton(query: "\(mode == "wildcard" ? "" : (DailyTheme.choose(from: items)?.name ?? "") + " ")\(make.1) ideas", page: $webPage)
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
        let theme = DailyTheme.choose(from: items)?.name
        let story = Self.story(from: items, palette: theme.map { Seasons.palette(for: $0) },
                               seed: Daily.seed("colour", offset: shuffles))
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Colour story",
                              subtitle: theme.map { "Three of your inks for \($0.lowercased() == "love" ? "Valentine's" : $0.lowercased())" }
                                ?? "Three of your inks that blend well") {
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

    /// With a theme palette, the inks come from the theme's colours; otherwise from
    /// a family and its neighbours.
    static func story(from items: [Item], palette: [String]? = nil, seed: UInt64) -> [Item] {
        var rng = SeededGenerator(seed: seed)
        let inks = items.filter { $0.category == "Inks" && $0.quantity > 0 && $0.colourFamily != nil }
        let byFamily = Dictionary(grouping: inks) { $0.colourFamily! }
        let families: [String]
        let base: String
        if let palette, palette.filter({ byFamily[$0] != nil }).count >= 2 {
            families = palette.filter { byFamily[$0] != nil }.shuffled(using: &rng)
            base = families[0]
        } else {
            let usable = byFamily.keys.filter { neighbours[$0] != nil }.sorted()
            guard let start = usable.randomElement(using: &rng) else { return [] }
            base = start
            families = [start] + (neighbours[start] ?? []).filter { byFamily[$0] != nil }.shuffled(using: &rng)
        }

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

    /// Today's theme (the same one as Today's picks), its items ordered stamps, dies, stencils…
    static func theme(from items: [Item]) -> (String, [Item])? {
        guard let choice = DailyTheme.choose(from: items) else { return nil }
        var rng = SeededGenerator(seed: Daily.seed("theme-items"))
        let order = ["Stamps", "Dies and embossing", "Stencils and masks", "Paper and cardstock",
                     "Ephemera and stickers", "Embellishments", "Structures and surfaces"]
        let themed = choice.items.shuffled(using: &rng)
            .sorted { (order.firstIndex(of: $0.category) ?? 9) < (order.firstIndex(of: $1.category) ?? 9) }
        return (choice.name, themed)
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
