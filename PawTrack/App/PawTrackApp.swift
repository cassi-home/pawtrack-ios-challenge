import SwiftUI

@main
struct PawTrackApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

/// Root tab container. The Visits tab owns the single `VisitListViewModel` instance
/// (the source of truth for visit runtime state), shared with the detail screen.
struct ContentView: View {
    @State private var visitListViewModel = VisitListViewModel()

    var body: some View {
        TabView {
            NavigationStack {
                VisitListView(viewModel: visitListViewModel)
            }
            .tabItem {
                Label("Visits", systemImage: "list.clipboard")
            }

            // TODO: Stage 6 — replace with real SettingsView
            Text("Settings")
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
    }
}
