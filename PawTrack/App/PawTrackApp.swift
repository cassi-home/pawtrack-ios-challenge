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
/// (the source of truth for visit runtime state); the real list UI lands in Stage 2.
struct ContentView: View {
    @State private var visitListViewModel = VisitListViewModel()

    var body: some View {
        TabView {
            NavigationStack {
                // TODO: Stage 2 — replace with VisitListView(viewModel: visitListViewModel)
                VisitListPlaceholder(viewModel: visitListViewModel)
                    .navigationTitle("Visits")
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

/// Temporary scaffold proving the view model loads end-to-end before Stage 2's real list.
private struct VisitListPlaceholder: View {
    let viewModel: VisitListViewModel

    var body: some View {
        Group {
            switch viewModel.loadState {
            case .idle, .loading:
                ProgressView()
            case .loaded(let visits):
                List(visits) { state in
                    VStack(alignment: .leading) {
                        Text(state.visit.displayPetName).font(.headline)
                        Text(state.status.displayName).font(.caption).foregroundStyle(.secondary)
                    }
                }
            case .empty:
                Text("No visits scheduled today.")
            case .error(let message):
                Text(message)
            }
        }
        .task { await viewModel.load() }
    }
}
