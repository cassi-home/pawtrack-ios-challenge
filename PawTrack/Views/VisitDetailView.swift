import SwiftUI
import PhotosUI
import AVFoundation
import UIKit

struct VisitDetailView: View {
    @StateObject private var viewModel: VisitDetailViewModel

    private let photoStore = PhotoStore()

    @State private var isPhotoSourceDialogPresented = false
    @State private var isPhotoLibraryPresented = false
    @State private var isCameraPresented = false
    @State private var isCameraPermissionAlertPresented = false
    @State private var selectedPhotoItem: PhotosPickerItem?

    init(visit: Visit) {
        _viewModel = StateObject(wrappedValue: VisitDetailViewModel(visit: visit))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                visitSummaryCard
                statusTimelineCard
                photoCaptureCard
                visitNotesCard
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(viewModel.visit.displayPetName)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            bottomActionBar
        }
        .alert("Unable to Update Visit", isPresented: errorIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "Something went wrong.")
        }
        .alert("Camera Access Needed", isPresented: $isCameraPermissionAlertPresented) {
            Button("Cancel", role: .cancel) {}
            Button("Open Settings") {
                openAppSettings()
            }
        } message: {
            Text("Enable camera access in Settings to take a proof-of-service photo.")
        }
        .confirmationDialog("Attach Proof of Service Photo", isPresented: $isPhotoSourceDialogPresented, titleVisibility: .visible) {
            Button("Take Photo") {
                handleTakePhotoTapped()
            }

            Button("Choose from Library") {
                isPhotoLibraryPresented = true
            }

            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(
            isPresented: $isPhotoLibraryPresented,
            selection: $selectedPhotoItem,
            matching: .images
        )
        .sheet(isPresented: $isCameraPresented) {
            CameraImagePicker { image in
                Task {
                    await viewModel.addPhoto(image)
                }
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }

            Task {
                await loadSelectedPhoto(from: newItem)
            }
        }
    }
    private var photoCaptureCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                Text("Proof of Service Photos")
                    .font(.headline)

                Spacer()

                Button {
                    isPhotoSourceDialogPresented = true
                } label: {
                    Label("Add Photo", systemImage: "camera")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.visit.status != .inProgress || viewModel.isUpdating)
            }

            if viewModel.visit.status != .inProgress {
                Text("Photos can be added once the visit is marked In Progress.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if viewModel.visit.photos.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    Text("No photos added yet")
                        .font(.subheadline.weight(.semibold))

                    Text("Capture a photo from the camera or choose one from the library as proof of service.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(viewModel.visit.photos) { photo in
                            photoThumbnail(for: photo)
                        }
                    }
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func photoThumbnail(for photo: VisitPhoto) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let image = photoStore.loadImage(for: photo) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(.tertiarySystemGroupedBackground))

                        Image(systemName: "photo")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(width: 120, height: 120)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let createdAt = photo.createdAt {
                Text(createdAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func handleTakePhotoTapped() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isCameraPresented = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted {
                        isCameraPresented = true
                    } else {
                        isCameraPermissionAlertPresented = true
                    }
                }
            }
        case .denied, .restricted:
            isCameraPermissionAlertPresented = true
        @unknown default:
            isCameraPermissionAlertPresented = true
        }
    }

    private func loadSelectedPhoto(from item: PhotosPickerItem) async {
        defer { selectedPhotoItem = nil }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                return
            }

            await viewModel.addPhoto(image)
        } catch {
            return
        }
    }

    private func openAppSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(settingsURL)
    }

    private var visitSummaryCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Visit Details")
                .font(.headline)

            detailRow(title: "Pet", value: viewModel.visit.displayPetName)
            detailRow(title: "Type", value: viewModel.visit.petType.capitalized)
            detailRow(title: "Owner", value: viewModel.visit.ownerName)
            detailRow(title: "Address", value: viewModel.visit.displayAddress)
            detailRow(title: "Scheduled Window", value: viewModel.visit.scheduledWindow.timeRangeText)
            detailRow(title: "Current Status", value: viewModel.visit.status.title)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var statusTimelineCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Status Timeline")
                .font(.headline)

            ForEach(Array(viewModel.timelineStatuses.enumerated()), id: \.element) { index, status in
                StatusTimelineRowView(
                    status: status,
                    timestamp: viewModel.timestamp(for: status),
                    state: timelineState(for: status),
                    showsConnector: index < viewModel.timelineStatuses.count - 1
                )
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var visitNotesCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Care Notes")
                .font(.headline)

            detailParagraph(
                title: "Visit Notes",
                value: viewModel.visit.notes,
                fallback: "No visit notes provided."
            )

            detailParagraph(
                title: "Special Instructions",
                value: viewModel.visit.specialInstructions,
                fallback: "No special instructions provided."
            )
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private var bottomActionBar: some View {
        VStack(spacing: 0) {
            Divider()

            if let primaryActionTitle = viewModel.primaryActionTitle {
                Button {
                    Task {
                        await viewModel.advanceToNextStatus()
                    }
                } label: {
                    if viewModel.isUpdating {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    } else {
                        Text(primaryActionTitle)
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!viewModel.canAdvanceStatus)
                .padding()
                .background(.ultraThinMaterial)
            } else {
                Text("Visit completed")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.ultraThinMaterial)
            }
        }
    }

    private func detailRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.body)
                .foregroundStyle(.primary)
        }
    }

    private func detailParagraph(title: String, value: String?, fallback: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(displayValue(for: value, fallback: fallback))
                .font(.body)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func displayValue(for value: String?, fallback: String) -> String {
        let trimmedValue = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedValue.isEmpty ? fallback : trimmedValue
    }

    private func timelineState(for status: VisitStatus) -> StatusTimelineRowView.State {
        let orderedStatuses = viewModel.timelineStatuses
        guard let currentIndex = orderedStatuses.firstIndex(of: viewModel.visit.status),
              let statusIndex = orderedStatuses.firstIndex(of: status) else {
            return .upcoming
        }

        if statusIndex < currentIndex {
            return .completed
        }

        if statusIndex == currentIndex {
            return .current
        }

        if statusIndex == currentIndex + 1 {
            return .next
        }

        return .upcoming
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.clearError()
                }
            }
        )
    }
}

private struct StatusTimelineRowView: View {
    enum State {
        case completed
        case current
        case next
        case upcoming
    }

    let status: VisitStatus
    let timestamp: Date?
    let state: State
    let showsConnector: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Circle()
                    .fill(indicatorColor)
                    .frame(width: 12, height: 12)
                    .overlay {
                        if state == .current {
                            Circle()
                                .stroke(indicatorColor.opacity(0.25), lineWidth: 6)
                                .frame(width: 20, height: 20)
                        }
                    }
                    .padding(.top, 4)

                if showsConnector {
                    Rectangle()
                        .fill(connectorColor)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 6)
                }
            }
            .frame(width: 20)

            VStack(alignment: .leading, spacing: 4) {
                Text(status.title)
                    .font(.body.weight(state == .current ? .semibold : .regular))
                    .foregroundStyle(textColor)

                if let timestamp {
                    if state == .completed {
                        Text("Completed at \(timestamp.formatted(date: .omitted, time: .shortened))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(timestamp.formatted(date: .omitted, time: .shortened))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text(timestampPlaceholder)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var indicatorColor: Color {
        switch state {
        case .completed:
            return .green
        case .current:
            return .blue
        case .next:
            return .orange
        case .upcoming:
            return Color(.systemGray3)
        }
    }

    private var connectorColor: Color {
        switch state {
        case .completed, .current:
            return indicatorColor.opacity(0.35)
        case .next, .upcoming:
            return Color(.systemGray5)
        }
    }

    private var textColor: Color {
        switch state {
        case .upcoming:
            return .secondary
        case .completed, .current, .next:
            return .primary
        }
    }

    private var timestampPlaceholder: String {
        switch state {
        case .completed:
            return "Completed"
        case .current:
            return "Current step"
        case .next:
            return "Next available"
        case .upcoming:
            return "Not available yet"
        }
    }
}

#Preview {
    NavigationStack {
        VisitDetailView(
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
                status: .inProgress,
                notes: "Biscuit needs medication with breakfast and should be let out in the backyard after eating.",
                photos: [],
                specialInstructions: "Please make sure the back gate is latched before leaving.",
                statusTimestamps: VisitStatusTimestamps(
                    enRouteAt: Date().addingTimeInterval(-60 * 20),
                    inProgressAt: Date().addingTimeInterval(-60 * 5),
                    completedAt: nil
                )
            )
        )
    }
}

#Preview {
    NavigationStack {
        VisitDetailView(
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
                status: .inProgress,
                notes: "Biscuit needs medication with breakfast and should be let out in the backyard after eating.",
                photos: [],
                specialInstructions: "Please make sure the back gate is latched before leaving.",
                statusTimestamps: VisitStatusTimestamps(
                    enRouteAt: Date().addingTimeInterval(-60 * 20),
                    inProgressAt: Date().addingTimeInterval(-60 * 5),
                    completedAt: nil
                )
            )
        )
    }
}

private struct CameraImagePicker: UIViewControllerRepresentable {
    let onImagePicked: (UIImage) -> Void

    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        Coordinator(onImagePicked: onImagePicked, dismiss: dismiss)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.allowsEditing = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        private let onImagePicked: (UIImage) -> Void
        private let dismiss: DismissAction

        init(onImagePicked: @escaping (UIImage) -> Void, dismiss: DismissAction) {
            self.onImagePicked = onImagePicked
            self.dismiss = dismiss
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            dismiss()
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                onImagePicked(image)
            }

            dismiss()
        }
    }
}
