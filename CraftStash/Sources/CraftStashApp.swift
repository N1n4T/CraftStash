import SwiftUI
import SwiftData

@main
struct CraftStashApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Item.self, StorageLocation.self, StockLine.self])
    }
}

/// The four MVP tabs. Inspiration arrives after the MVP.
enum AppTab: Hashable {
    case stash, add, storage, todo
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var tab: AppTab = .stash

    var body: some View {
        TabView(selection: $tab) {
            StashView(goToStorage: { tab = .storage })
                .tabItem { Label("Stash", systemImage: "square.grid.2x2") }
                .tag(AppTab.stash)
            AddView()
                .tabItem { Label("Add", systemImage: "plus.circle") }
                .tag(AppTab.add)
            StorageView()
                .tabItem { Label("Storage", systemImage: "archivebox") }
                .tag(AppTab.storage)
            ToDoView()
                .tabItem { Label("To do", systemImage: "checklist") }
                .tag(AppTab.todo)
        }
        // Items imported before colours were filled in get theirs now. Only fills gaps.
        .task { ColourGuesser.fillMissing(in: context) }
    }
}
