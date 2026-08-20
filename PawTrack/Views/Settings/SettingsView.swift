import SwiftUI

/// Minimal Settings tab. Replaces the starter placeholder with real content: app
/// identity and version, read from the bundle.
struct SettingsView: View {
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Version", value: Self.appVersion)
                    LabeledContent("Today", value: "April 3, 2026")
                } header: {
                    Text("About")
                } footer: {
                    Text("PawTrack shows your assigned visits for the day. \"Today\" is fixed to the mock data's date.")
                }
            }
            .navigationTitle("Settings")
        }
    }

    private static var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
}
