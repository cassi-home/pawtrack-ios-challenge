import SwiftUI

@main
struct PawTrackApp: App {
    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
    }
}

struct AppRootView: View {
    var body: some View {
        TabView {
            NavigationStack {
                VisitListView()
            }
            .tabItem {
                Label("Visits", systemImage: "list.clipboard")
            }

            NavigationStack {
                SettingsPlaceholderView()
            }
            .tabItem {
                Label("Settings", systemImage: "gear")
            }
        }
    }
}


private struct SettingsPlaceholderView: View {
    var body: some View {
        Text("Settings")
            .navigationTitle("Settings")
    }
}
