import Foundation

/// Runtime state layered on top of an immutable `Visit` DTO.
///
/// The decoded `Visit` stays pure and re-fetchable; everything that changes while a
/// sitter works a visit — the current status, when each status was reached, and any
/// photos captured this session — lives here. This is the single source of truth the
/// list and detail views share, so a change made in detail is reflected in the list.
///
/// `capturedPhotoURLs` holds lightweight file `URL`s (from `PhotoStore`, added in a
/// later stage), never `UIImage`s, to keep the model memory-safe.
struct VisitState: Identifiable {
    let visit: Visit
    var status: VisitStatus
    var statusTimestamps: [VisitStatus: Date]
    var capturedPhotoURLs: [URL]

    var id: String { visit.id }

    init(visit: Visit) {
        self.visit = visit
        self.status = visit.status
        self.statusTimestamps = [:]
        self.capturedPhotoURLs = []
    }
}
