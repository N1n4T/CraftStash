import Foundation
import SwiftData

/// One supply: one colour or piece (sets are split into one item per colour).
@Model
final class Item {
    var name: String
    var brand: String
    var productLine: String
    var category: String
    var typeName: String
    var productCode: String
    var colourName: String?
    var colourFamily: String?
    var themes: [String]
    /// Web link to the product image. Images are never copied onto the phone.
    var imageURL: String?
    /// A photo you took or picked when adding by hand (shown instead of the web image).
    @Attribute(.externalStorage) var photoData: Data?
    var productPageURL: String?
    /// "Tim Holtz import", "Lens search" or "Typed search".
    var source: String
    /// True when details are missing or the category needs checking.
    var needsDetails: Bool
    /// Total quantity. Defaults to 1. Stock lines say where it is kept.
    var quantity: Int
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \StockLine.item)
    var stockLines: [StockLine] = []

    /// When you last opened this item. Today's picks favour things you haven't looked at in a while.
    var lastSeenAt: Date?

    /// On the shopping list: added automatically when a consumable is used up, or by hand.
    var onShoppingList: Bool = false
    var addedToShoppingListAt: Date?

    /// Items you linked from this one ("goes well together"). A link is two-way:
    /// use `companions` to read both directions, and `link(_:)` / `unlink(_:)` to change it.
    @Relationship(inverse: \Item.linkedFrom)
    var goesWith: [Item] = []
    /// The other side of `goesWith`: items that linked to this one.
    var linkedFrom: [Item] = []

    init(
        name: String,
        brand: String,
        productLine: String,
        category: String,
        typeName: String,
        productCode: String,
        themes: [String] = [],
        imageURL: String? = nil,
        productPageURL: String? = nil,
        source: String,
        needsDetails: Bool = false,
        quantity: Int = 1
    ) {
        self.name = name
        self.brand = brand
        self.productLine = productLine
        self.category = category
        self.typeName = typeName
        self.productCode = productCode
        self.themes = themes
        self.imageURL = imageURL
        self.productPageURL = productPageURL
        self.source = source
        self.needsDetails = needsDetails
        self.quantity = quantity
        self.createdAt = Date()
    }

    var needsLocation: Bool { stockLines.isEmpty }

    /// Key used to avoid importing the same product twice.
    /// Code alone is not enough: colours in a set share the set's code.
    var matchKey: String { Item.makeMatchKey(code: productCode, name: name) }

    static func makeMatchKey(code: String, name: String) -> String {
        code.lowercased() + "|" + name.lowercased()
    }

    /// Paper, inks, mediums and the like get used up; stamps, dies and tools don't.
    var isConsumable: Bool { Taxonomy.consumableCategories.contains(category) }

    var isUsedUp: Bool { quantity == 0 }

    /// Change how many you have. Keeps where-it's-kept in step, and puts a used-up
    /// consumable on the shopping list. A used-up item keeps one place, so you know
    /// where its replacement goes.
    func setQuantity(_ newValue: Int) {
        quantity = max(0, newValue)
        if isConsumable && quantity == 0 { addToShoppingList() }

        var placed = stockLines.reduce(0) { $0 + $1.quantity }
        let target = max(quantity, 1)
        for line in stockLines.reversed() where placed > target {
            let cut = min(line.quantity - 1, placed - target)
            line.quantity -= cut
            placed -= cut
        }
        // Still too many (several places, one each): drop the extra places.
        while placed > target, stockLines.count > 1, let last = stockLines.last {
            placed -= last.quantity
            stockLines.removeLast()
            last.modelContext?.delete(last)
        }
    }

    func addToShoppingList() {
        guard !onShoppingList else { return }
        onShoppingList = true
        addedToShoppingListAt = Date()
    }

    func removeFromShoppingList() {
        onShoppingList = false
        addedToShoppingListAt = nil
    }

    /// Bought more: back in stock and off the list.
    func markBought(count: Int = 1) {
        setQuantity(quantity + count)
        removeFromShoppingList()
    }

    /// Everything this item goes well with, whichever side made the link.
    var companions: [Item] {
        var seen = Set<PersistentIdentifier>()
        return (goesWith + linkedFrom)
            .filter { $0 !== self && seen.insert($0.persistentModelID).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func isLinked(to other: Item) -> Bool {
        goesWith.contains { $0 === other } || linkedFrom.contains { $0 === other }
    }

    func link(_ other: Item) {
        guard other !== self, !isLinked(to: other) else { return }
        goesWith.append(other)
    }

    func unlink(_ other: Item) {
        goesWith.removeAll { $0 === other }
        other.goesWith.removeAll { $0 === self }
    }
}

/// A place in the storage tree: Room > Furniture > Section (optional) > Container.
@Model
final class StorageLocation {
    var name: String
    /// "room", "furniture", "section" or "container".
    var kind: String
    var number: Int?
    var parent: StorageLocation?
    /// Your chosen icon; nil means one is picked from the name and kind.
    var symbolName: String?
    /// Only used on rooms and spaces: everything inside shares this colour.
    var colourName: String?

    @Relationship(deleteRule: .cascade, inverse: \StorageLocation.parent)
    var children: [StorageLocation] = []

    @Relationship(deleteRule: .cascade, inverse: \StockLine.location)
    var stockLines: [StockLine] = []

    init(name: String, kind: String, number: Int? = nil, parent: StorageLocation? = nil) {
        self.name = name
        self.kind = kind
        self.number = number
        self.parent = parent
    }

    /// Full path, e.g. "Craft room › Wardrobe 1 › Shelf 2 › Box 3".
    var path: String {
        var names: [String] = [name]
        var current = parent
        while let place = current {
            names.insert(place.name, at: 0)
            current = place.parent
        }
        return names.joined(separator: " › ")
    }
}

/// How many of an item are kept in one place.
@Model
final class StockLine {
    var quantity: Int
    var item: Item?
    var location: StorageLocation?

    init(quantity: Int = 1, item: Item? = nil, location: StorageLocation? = nil) {
        self.quantity = quantity
        self.item = item
        self.location = location
    }
}
