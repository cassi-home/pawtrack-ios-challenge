import SwiftUI

/// Today's assigned visits (Required Feature #1).
///
/// Renders each `LoadState` explicitly — loading, empty, error (with Retry), and the
/// loaded list — and supports pull-to-refresh. First load is kicked off in `.task`.
struct VisitListView: View {
    let viewModel: VisitListViewModel

    var body: some View {
        content
            .navigationTitle("Visits")
            .task { await viewModel.loadIfNeeded() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.loadState {
        case .idle, .loading:
            ProgressView("Loading visits…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .loaded(let visits):
            List {
                ForEach(visits) { state in
                    NavigationLink(value: state.id) {
                        VisitRowView(state: state)
                    }
                }
            }
            .listStyle(.plain)
            .refreshable { await viewModel.load() }
            // Detail screen arrives in Stage 3; wire the destination now so navigation works.
            .navigationDestination(for: String.self) { visitID in
                VisitDetailPlaceholder(visitID: visitID)
            }

        case .empty:
            ContentUnavailableView(
                "No Visits Today",
                systemImage: "calendar",
                description: Text("You have no visits scheduled for today.")
            )

        case .error(let message):
            errorState(message)
        }
    }

    private func errorState(_ message: String) -> some View {
        ContentUnavailableView {
            Label("Couldn't Load Visits", systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            Button("Try Again") {
                Task { await viewModel.load() }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

/// Temporary detail scaffold replaced by VisitDetailView in Stage 3.
private struct VisitDetailPlaceholder: View {
    let visitID: String
    var body: some View {
        Text("Detail for \(visitID)")
            .navigationTitle("Visit")
    }
}
