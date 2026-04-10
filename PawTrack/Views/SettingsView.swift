import SwiftUI
import AVFoundation

struct SettingsView: View {
    @State private var cameraAuthorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)

    var body: some View {
        NavigationStack {
            List {
                Section("Permissions") {
                    HStack {
                        Label("Camera Access", systemImage: "camera")

                        Spacer()

                        Text(cameraStatusText)
                            .foregroundStyle(.secondary)
                    }

                    if cameraAuthorizationStatus == .denied || cameraAuthorizationStatus == .restricted {
                        Button("Open Settings") {
                            openAppSettings()
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                refreshCameraStatus()
            }
        }
    }

    private var cameraStatusText: String {
        switch cameraAuthorizationStatus {
        case .authorized:
            return "Allowed"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .notDetermined:
            return "Not Requested"
        @unknown default:
            return "Unknown"
        }
    }

    private func refreshCameraStatus() {
        cameraAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }

    private func openAppSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        UIApplication.shared.open(settingsURL)
    }
}

#Preview {
    SettingsView()
}
