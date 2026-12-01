import Foundation
import SwiftData

/// Works out a colour family (and, for Distress, the colour's own name) from a product name.
/// It's a best guess: it only fills in items that have no colour yet, and you can change it on the Edit screen.
enum ColourGuesser {
    struct Guess: Equatable {
        let family: String
        /// The maker's colour name when we recognised one, e.g. "Abandoned Coral".
        let colourName: String?
    }

    /// Categories where colour matters enough to fill it in.
    static let colourCategories: Set<String> = ["Inks", "Paints and colour", "Mediums and texture"]

    /// Distress colours and the family each sits in. Shared by Distress Ink, Oxide, Spray Stain,
    /// reinkers, paints, crayons and the rest, so one table covers most of a Tim Holtz stash.
    private static let distress: [(name: String, family: String)] = [
        ("Abandoned Coral", "Red"), ("Aged Mahogany", "Red"), ("Barn Door", "Red"),
        ("Candied Apple", "Red"), ("Festive Berries", "Red"), ("Fired Brick", "Red"),
        ("Lumberjack Plaid", "Red"),
        ("Carved Pumpkin", "Orange"), ("Crackling Campfire", "Orange"), ("Dried Marigold", "Orange"),
        ("Fossilized Amber", "Orange"), ("Spiced Marmalade", "Orange"), ("Ripe Persimmon", "Orange"),
        ("Mustard Seed", "Yellow"), ("Scattered Straw", "Yellow"), ("Squeezed Lemonade", "Yellow"),
        ("Wild Honey", "Yellow"),
        ("Bundled Sage", "Green"), ("Cracked Pistachio", "Green"), ("Evergreen Bough", "Green"),
        ("Forest Moss", "Green"), ("Lucky Clover", "Green"), ("Mowed Lawn", "Green"),
        ("Peeled Paint", "Green"), ("Pine Needles", "Green"), ("Rustic Wilderness", "Green"),
        ("Salvaged Patina", "Green"), ("Shabby Shutters", "Green"), ("Shabby Shutter", "Green"),
        ("Twisted Citron", "Green"), ("Crushed Olive", "Green"),
        ("Blueprint Sketch", "Blue"), ("Broken China", "Blue"), ("Chipped Sapphire", "Blue"),
        ("Faded Jeans", "Blue"), ("Iced Spruce", "Blue"), ("Mermaid Lagoon", "Blue"),
        ("Peacock Feathers", "Blue"), ("Prize Ribbon", "Blue"), ("Salty Ocean", "Blue"),
        ("Speckled Egg", "Blue"), ("Stormy Sky", "Blue"), ("Tumbled Glass", "Blue"),
        ("Uncharted Mariner", "Blue"), ("Weathered Wood", "Blue"),
        ("Dusty Concord", "Purple"), ("Milled Lavender", "Purple"), ("Seedless Preserves", "Purple"),
        ("Shaded Lilac", "Purple"), ("Victorian Velvet", "Purple"), ("Villainous Potion", "Purple"),
        ("Wilted Violet", "Purple"),
        ("Kitsch Flamingo", "Pink"), ("Picked Raspberry", "Pink"), ("Saltwater Taffy", "Pink"),
        ("Spun Sugar", "Pink"), ("Tattered Rose", "Pink"), ("Worn Lipstick", "Pink"),
        ("Brushed Corduroy", "Brown"), ("Frayed Burlap", "Brown"), ("Gathered Twigs", "Brown"),
        ("Ground Espresso", "Brown"), ("Rusty Hinge", "Brown"), ("Scorched Timber", "Brown"),
        ("Tea Dye", "Brown"), ("Vintage Photo", "Brown"), ("Walnut Stain", "Brown"),
        ("Antique Linen", "Neutral"), ("Hickory Smoke", "Neutral"), ("Lost Shadow", "Neutral"),
        ("Old Paper", "Neutral"), ("Pumice Stone", "Neutral"),
        ("Black Soot", "Black"),
        ("Picket Fence", "White"),
    ]

    /// Colour words for everything else, checked whole-word. Metallic words come first,
    /// so "Alloy Rose" is Metallic rather than Pink. Includes the alcohol-ink names whose colour
    /// is clear from the name (Bayou, Mojito, Teakwood…); ones that aren't are left for you.
    private static let keywords: [(family: String, words: [String])] = [
        ("Metallic", ["metallic", "alloy", "gold", "silver", "copper", "bronze", "brass", "pewter",
                      "pearl", "pearls", "mica", "foil", "glitter", "shimmer", "gilded", "chrome", "gunmetal"]),
        ("Multi", ["rainbow", "multi", "assorted", "kit", "set", "stack", "palette"]),
        ("White", ["white", "snow", "cap", "ivory", "pearlescent"]),
        ("Black", ["black", "jet", "ebony", "onyx", "licorice", "pitch"]),
        ("Neutral", ["grey", "gray", "clear", "translucent", "stone", "slate", "smoke", "cream",
                     "linen", "sand", "sandal", "taupe", "khaki", "mushroom", "pebble", "gravel", "flannel"]),
        ("Brown", ["brown", "espresso", "chocolate", "coffee", "caramel", "cocoa", "mahogany",
                   "walnut", "rust", "rusty", "sepia", "bark", "timber", "latte", "ginger", "sienna", "teakwood"]),
        ("Red", ["red", "crimson", "scarlet", "cherry", "ruby", "brick", "cranberry", "pomegranate",
                 "sangria", "poppy", "poppyfield", "coral"]),
        ("Orange", ["orange", "pumpkin", "tangerine", "apricot", "amber", "marmalade", "peach",
                    "terracotta", "terra", "sunset", "flame", "tiger", "ember", "valencia", "butterscotch", "persimmon"]),
        ("Yellow", ["yellow", "lemon", "lemonade", "butter", "sunshine", "honey", "honeycomb", "mustard",
                    "citrus", "dandelion", "sunflower", "banana", "dijon"]),
        ("Green", ["green", "lime", "limeade", "olive", "moss", "mint", "sage", "pistachio", "pine", "fern",
                   "clover", "jade", "emerald", "meadow", "lettuce", "botanical", "cactus", "eucalyptus",
                   "bayou", "everglades", "juniper", "mojito", "oregano", "patina", "wilderness", "willow", "balsam"]),
        ("Blue", ["blue", "navy", "sky", "ocean", "sea", "denim", "sapphire", "cobalt", "teal",
                  "turquoise", "aqua", "aquamarine", "lagoon", "laguna", "stream", "glacier", "indigo",
                  "mariner", "peacock", "cornflower", "mermaid", "pool", "stonewashed"]),
        ("Purple", ["purple", "violet", "lavender", "lilac", "plum", "grape", "amethyst", "aubergine",
                    "eggplant", "mauve", "currant", "boysenberry", "vineyard", "peri", "periwinkle"]),
        ("Pink", ["pink", "rose", "rosewood", "blush", "flamingo", "raspberry", "fuchsia", "magenta",
                  "bubblegum", "gumball", "watermelon", "salmon", "cosmopolitan"]),
    ]

    static func guess(name: String) -> Guess? {
        let lowered = name.lowercased()
        // Longest Distress name first, so a longer name wins over one hidden inside it.
        if let hit = distress
            .sorted(by: { $0.name.count > $1.name.count })
            .first(where: { lowered.contains($0.name.lowercased()) }) {
            return Guess(family: hit.family, colourName: hit.name)
        }
        let words = Set(lowered.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty })
        for entry in keywords where entry.words.contains(where: words.contains) {
            return Guess(family: entry.family, colourName: nil)
        }
        return nil
    }

    /// Fills in the colour on one item if it has none. Returns true when it changed something.
    @discardableResult
    static func fill(_ item: Item) -> Bool {
        guard item.colourFamily == nil, colourCategories.contains(item.category),
              let guess = guess(name: item.name) else { return false }
        item.colourFamily = guess.family
        if item.colourName == nil { item.colourName = guess.colourName }
        return true
    }

    /// One pass over items without a colour, e.g. ones imported before colours were filled in.
    @MainActor
    static func fillMissing(in context: ModelContext) {
        let missing = (try? context.fetch(FetchDescriptor<Item>(predicate: #Predicate { $0.colourFamily == nil }))) ?? []
        var changed = 0
        for item in missing where fill(item) { changed += 1 }
        if changed > 0 { try? context.save() }
    }
}
