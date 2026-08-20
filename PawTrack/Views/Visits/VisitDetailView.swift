import SwiftUI

/// Full visit information plus the sequential status-transition control (Required Feature #2).
///
/// Reads the live `VisitState` from the view model by id, so it always shows the single
/// source of truth and any change here is reflected back in the list. The transition
/// control surfaces only the *next* legal step; at a terminal status it shows a summary
/// instead of an action.
struct VisitDetailView: View {
    let viewModel: VisitListViewModel
    let visitID: String

    var body: some View {
        Group {
            if let state = viewModel.state(for: visitID) {
                detail(for: state)
            } else {
                ContentUnavailableView(
                    "Visit Unavailable",
                    systemImage: "questionmark.circle",
                    description: Text("This visit is no longer available.")
                )
            }
        }
        .navigationTitle("Visit")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detail(for state: VisitState) -> some View {
        let visit = state.visit
        return Form {
            header(state)

            Section("Visit Details") {
                LabeledContent("Owner", value: visit.ownerName)
                LabeledContent("Address", value: visit.displayAddress)
                LabeledContent("Scheduled", value: visit.displayTimeWindow)
            }

            if !visit.notes.isEmpty {
                Section("Notes") { Text(visit.notes) }
            }

            if let instructions = visit.specialInstructions, !instructions.isEmpty {
                Section("Special Instructions") {
                    Label(instructions, systemImage: "exclamationmark.bubble")
                        .foregroundStyle(.primary)
                }
            }

            timelineSection(state)
            actionSection(state)
        }
    }

    // MARK: - Header

    private func header(_ state: VisitState) -> some View {
        Section {
            HStack(spacing: 14) {
                Image(systemName: petSymbol(state.visit.petType))
                    .font(.title)
                    .foregroundStyle(.tint)
                    .frame(width: 44, height: 44)
                    .background(.tint.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(state.visit.displayPetName)
                        .font(.title2.bold())
                    Text(state.visit.petType.capitalized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                StatusBadge(status: state.status)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Status Timeline

    private func timelineSection(_ state: VisitState) -> some View {
        Section("Status") {
            if VisitStatus.activeSequence.contains(state.status) {
                ForEach(VisitStatus.activeSequence, id: \.self) { status in
                    timelineRow(status, state: state)
                }
            } else {
                // Terminal-but-off-flow (cancelled / unknown): no sequential timeline to show.
                Label(state.status.displayName, systemImage: "info.circle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func timelineRow(_ status: VisitStatus, state: VisitState) -> some View {
        let currentIndex = VisitStatus.activeSequence.firstIndex(of: state.status) ?? -1
        let rowIndex = VisitStatus.activeSequence.firstIndex(of: status) ?? 0
        let isReached = rowIndex <= currentIndex

        return HStack {
            Image(systemName: isReached ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(isReached ? Color.green : Color.secondary)
            Text(status.displayName)
                .foregroundStyle(isReached ? .primary : .secondary)
            Spacer()
            if let timestamp = state.statusTimestamps[status] {
                Text(timestamp, format: .dateTime.hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    // MARK: - Transition Control

    @ViewBuilder
    private func actionSection(_ state: VisitState) -> some View {
        Section {
            if let next = state.status.next {
                Button {
                    viewModel.transition(state.id, to: next)
                } label: {
                    // Center the title across the full width; the icon rides the leading
                    // edge as an overlay so it never shifts the text off-center.
                    Text(actionTitle(for: next))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .leading) {
                            Image(systemName: next.actionSymbol)
                        }
                }
                .buttonStyle(.borderedProminent)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } else {
                Label(terminalMessage(state.status), systemImage: terminalSymbol(state.status))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Presentation Helpers

    /// Call-to-action text for advancing *to* a given next status.
    private func actionTitle(for next: VisitStatus) -> String {
        switch next {
        case .enRoute: return "Start Heading Over"
        case .inProgress: return "Check In & Start Visit"
        case .completed: return "Complete Visit"
        default: return "Advance to \(next.displayName)"
        }
    }

    private func terminalMessage(_ status: VisitStatus) -> String {
        switch status {
        case .completed: return "Visit completed"
        case .cancelled: return "This visit was cancelled"
        default: return "No actions available"
        }
    }

    private func terminalSymbol(_ status: VisitStatus) -> String {
        switch status {
        case .completed: return "checkmark.seal.fill"
        case .cancelled: return "xmark.seal.fill"
        default: return "info.circle"
        }
    }

    private func petSymbol(_ petType: String) -> String {
        switch petType.lowercased() {
        case "dog": return "dog.fill"
        case "cat": return "cat.fill"
        default: return "pawprint.fill"
        }
    }
}

/// The SF Symbol for each transition action (view-layer presentation).
private extension VisitStatus {
    var actionSymbol: String {
        switch self {
        case .enRoute: return "figure.walk"
        case .inProgress: return "arrow.right.circle.fill"
        case .completed: return "checkmark.circle.fill"
        default: return "arrow.right"
        }
    }
}
