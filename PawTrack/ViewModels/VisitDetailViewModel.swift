import Foundation

@MainActor
final class VisitDetailViewModel: ObservableObject {
    @Published private(set) var visit: Visit
    @Published private(set) var isUpdating = false
    @Published private(set) var errorMessage: String?

    init(visit: Visit) {
        self.visit = visit
    }

    var nextStatus: VisitStatus? {
        visit.status.nextStatus
    }

    var canAdvanceStatus: Bool {
        nextStatus != nil && !isUpdating
    }

    var timelineStatuses: [VisitStatus] {
        VisitStatus.orderedTransitionSteps
    }

    var primaryActionTitle: String? {
        guard let nextStatus else { return nil }
        return "Mark as \(nextStatus.title)"
    }

    func timestamp(for status: VisitStatus) -> Date? {
        visit.timestamp(for: status)
    }

    func advanceToNextStatus() {
        guard !isUpdating else { return }
        guard let updatedVisit = visit.advancingToNextStatus() else { return }

        isUpdating = true
        errorMessage = nil
        visit = updatedVisit
        isUpdating = false
    }

    func clearError() {
        errorMessage = nil
    }
}
