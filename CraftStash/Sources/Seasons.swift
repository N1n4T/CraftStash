import Foundation
import SwiftData

/// The crafting calendar: themes for each time of year, a month or so early so you
/// can make ahead (Christmas from 1 October, Halloween from August).
enum Seasons {
    /// Month (1–12) → themes in season, most important first.
    static func themes(for date: Date = Date()) -> [String] {
        switch Calendar.current.component(.month, from: date) {
        case 8, 9: ["Halloween", "Autumn"]
        case 10, 11, 12: ["Christmas", "Winter", "Holiday"]
        case 1: ["Love", "Winter"]
        case 2, 3: ["Easter and spring", "Botanical"]
        default: ["Botanical", "Birds and nature", "Birthday"] // April–July
        }
    }

    /// Ink colour families that suit a theme, for picks and colour stories.
    static func palette(for theme: String) -> [String] {
        switch theme {
        case "Christmas", "Holiday": ["Red", "Green", "Metallic", "White"]
        case "Winter": ["Blue", "White", "Neutral", "Metallic"]
        case "Halloween": ["Orange", "Purple", "Black", "Green"]
        case "Autumn": ["Orange", "Brown", "Red", "Yellow"]
        case "Love": ["Red", "Pink", "Purple"]
        case "Easter and spring": ["Yellow", "Pink", "Green", "Purple"]
        case "Botanical": ["Green", "Pink", "Yellow"]
        case "Birds and nature": ["Green", "Blue", "Brown"]
        case "Birthday": ["Pink", "Blue", "Yellow", "Multi"]
        case "Vintage": ["Brown", "Neutral", "Black"]
        case "Steampunk": ["Brown", "Metallic", "Black"]
        default: ["Black", "Neutral", "Brown"]
        }
    }

    /// Categories whose items carry a theme (inks and tools are matched by colour instead, or not at all).
    static let themedCategories: Set<String> = [
        "Stamps", "Dies and embossing", "Stencils and masks", "Paper and cardstock",
        "Ephemera and stickers", "Embellishments", "Structures and surfaces",
    ]
}

/// Today's theme, shared by Today's picks, the challenge, the colour story and theme of the day,
/// so they all agree. Usually in season; about 1 day in 5 it's another theme you own lots of.
enum DailyTheme {
    struct Choice {
        let name: String
        let items: [Item]
        let inSeason: Bool
    }

    /// Only themes with at least this many items you have in stock.
    static let minimum = 4

    static func choose(from items: [Item], date: Date = Date()) -> Choice? {
        // Items tagged with a holiday that isn't in season (a Halloween stamp in December)
        // stay out, so even an off-season theme like Lettering doesn't mix seasons.
        let seasonalHolidays: Set<String> = ["Christmas", "Holiday", "Halloween", "Easter and spring", "Love", "Autumn", "Winter"]
        let outOfSeason = seasonalHolidays.subtracting(Seasons.themes(for: date))
        var byTheme: [String: [Item]] = [:]
        for item in items where item.quantity > 0 && Seasons.themedCategories.contains(item.category)
            && outOfSeason.isDisjoint(with: item.themes) {
            for theme in item.themes { byTheme[theme, default: []].append(item) }
        }
        let eligible = byTheme.filter { $0.value.count >= minimum }
        guard !eligible.isEmpty else { return nil }

        var rng = SeededGenerator(seed: Daily.seed("theme"))
        let seasonal = Seasons.themes(for: date).filter { eligible[$0] != nil }
        let offSeasonDay = rng.next() % 5 == 0
        let others = eligible.keys.filter { !seasonal.contains($0) }.sorted()

        let name: String
        let inSeason: Bool
        if !seasonal.isEmpty && !(offSeasonDay && !others.isEmpty) {
            // The first in-season theme most days; the second now and then for variety.
            name = seasonal.count > 1 && rng.next() % 3 == 0 ? seasonal[1] : seasonal[0]
            inSeason = true
        } else {
            name = others.randomElement(using: &rng) ?? eligible.keys.sorted()[0]
            inSeason = false
        }
        return Choice(name: name, items: eligible[name]!, inSeason: inSeason)
    }
}

enum ThemedPicks {
    /// Picks that belong together: linked sets first, then one per category, then inks
    /// in the theme's colours, favouring things you haven't opened in a while.
    static func choose(theme: DailyTheme.Choice, allItems: [Item], count: Int, seed: UInt64) -> [Item] {
        var rng = SeededGenerator(seed: seed)
        func stalestFirst(_ list: [Item]) -> [Item] {
            let shuffled = list.shuffled(using: &rng)
            return shuffled.sorted { ($0.lastSeenAt ?? .distantPast) < ($1.lastSeenAt ?? .distantPast) }
        }
        let themed = stalestFirst(theme.items)
        let themedSlots = max(count - 2, 1)
        var result: [Item] = []
        func add(_ item: Item) {
            if result.count < count && !result.contains(where: { $0 === item }) { result.append(item) }
        }

        // 1. A set you linked yourself, if one is in this theme.
        if let linked = themed.first(where: { !$0.companions.isEmpty }) {
            add(linked)
            for other in linked.companions where other.quantity > 0 && result.count < themedSlots { add(other) }
        }
        // 2. One of each kind: a stamp, a die, a stencil, some paper…
        var categories = Set(result.map(\.category))
        for item in themed where result.count < themedSlots && categories.insert(item.category).inserted { add(item) }
        for item in themed where result.count < themedSlots { add(item) }

        // 3. Inks in the theme's colours, different families where possible.
        let palette = Seasons.palette(for: theme.name)
        let inks = stalestFirst(allItems.filter {
            $0.category == "Inks" && $0.quantity > 0 && palette.contains($0.colourFamily ?? "")
        })
        var families = Set<String>()
        for ink in inks where result.count < count && families.insert(ink.colourFamily ?? "").inserted { add(ink) }
        for item in themed { add(item) }
        return result
    }
}

enum ThemeBackfill {
    /// Themes added after your stash was imported (Autumn) are suggested once for items
    /// whose names fit. Done once per theme, so removing one by hand sticks.
    @MainActor
    static func addNewThemes(in context: ModelContext) {
        let defaults = UserDefaults.standard
        let key = "themes.backfilled.Autumn"
        guard !defaults.bool(forKey: key) else { return }
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        for item in items where !item.themes.contains("Autumn")
            && ThemeSuggester.suggest(for: item.name).contains("Autumn") {
            item.themes.append("Autumn")
        }
        try? context.save()
        defaults.set(true, forKey: key)
    }
}
