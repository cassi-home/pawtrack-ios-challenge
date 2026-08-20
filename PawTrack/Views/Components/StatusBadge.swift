import SwiftUI

/// A reusable, color-coded status pill.
///
/// Status is signaled through three redundant channels — color, an SF Symbol, and a
/// text label — so it never relies on color alone (accessibility) and reads correctly
/// under VoiceOver, grayscale, and color-blind conditions. Colors are semantic system
/// colors, so they adapt to light and dark mode automatically.
struct StatusBadge: View {
    let status: VisitStatus

    var body: some View {
        Label {
            Text(status.displayName)
        } icon: {
            Image(systemName: status.iconName)
        }
        .labelStyle(.titleAndIcon)
        .font(.caption.weight(.semibold))
        .foregroundStyle(status.tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(status.tint.opacity(0.15), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(status.displayName)")
    }
}

// MARK: - Presentation Mapping

/// Visual attributes live in the view layer so `VisitStatus` stays a pure, SwiftUI-free model.
private extension VisitStatus {
    var iconName: String {
        switch self {
        case .upcoming: return "clock"
        case .enRoute: return "figure.walk"
        case .inProgress: return "hourglass"
        case .completed: return "checkmark.circle.fill"
        case .cancelled: return "xmark.circle.fill"
        case .unknown: return "questionmark.circle"
        }
    }

    var tint: Color {
        switch self {
        case .upcoming: return .blue
        case .enRoute: return .orange
        case .inProgress: return .purple
        case .completed: return .green
        case .cancelled: return .red
        case .unknown: return .gray
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        ForEach(VisitStatus.allCases, id: \.self) { StatusBadge(status: $0) }
    }
    .padding()
}
