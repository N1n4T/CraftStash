import SwiftUI
import SwiftData

/// The top of the Stash tab when you're not searching: something to start with,
/// instead of a wall of counts.
struct StashHome: View {
    let items: [Item]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                TodaysPicksSection(items: items)
                RecentlyAddedSection(items: items)
                GoesWellTogetherSection()
                VStack(alignment: .leading, spacing: 12) {
                    HomeSectionHeader(title: "All categories")
                    CategoryGrid(items: items)
                }
            }
            .padding(.vertical)
        }
    }
}

struct HomeSectionHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.bold())
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            trailing
        }
        .padding(.horizontal)
    }
}

extension HomeSectionHeader where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// A sideways row of item tiles.
struct ItemStrip: View {
    let items: [Item]
    var tileWidth: CGFloat = 128

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(items) { item in
                    NavigationLink(value: item) {
                        ItemTile(item: item)
                            .frame(width: tileWidth)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Today's picks

/// Where today's picks are kept, shared by every screen that shows them.
enum PicksStore {
    static let day = "todaysPicks.v2.day"
    static let keys = "todaysPicks.v2.keys"
    /// "theme" (default) or "wildcard".
    static let mode = "todaysPicks.v2.mode"
}

/// A handful of things to make with today. By default they share today's theme
/// (seasonal most days); Wildcard mixes across the whole stash. The picks stay the same
/// all day, so opening one doesn't reshuffle them, until you shuffle.
struct TodaysPicksSection: View {
    let items: [Item]
    static let count = 5

    @AppStorage(PicksStore.day) private var pickedDay = ""
    /// The picks' match keys (product code + name), one per line.
    @AppStorage(PicksStore.keys) private var pickedKeys = ""
    @AppStorage(PicksStore.mode) private var mode = "theme"

    private var theme: DailyTheme.Choice? { DailyTheme.choose(from: items) }
    private var isWildcard: Bool { mode == "wildcard" || theme == nil }

    private var picks: [Item] {
        let keys = pickedKeys.split(separator: "\n").map(String.init)
        guard !keys.isEmpty else { return [] }
        let byKey = Dictionary(items.map { ($0.matchKey, $0) }, uniquingKeysWith: { a, _ in a })
        return keys.compactMap { byKey[$0] }
    }

    private var subtitle: String {
        guard let theme, !isWildcard else { return "A wildcard mix from your whole stash" }
        return theme.inSeason ? "\(theme.name), for the season" : "\(theme.name), for something different"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Today's picks", subtitle: subtitle) {
                Menu {
                    if let theme {
                        Button {
                            mode = "theme"
                            choose(seed: UInt64.random(in: .min ... .max))
                        } label: {
                            Label("New \(theme.name) picks", systemImage: "shuffle")
                        }
                    }
                    Button {
                        mode = "wildcard"
                        choose(seed: UInt64.random(in: .min ... .max))
                    } label: {
                        Label("Wildcard mix", systemImage: "dice")
                    }
                } label: {
                    Label("Shuffle", systemImage: "shuffle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            ItemStrip(items: picks, tileWidth: 140)
        }
        .onAppear(perform: refreshIfNeeded)
        .onChange(of: items.count) { refreshIfNeeded() }
    }

    private func refreshIfNeeded() {
        guard pickedDay == Daily.today else {
            // A new day goes back to the theme.
            mode = "theme"
            choose(seed: Daily.seed("picks"))
            return
        }
        // Same day, but a pick was deleted or used up: swap just that one.
        let keep = picks.filter { $0.quantity > 0 }
        let wanted = min(Self.count, items.filter { $0.quantity > 0 }.count)
        guard keep.count < wanted else { return }
        let fresh = chosen(seed: Daily.seed("picks", offset: keep.count))
            .filter { item in !keep.contains { $0 === item } }
        pickedKeys = (keep + fresh.prefix(wanted - keep.count)).map(\.matchKey).joined(separator: "\n")
    }

    private func chosen(seed: UInt64) -> [Item] {
        if !isWildcard, let theme {
            return ThemedPicks.choose(theme: theme, allItems: items, count: Self.count, seed: seed)
        }
        return TodaysPicks.choose(from: items, count: Self.count, seed: seed)
    }

    private func choose(seed: UInt64) {
        pickedKeys = chosen(seed: seed).map(\.matchKey).joined(separator: "\n")
        pickedDay = Daily.today
    }
}

enum TodaysPicks {
    /// Wildcard: from the items you've looked at least recently, one per category where possible.
    static func choose(from items: [Item], count: Int, seed: UInt64) -> [Item] {
        let available = items.filter { $0.quantity > 0 }
        let stalest = available.sorted { ($0.lastSeenAt ?? .distantPast) < ($1.lastSeenAt ?? .distantPast) }
        let pool = Array(stalest.prefix(max(count * 8, stalest.count / 2)))
        var rng = SeededGenerator(seed: seed)
        let shuffled = pool.shuffled(using: &rng)

        var result: [Item] = []
        var usedCategories = Set<String>()
        for item in shuffled where result.count < count && usedCategories.insert(item.category).inserted {
            result.append(item)
        }
        for item in shuffled where result.count < count && !result.contains(where: { $0 === item }) {
            result.append(item)
        }
        return result
    }
}

/// Small, repeatable random numbers (SplitMix64), so today's picks are the same each time you open the app.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

// MARK: - Recently added

struct RecentlyAddedSection: View {
    let items: [Item]

    var body: some View {
        let recent = Array(items.sorted { $0.createdAt > $1.createdAt }.prefix(12))
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Recently added", subtitle: "New to your stash")
            ItemStrip(items: recent)
        }
    }
}

// MARK: - Goes well together

/// Groups of items you linked together, e.g. a stamp set with its dies and stencil.
struct GoesWellTogetherSection: View {
    /// Only items that started a link; their companions bring in the rest.
    @Query(filter: #Predicate<Item> { !$0.goesWith.isEmpty }) private var linkers: [Item]

    var body: some View {
        let groups = Self.groups(from: linkers)
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Goes well together",
                              subtitle: groups.isEmpty ? nil : "Sets you put together")
            if groups.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Link things you like to use together", systemImage: "link")
                        .font(.headline)
                    Text("Open any item and tap \"Link items that go with this\": a stamp set with its matching dies and stencil, or inks you blend together.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(groups, id: \.first!.persistentModelID) { group in
                            NavigationLink(value: group[0]) { ComboCard(items: group) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    /// Joins linked items into groups (A–B and B–C make one group of A, B and C).
    static func groups(from linkers: [Item]) -> [[Item]] {
        var seen = Set<PersistentIdentifier>()
        var groups: [[Item]] = []
        for start in linkers where !seen.contains(start.persistentModelID) {
            var group: [Item] = []
            var queue = [start]
            seen.insert(start.persistentModelID)
            while let item = queue.popLast() {
                group.append(item)
                for other in item.companions where seen.insert(other.persistentModelID).inserted {
                    queue.append(other)
                }
            }
            if group.count > 1 {
                groups.append(group.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
            }
        }
        // Biggest sets first; they're the most useful starting points.
        return groups.sorted { $0.count > $1.count }
    }
}

struct ComboCard: View {
    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: -16) {
                ForEach(items.prefix(4)) { item in
                    ItemImage(item: item)
                        .frame(width: 64, height: 64)
                        .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                }
            }
            Text(items.prefix(3).map(\.name).joined(separator: " + ")
                 + (items.count > 3 ? " + \(items.count - 3) more" : ""))
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text("\(items.count) items")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(width: 240, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
