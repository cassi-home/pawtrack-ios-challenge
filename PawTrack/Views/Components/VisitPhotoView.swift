import SwiftUI

/// Renders one visit photo from a file `URL`, loading it through `ImageLoader` in a
/// `.task` (never in `body`). Shows a progress placeholder while loading and a graceful
/// "unavailable" placeholder on failure.
///
/// The `url` is optional on purpose: the DTO's pre-existing `visit.photos` bundle names
/// have no shipped assets, so they resolve to `nil` and take the same unavailable path —
/// a placeholder, never a blank tile or a crash.
struct VisitPhotoView: View {
    let url: URL?

    @State private var phase: Phase = .loading

    private enum Phase {
        case loading
        case loaded(UIImage)
        case unavailable
    }

    var body: some View {
        // A clear square drives the layout (fits the grid column exactly); the image
        // fills it in an overlay and the trailing clipShape crops any overflow, so the
        // tile can never grow past its cell or bleed into a neighbor.
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { content }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .task(id: url) { await load() }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            Rectangle()
                .fill(.quaternary)
                .overlay { ProgressView() }
        case .loaded(let image):
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .accessibilityLabel("Visit photo")
        case .unavailable:
            Rectangle()
                .fill(.quaternary)
                .overlay {
                    Image(systemName: "photo")
                        .imageScale(.large)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Image unavailable")
        }
    }

    private func load() async {
        guard let url else {
            phase = .unavailable
            return
        }
        phase = .loading
        if let image = await ImageLoader.shared.image(for: url) {
            phase = .loaded(image)
        } else {
            phase = .unavailable
        }
    }
}
