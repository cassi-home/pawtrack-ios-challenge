import AVFoundation
import UIKit

/// Thin wrapper around `AVCaptureDevice` camera-authorization, plus a Settings deep link
/// for the denied case. Keeps the permission dance out of the view.
enum CameraPermission {

    static var status: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    /// Whether the device actually has a usable camera (false on the Simulator).
    static var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    /// Prompts for camera access when undetermined; returns whether access is granted.
    static func requestAccess() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .video)
    }

    /// Opens this app's page in Settings so the user can flip a denied permission.
    @MainActor
    static func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
