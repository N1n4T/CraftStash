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

/// A handful of things to play with today, favouring ones you haven't opened in a while.
/// The picks stay the same all day (so opening one doesn't reshuffle them) until you tap Shuffle.
struct TodaysPicksSection: View {
    let items: [Item]
    static let count = 5

    @AppStorage("todaysPicks.day") private var pickedDay = ""
    /// The picks' match keys (product code + name), one per line.
    @AppStorage("todaysPicks.keys") private var pickedKeys = ""

    private var picks: [Item] {
        let keys = pickedKeys.split(separator: "\n").map(String.init)
        guard !keys.isEmpty else { return [] }
        let byKey = Dictionary(items.map { ($0.matchKey, $0) }, uniquingKeysWith: { a, _ in a })
        return keys.compactMap { byKey[$0] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HomeSectionHeader(title: "Today's picks", subtitle: "A few things to start with") {
                Button {
                    choose(seed: UInt64.random(in: .min ... .max))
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

    private static var today: String {
        Date().formatted(.iso8601.year().month().day())
    }

    private func refreshIfNeeded() {
        guard pickedDay == Self.today else {
            choose(seed: Daily.seed("picks"))
            return
        }
        // Same day, but a pick was deleted or used up: swap just that one.
        let keep = picks.filter { $0.quantity > 0 }
        let wanted = min(Self.count, items.filter { $0.quantity > 0 }.count)
        guard keep.count < wanted else { return }
        let others = items.filter { item in !keep.contains { $0 === item } }
        let extra = TodaysPicks.choose(from: others, count: wanted - keep.count, seed: Daily.seed("picks", offset: keep.count))
        pickedKeys = (keep + extra).map(\.matchKey).joined(separator: "\n")
    }

    private func choose(seed: UInt64) {
        let chosen = TodaysPicks.choose(from: items, count: Self.count, seed: seed)
        pickedKeys = chosen.map(\.matchKey).joined(separator: "\n")
        pickedDay = Self.today
    }
}

enum TodaysPicks {
    /// Picks from the items you've looked at least recently, one per category where possible.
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
