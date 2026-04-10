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
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.availableStatusFilters, id: \.self) { status in
                                Button {
                                    viewModel.setSelectedStatusFilter(status)
                                } label: {
                                    Text(filterTitle(for: status))
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(viewModel.selectedStatusFilter == status ? .white : .primary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(viewModel.selectedStatusFilter == status ? Color.accentColor : Color(.secondarySystemFill))
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 4)
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)

                    ForEach(viewModel.displayedVisits) { visit in
                        NavigationLink {
                            VisitDetailView(visit: visit)
                        } label: {
                            VisitRowView(visit: visit)
                        }
                    }
                }
                .listStyle(.plain)
                .refreshable {
                    await viewModel.fetchVisits()
                }
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Search by pet name or address")
        .navigationTitle("Visits")
        .task {
            await viewModel.fetchVisits()
        }
    }

    private func filterTitle(for status: VisitStatus?) -> String {
        status?.title ?? "All"
    }
}

#Preview {
    NavigationStack {
        VisitListView()
    }
}
