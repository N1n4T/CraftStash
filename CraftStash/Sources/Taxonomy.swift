import Foundation

/// A top-level category and its types (Category > Type), as decided in the PRD.
struct CategoryDef: Identifiable, Hashable {
    let name: String
    let symbol: String
    let types: [String]
    var id: String { name }
}

enum Taxonomy {
    static let categories: [CategoryDef] = [
        CategoryDef(name: "Inks", symbol: "drop.fill",
                    types: ["Ink pads", "Mini ink pads", "Reinkers", "Sprays and stains", "Alcohol inks"]),
        CategoryDef(name: "Paints and colour", symbol: "paintbrush.fill",
                    types: ["Acrylic paints", "Watercolours", "Crayons and pencils", "Glazes and speciality paints"]),
        CategoryDef(name: "Mediums and texture", symbol: "testtube.2",
                    types: ["Pastes and gels", "Crackle and effects", "Embossing powders", "Glues and varnishes"]),
        CategoryDef(name: "Stamps", symbol: "seal.fill",
                    types: ["Clear (photopolymer)", "Cling and rubber", "Stamp and stencil sets", "Stamping accessories"]),
        CategoryDef(name: "Dies and embossing", symbol: "scissors",
                    types: ["Dies", "Embossing folders", "3D embossing folders", "Machines and plates"]),
        CategoryDef(name: "Stencils and masks", symbol: "square.grid.3x3.fill",
                    types: ["Stencils", "Mini stencil sets", "Masks"]),
        CategoryDef(name: "Paper and cardstock", symbol: "doc.fill",
                    types: ["Patterned paper", "Paper pads", "Cardstock", "Speciality paper"]),
        CategoryDef(name: "Ephemera and stickers", symbol: "tag.fill",
                    types: ["Ephemera packs", "Stickers", "Rub-ons and transfers", "Die-cuts"]),
        CategoryDef(name: "Embellishments", symbol: "sparkles",
                    types: ["Findings", "Fasteners", "Flowers and foliage", "Chipboard", "Gems and enamels"]),
        CategoryDef(name: "Structures and surfaces", symbol: "shippingbox.fill",
                    types: ["Albums and journals", "Boxes and frames", "Tags", "Canvases and boards"]),
        CategoryDef(name: "Tools", symbol: "wrench.and.screwdriver.fill",
                    types: ["Cutting and trimmers", "Blending tools", "Mats", "Heat tools", "Other tools"]),
        CategoryDef(name: "Adhesives", symbol: "bandage.fill",
                    types: ["Tapes", "Glues", "Foam"]),
        CategoryDef(name: "Storage", symbol: "archivebox.fill",
                    types: ["Boxes", "Binders", "Racks"]),
    ]

    /// Categories whose items get used up, so quantity matters (and the shopping list).
    static let consumableCategories: Set<String> = [
        "Inks", "Paints and colour", "Mediums and texture", "Paper and cardstock",
        "Ephemera and stickers", "Embellishments", "Adhesives",
    ]

    /// Colour families for filtering; the maker's own colour name is kept as well.
    static let colourFamilies = ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink",
                                 "Brown", "Neutral", "Black", "White", "Metallic", "Multi"]

    static func symbol(for category: String) -> String {
        categories.first { $0.name == category }?.symbol ?? "questionmark.square"
    }
}

/// Where a Tim Holtz export line lands in your structure.
struct MappedCategory {
    let brand: String
    let category: String
    let type: String
    let productLine: String
    /// True when the source line mixes kinds of product, so you should check it.
    let needsReview: Bool
}

enum TimHoltzMapping {
    /// Brand > line from the export, mapped to Category > Type.
    private static let table: [String: (String, String, Bool)] = [
        // Ranger
        "ranger ink|alcohol ink": ("Inks", "Alcohol inks", false),
        "ranger ink|alcohol pearls": ("Inks", "Alcohol inks", false),
        "ranger ink|distress ink": ("Inks", "Ink pads", false),
        "ranger ink|distress ink mini": ("Inks", "Mini ink pads", false),
        "ranger ink|distress oxide": ("Inks", "Ink pads", false),
        "ranger ink|distress oxide mini": ("Inks", "Mini ink pads", false),
        "ranger ink|distress archival": ("Inks", "Ink pads", false),
        "ranger ink|distress oxide spray": ("Inks", "Sprays and stains", false),
        "ranger ink|distress spray stain": ("Inks", "Sprays and stains", false),
        "ranger ink|distress spritz": ("Inks", "Sprays and stains", false),
        "ranger ink|distress seasonal": ("Inks", "Ink pads", true),
        "ranger ink|distress crayons": ("Paints and colour", "Crayons and pencils", false),
        "ranger ink|distress watercolor pencils": ("Paints and colour", "Crayons and pencils", false),
        "ranger ink|distress glaze": ("Paints and colour", "Glazes and speciality paints", false),
        "ranger ink|distress paint": ("Paints and colour", "Acrylic paints", false),
        "ranger ink|distress mediums": ("Mediums and texture", "Pastes and gels", true),
        "ranger ink|distress tools": ("Tools", "Blending tools", true),
        // idea-ology
        "idea-ology|paperie": ("Paper and cardstock", "Patterned paper", true),
        "idea-ology|findings": ("Embellishments", "Findings", false),
        "idea-ology|fasteners": ("Embellishments", "Fasteners", false),
        "idea-ology|structures": ("Structures and surfaces", "Boxes and frames", true),
        // Stampers Anonymous
        "stampers anonymous|stamps/cling sets": ("Stamps", "Cling and rubber", false),
        "stampers anonymous|stamps+stencil sets": ("Stamps", "Stamp and stencil sets", false),
        "stampers anonymous|stencils": ("Stencils and masks", "Stencils", false),
        "stampers anonymous|stencils/mini sets": ("Stencils and masks", "Mini stencil sets", false),
        "stampers anonymous|etcetera + tools": ("Tools", "Other tools", true),
        // Sizzix
        "sizzix|dies/thinlits": ("Dies and embossing", "Dies", false),
        "sizzix|embossing folders": ("Dies and embossing", "Embossing folders", false),
        "sizzix|embossing/3d": ("Dies and embossing", "3D embossing folders", false),
        "sizzix|tools + accessories": ("Tools", "Other tools", true),
        // Tonic Studios
        "tonic studios|trimmers": ("Tools", "Cutting and trimmers", false),
        "tonic studios|scissors": ("Tools", "Cutting and trimmers", false),
        "tonic studios|tools": ("Tools", "Other tools", false),
        "tonic studios|surfaces": ("Tools", "Mats", false),
        "tonic studios|glass mats": ("Tools", "Mats", false),
    ]

    private static let brandNames: [String: String] = [
        "ranger ink": "Ranger",
        "idea-ology": "idea-ology",
        "stampers anonymous": "Stampers Anonymous",
        "sizzix": "Sizzix",
        "tonic studios": "Tonic Studios",
    ]

    static func map(brand: String, line: String) -> MappedCategory {
        let brandKey = brand.lowercased()
        let key = brandKey + "|" + line.lowercased()
        let cleanBrand = brandNames[brandKey] ?? brand
        if let entry = table[key] {
            return MappedCategory(brand: cleanBrand, category: entry.0, type: entry.1,
                                  productLine: line, needsReview: entry.2)
        }
        // A line we have not seen before: keep it, and ask you to check it.
        return MappedCategory(brand: cleanBrand, category: "Tools", type: "Other tools",
                              productLine: line, needsReview: true)
    }
}

/// Suggests themes from words in a product name. You confirm or change them later.
enum ThemeSuggester {
    private static let keywords: [(theme: String, words: [String])] = [
        ("Christmas", ["christmas", "santa", "festive", "noel", "jingle", "reindeer", "holly", "nutcracker", "merry"]),
        ("Winter", ["winter", "snow", "frost", "icy", "frozen"]),
        ("Holiday", ["holiday"]),
        ("Halloween", ["halloween", "spooky", "boo", "fright", "haunted", "witch", "bat", "skull", "creepy"]),
        ("Autumn", ["autumn", "fall", "acorn", "harvest", "maple", "thanksgiving", "pumpkin", "foliage"]),
        ("Botanical", ["botanical", "floral", "flower", "garden", "bloom", "leaf", "leaves", "fern", "rose", "petal"]),
        ("Birds and nature", ["bird", "nature", "woodland", "feather", "butterfly", "bee"]),
        ("Steampunk", ["steampunk", "gear", "cog", "clockwork", "mechanical"]),
        ("Vintage", ["vintage", "antique", "ephemera", "salvage", "relic", "retro"]),
        ("Easter and spring", ["easter", "bunny", "spring"]),
        ("Love", ["love", "valentine", "heart"]),
        ("Birthday", ["birthday", "celebrate", "party"]),
        ("Lettering", ["handwritten", "script", "alphabet", "words", "quote", "sentiment"]),
    ]

    /// Every theme the app knows, for picking from a list.
    static var allThemes: [String] { keywords.map(\.theme) }

    static func suggest(for name: String) -> [String] {
        let words = name.lowercased()
            .components(separatedBy: CharacterSet.letters.inverted)
            .filter { !$0.isEmpty }
        return keywords.compactMap { entry in
            let hit = entry.words.contains { keyword in
                words.contains { word in
                    // Short keywords must match a whole word ("bat", not "acrobat");
                    // longer ones can start a word ("snow" in "snowflake").
                    keyword.count <= 4
                        ? (word == keyword || word == keyword + "s")
                        : word.hasPrefix(keyword)
                }
            }
            return hit ? entry.theme : nil
        }
    }
}
