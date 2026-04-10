import Foundation

@MainActor
final class VisitDetailViewModel: ObservableObject {
    @Published private(set) var visit: Visit
    @Published private(set) var isUpdating = false
    @Published private(set) var errorMessage: String?

    private let visitStore: VisitStore

    init(visit: Visit, visitStore: VisitStore = VisitStore()) {
        self.visit = visit
        self.visitStore = visitStore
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

    func advanceToNextStatus() async {
        guard !isUpdating else { return }
        guard let updatedVisit = visit.advancingToNextStatus() else { return }

        isUpdating = true
        errorMessage = nil

        do {
            _ = try await visitStore.updateVisit(updatedVisit)
            visit = updatedVisit
        } catch {
            errorMessage = error.localizedDescription
        }

        isUpdating = false
    }

    func clearError() {
        errorMessage = nil
    }
}
