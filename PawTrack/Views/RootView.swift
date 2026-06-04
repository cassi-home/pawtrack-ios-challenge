import SwiftUI

/// Placeholder root view — replace or modify as needed.
struct RootView: View {
    @State var viewModel = VisitListViewModel()
    var body: some View {
        TabView {
            VisitListView(viewModel: viewModel)
                .tabItem {
                    Label("Visits", systemImage: "list.clipboard")
                }

            // Optional: Add additional tabs if needed
            Text("Settings")
                .tabItem {
                    Label("Settings", systemImage: "gear")
                }
        }
        .task {
            viewModel.startPolling()
        }
    }
}
