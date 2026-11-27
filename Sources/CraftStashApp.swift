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
struct RootView: View {
    var body: some View {
        TabView {
            StashView()
                .tabItem { Label("Stash", systemImage: "square.grid.2x2") }
            AddView()
                .tabItem { Label("Add", systemImage: "plus.circle") }
            StorageView()
                .tabItem { Label("Storage", systemImage: "archivebox") }
            ToDoView()
                .tabItem { Label("To do", systemImage: "checklist") }
        }
    }
}
