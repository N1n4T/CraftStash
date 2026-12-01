import SwiftUI
import SafariServices

/// A web page shown inside CraftStash (Apple's in-app browser), with Done to close it
/// and its own button to open the page in Safari.
struct InAppBrowser: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .done
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}

/// A URL that can drive `.sheet(item:)`.
struct WebPage: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

extension View {
    /// Shows `page` in the in-app browser while it's set.
    func inAppBrowser(_ page: Binding<WebPage?>) -> some View {
        sheet(item: page) { page in
            InAppBrowser(url: page.url).ignoresSafeArea()
        }
    }
}

/// Searches for tutorials and ideas on sites crafters use. These are plain search pages;
/// no accounts or special access. Curated feeds come later (see the roadmap).
enum IdeaSearch: String, CaseIterable, Identifiable {
    case youTube = "YouTube"
    case pinterest = "Pinterest"
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .youTube: "play.rectangle"
        case .pinterest: "pin"
        }
    }

    func url(for query: String) -> URL? {
        var components: URLComponents
        switch self {
        case .youTube:
            components = URLComponents(string: "https://www.youtube.com/results")!
            components.queryItems = [URLQueryItem(name: "search_query", value: query)]
        case .pinterest:
            components = URLComponents(string: "https://www.pinterest.com/search/pins/")!
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        }
        return components.url
    }

    /// What to search for an item, e.g. "Ranger Distress Oxide Abandoned Coral Oxide Pad ideas".
    static func query(for item: Item) -> String {
        let parts = [item.brand, item.productLine, item.name].filter { !$0.isEmpty }
        // Avoid repeating words, e.g. "Distress Oxide … Oxide Pad".
        var seen = Set<String>()
        let words = parts.joined(separator: " ").split(separator: " ").filter { seen.insert($0.lowercased()).inserted }
        return words.joined(separator: " ") + " ideas"
    }
}

/// "Find ideas" menu: pick YouTube or Pinterest; the search opens in the in-app browser.
struct FindIdeasMenu<Label: View>: View {
    let query: String
    @Binding var page: WebPage?
    @ViewBuilder var label: Label

    var body: some View {
        Menu {
            ForEach(IdeaSearch.allCases) { site in
                Button {
                    if let url = site.url(for: query) { page = WebPage(url: url) }
                } label: {
                    SwiftUI.Label("Search \(site.rawValue)", systemImage: site.symbol)
                }
            }
        } label: {
            label
        }
    }
}
