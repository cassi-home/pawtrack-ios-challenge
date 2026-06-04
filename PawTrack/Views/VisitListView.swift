import SwiftUI

// MARK: - VisitListView

struct VisitListView: View {
    let viewModel: VisitListViewModel

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Visits")
        }
    }

    @ViewBuilder
    private var content: some View {
        if !viewModel.visits.isEmpty {
            List(viewModel.visits) { visit in
                VisitRowView(visit: visit)
            }
            .refreshable {
                await viewModel.fetchVisits()
            }
        } else if viewModel.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = viewModel.error {
            ContentUnavailableView {
                Label("Unable to Load Visits", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.localizedDescription)
            } actions: {
                Button("Retry") {
                    Task { await viewModel.fetchVisits() }
                }
                .buttonStyle(.borderedProminent)
            }
        } else {
            ContentUnavailableView(
                "No Visits Scheduled",
                systemImage: "pawprint.fill",
                description: Text("Check back later for upcoming visits.")
            )
        }
    }
}

// MARK: - VisitRowView

struct VisitRowView: View {
    let visit: Visit

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(visit.petName, systemImage: visit.petType.systemImage)
                    .font(.headline)
                Spacer()
                StatusBadgeView(status: visit.status)
            }
            Text(visit.address)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(visit.scheduledWindow.formattedTimeRange)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - StatusBadgeView

private struct StatusBadgeView: View {
    let status: VisitStatus

    var body: some View {
        Text(status.displayName)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(.white)
            .background(status.color, in: Capsule())
    }
}

// MARK: - VisitStatus Extensions

private extension VisitStatus {
    var displayName: String {
        switch self {
        case .upcoming:   return "Upcoming"
        case .enRoute:    return "En Route"
        case .inProgress: return "In Progress"
        case .completed:  return "Completed"
        case .cancelled:  return "Cancelled"
        }
    }

    var color: Color {
        switch self {
        case .upcoming:   return .blue
        case .enRoute:    return .orange
        case .inProgress: return .yellow
        case .completed:  return .green
        case .cancelled:  return Color(.secondaryLabel)
        }
    }
}

// MARK: - PetType Extension

private extension PetType {
    var systemImage: String {
        switch self {
        case .dog: return "pawprint.fill"
        case .cat: return "pawprint"
        }
    }
}

// MARK: - ScheduledWindow Extension

private extension ScheduledWindow {
    var formattedTimeRange: String {
        let fmt: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }
        return "\(fmt(start)) – \(fmt(end))"
    }
}

// MARK: - Preview

#Preview {
    VisitListView(viewModel: VisitListViewModel())
}
