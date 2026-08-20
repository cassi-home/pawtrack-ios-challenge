import SwiftUI

/// A single row in the visit list: pet name, address, scheduled time window, and a
/// color-coded status badge. Reads through the DTO's display fallbacks so `null`/empty
/// source data renders gracefully rather than blank.
struct VisitRowView: View {
    let state: VisitState

    private var visit: Visit { state.visit }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(visit.displayPetName)
                    .font(.headline)

                Label(visit.displayAddress, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Label(visit.displayTimeWindow, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            // The badge reflects live runtime status (VisitState), not the decoded DTO,
            // so a transition made in detail updates the row automatically.
            StatusBadge(status: state.status)
        }
        .padding(.vertical, 4)
        .labelStyle(.compact)
        // Read the row as one VoiceOver element in a natural order instead of four
        // fragments; the trailing status is spoken last.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(visit.displayPetName), \(visit.displayAddress), \(visit.displayTimeWindow), \(state.status.displayName)"
        )
    }
}

/// Tightens the default `Label` spacing for the secondary metadata lines.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}

private extension LabelStyle where Self == CompactLabelStyle {
    static var compact: CompactLabelStyle { CompactLabelStyle() }
}

#Preview {
    List {
        VisitRowView(state: VisitState(visit: Visit(
            id: "v_001", petName: "Biscuit", petType: "dog", ownerName: "Sarah Chen",
            address: "742 Evergreen Terrace", scheduledWindow: nil,
            status: .upcoming, notes: "", photos: [], specialInstructions: nil
        )))
    }
}
