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
}

/// A place in the storage tree: Room > Furniture > Section (optional) > Container.
@Model
final class StorageLocation {
    var name: String
    /// "room", "furniture", "section" or "container".
    var kind: String
    var number: Int?
    var parent: StorageLocation?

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
