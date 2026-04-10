import SwiftUI

struct VisitListView: View {
    @StateObject private var viewModel = VisitListViewModel()

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.visits.isEmpty {
                ProgressView("Loading visits...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage = viewModel.errorMessage, viewModel.visits.isEmpty {
                ContentUnavailableView {
                    Label("Unable to Load Visits", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(errorMessage)
                } actions: {
                    Button("Try Again") {
                        Task {
                            await viewModel.retry()
                        }
                    }
                }
            } else if viewModel.visits.isEmpty {
                ContentUnavailableView {
                    Label("No Visits Today", systemImage: "calendar")
                } description: {
                    Text("Assigned visits will appear here once they are available.")
                }
            } else {
                List {
                    if let lastUpdatedAt = viewModel.lastUpdatedAt {
                        Text("Last updated \(lastUpdatedAt.formatted(date: .omitted, time: .shortened))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .listRowSeparator(.hidden)
                            .listRowInsets(EdgeInsets(top: -8, leading: 20, bottom: 2, trailing: 16))
                            .listRowBackground(Color.clear)
                    }

                    ForEach(viewModel.visits.sorted { $0.scheduledWindow.start < $1.scheduledWindow.start }) { visit in
                        VisitRowView(visit: visit)
                    }
                }
                .listStyle(.plain)
                .refreshable {
                    await viewModel.fetchVisits()
                }
            }
        }
        .navigationTitle("Visits")
        .task {
            await viewModel.fetchVisits()
        }
    }
}

#Preview {
    NavigationStack {
        VisitListView()
    }
}
