import SwiftUI

struct VisitRowView: View {
    let visit: Visit

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(visit.displayPetName)
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text(visit.displayAddress)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 12)

                StatusBadgeView(status: visit.status)
            }

            Text(visit.scheduledWindow.timeRangeText)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }
}

private struct StatusBadgeView: View {
    let status: VisitStatus

    var body: some View {
        Text(status.title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(statusColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(statusColor.opacity(0.12))
            .clipShape(Capsule())
    }

    private var statusColor: Color {
        switch status {
        case .upcoming:
            return .gray
        case .enRoute:
            return .blue
        case .inProgress:
            return .orange
        case .completed:
            return .green
        }
    }
}

#Preview {
    List {
        VisitRowView(
            visit: Visit(
                id: "preview_visit",
                petName: "Biscuit",
                petType: "dog",
                ownerName: "Sarah Chen",
                address: "742 Evergreen Terrace",
                scheduledWindow: ScheduledWindow(
                    start: Date(),
                    end: Date().addingTimeInterval(60 * 60)
                ),
                status: .upcoming,
                notes: "Biscuit needs medication with breakfast.",
                photos: [],
                specialInstructions: "Pills are in the kitchen cabinet above the sink."
            )
        )
    }
    .listStyle(.plain)
}
