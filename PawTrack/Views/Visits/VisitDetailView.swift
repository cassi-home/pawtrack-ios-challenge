import SwiftUI
import UIKit

/// Full visit information plus the sequential status-transition control (Required Feature #2).
///
/// Reads the live `VisitState` from the view model by id, so it always shows the single
/// source of truth and any change here is reflected back in the list. The transition
/// control surfaces only the *next* legal step; at a terminal status it shows a summary
/// instead of an action.
struct VisitDetailView: View {
    let viewModel: VisitListViewModel
    let visitID: String

    // Photo-capture UI state.
    @State private var pickerSource: PickerSource?
    @State private var showPermissionAlert = false

    /// Which image source the picker sheet should present. Identifiable so it can drive
    /// `.sheet(item:)`, and maps to the underlying `UIImagePickerController.SourceType`.
    private enum PickerSource: Identifiable {
        case camera, library
        var id: Self { self }
        var uiSourceType: UIImagePickerController.SourceType {
            self == .camera ? .camera : .photoLibrary
        }
    }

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
        .sheet(item: $pickerSource) { source in
            CameraPicker(sourceType: source.uiSourceType) { image in
                Task { await viewModel.addPhoto(image, to: visitID) }
            }
            .ignoresSafeArea()
        }
        .alert("Camera Access Needed", isPresented: $showPermissionAlert) {
            Button("Open Settings") { CameraPermission.openSettings() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable camera access in Settings to take photos of your visits.")
        }
    }

    // MARK: - Photo Capture Flow

    /// Routes the "Take Photo" tap through camera authorization, deferring to a Settings
    /// alert when access is denied or restricted.
    private func handleCameraTap() {
        switch CameraPermission.status {
        case .authorized:
            pickerSource = .camera
        case .notDetermined:
            Task {
                if await CameraPermission.requestAccess() {
                    pickerSource = .camera
                } else {
                    showPermissionAlert = true
                }
            }
        default: // .denied, .restricted, and any future case
            showPermissionAlert = true
        }
    }

    /// Resolves a pre-existing bundle photo name to a URL. No such assets ship, so this
    /// returns `nil` and `VisitPhotoView` shows its unavailable placeholder.
    private func bundleURL(for name: String) -> URL? {
        let ns = name as NSString
        return Bundle.main.url(forResource: ns.deletingPathExtension, withExtension: ns.pathExtension)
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

            photosSection(state)
            timelineSection(state)
            actionSection(state)
        }
    }

    // MARK: - Photos

    private func photosSection(_ state: VisitState) -> some View {
        let captured = state.capturedPhotoURLs
        let preExisting = state.visit.photos
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

        return Section("Photos") {
            if captured.isEmpty && preExisting.isEmpty {
                Text("No photos yet")
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: columns, spacing: 8) {
                    // Newly captured photos load real pixels from disk.
                    ForEach(captured, id: \.self) { url in
                        VisitPhotoView(url: url)
                    }
                    // Pre-existing bundle refs have no shipped asset → graceful placeholder.
                    ForEach(Array(preExisting.enumerated()), id: \.offset) { _, name in
                        VisitPhotoView(url: bundleURL(for: name))
                    }
                }
                .padding(.vertical, 4)
            }

            // A Menu anchors its popover to the button itself, so the options appear
            // next to "Add Photo" rather than floating near the top of the screen.
            Menu {
                if CameraPermission.isCameraAvailable {
                    Button {
                        handleCameraTap()
                    } label: {
                        Label("Take Photo", systemImage: "camera")
                    }
                }
                Button {
                    pickerSource = .library
                } label: {
                    Label("Choose from Library", systemImage: "photo.on.rectangle")
                }
            } label: {
                Label("Add Photo", systemImage: "camera")
            }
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
