import Foundation

/// One product read from the timholtz.com "My Inventory" email.
nonisolated struct ImportedProduct: Hashable {
    let brand: String
    let line: String
    let name: String
    let code: String
    let imageURL: String?
    let productURL: String?
}

/// Reads the inventory email saved as an .eml file from outlook.com.
///
/// Each product in the email is a table row holding a thumbnail, a
/// "Brand > Line" breadcrumb, the product name (often linked to a shop page)
/// and the product code. Outlook wraps links in Safe Links but keeps the
/// real address in an `originalsrc` attribute, which is used here.
nonisolated enum TimHoltzEmailParser {

    static func parse(data: Data) -> [ImportedProduct] {
        // The email is sent as iso-8859-1, so every byte is a valid Latin-1 character.
        let text = String(data: data, encoding: .isoLatin1) ?? String(decoding: data, as: UTF8.self)
        return parse(html: text)
    }

    static func parse(html: String) -> [ImportedProduct] {
        var products: [ImportedProduct] = []
        for block in html.components(separatedBy: "<tr>") {
            guard
                let imageURL = firstMatch(#"<img src="([^"]+)"[^>]*alt="#, in: block),
                let strongRange = block.range(of: "<strong"),
                let strongHTML = firstMatch(#"<strong[^>]*>(.*?)</strong>"#, in: block)
            else { continue }

            let beforeName = String(block[..<strongRange.lowerBound])
            let crumbs = allMatches(#"<a [^>]*>(.*?)</a>"#, in: beforeName).map(clean)
            let code = firstMatch(#"<small style="color:#777;">(.*?)</small>"#, in: block).map(clean) ?? ""
            let link = firstMatch(#"originalsrc="([^"]+)""#, in: strongHTML)
                ?? firstMatch(#"href="([^"]+)""#, in: strongHTML)

            let name = clean(strongHTML)
            guard !name.isEmpty else { continue }

            products.append(ImportedProduct(
                brand: crumbs.first ?? "",
                line: crumbs.count > 1 ? crumbs[1] : "",
                name: name,
                code: code,
                imageURL: decodeEntities(imageURL),
                productURL: link.map(decodeEntities)
            ))
        }
        return products
    }

    // MARK: - Text clean-up

    /// Decodes entities, removes tags, collapses spaces and repairs broken characters.
    static func clean(_ html: String) -> String {
        var s = decodeEntities(html)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return repairMojibake(s)
    }

    static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        let ns = s as NSString
        guard let re = try? NSRegularExpression(pattern: "&#(x?)([0-9A-Fa-f]+);") else { return s }
        var out = ""
        var last = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let isHex = m.range(at: 1).length > 0
            let digits = ns.substring(with: m.range(at: 2))
            if let value = UInt32(digits, radix: isHex ? 16 : 10), let scalar = Unicode.Scalar(value) {
                out.unicodeScalars.append(scalar)
            } else {
                out += ns.substring(with: m.range)
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    /// Some names arrive as UTF-8 that was misread as Windows-1252,
    /// e.g. "Natureâ€™s" instead of "Nature’s". This turns the characters back
    /// into bytes and reads them as UTF-8; if that fails, the text is left alone.
    static func repairMojibake(_ s: String) -> String {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(s.unicodeScalars.count)
        for scalar in s.unicodeScalars {
            if scalar.value < 256 {
                bytes.append(UInt8(scalar.value))
            } else if let byte = cp1252Bytes[scalar.value] {
                bytes.append(byte)
            } else {
                return s
            }
        }
        return String(bytes: bytes, encoding: .utf8) ?? s
    }

    /// Windows-1252 characters in the 0x80–0x9F range, mapped back to their byte.
    private static let cp1252Bytes: [UInt32: UInt8] = [
        0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85,
        0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A,
        0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92,
        0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
        0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C,
        0x017E: 0x9E, 0x0178: 0x9F,
    ]

    // MARK: - Regex helpers

    private static func regex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators])
    }

    static func firstMatch(_ pattern: String, in s: String) -> String? {
        guard let re = regex(pattern) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1, m.range(at: 1).location != NSNotFound
        else { return nil }
        return ns.substring(with: m.range(at: 1))
    }

    static func allMatches(_ pattern: String, in s: String) -> [String] {
        guard let re = regex(pattern) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard m.numberOfRanges > 1, m.range(at: 1).location != NSNotFound else { return nil }
            return ns.substring(with: m.range(at: 1))
        }
    }
}
