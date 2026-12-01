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

/// Inspire sits in the middle and is where the app opens.
enum AppTab: Hashable {
    case stash, add, inspire, storage, todo
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var tab: AppTab = .inspire

    var body: some View {
        TabView(selection: $tab) {
            StashView(goToStorage: { tab = .storage })
                .tabItem { Label("Stash", systemImage: "square.grid.2x2") }
                .tag(AppTab.stash)
            AddView()
                .tabItem { Label("Add", systemImage: "plus.circle") }
                .tag(AppTab.add)
            InspireView()
                .tabItem { Label("Inspire", systemImage: "sparkles") }
                .tag(AppTab.inspire)
            StorageView()
                .tabItem { Label("Storage", systemImage: "archivebox") }
                .tag(AppTab.storage)
            ToDoView()
                .tabItem { Label("Put away", systemImage: "tray.and.arrow.down") }
                .tag(AppTab.todo)
        }
        // Items imported before colours were filled in get theirs now. Only fills gaps.
        .task {
            ColourGuesser.fillMissing(in: context)
            ThemeBackfill.addNewThemes(in: context)
        }
    }
}
