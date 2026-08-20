# AI / Agent Development Guidelines

## General
- Prefer simple, readable code over clever abstractions.
- Follow Swift API Design Guidelines.

## Documentation

- Public APIs and non-obvious behavior should be documented.
- Update documentation when behavior changes.
- Prefer self-documenting code over excessive comments.

## Swift
- Use `let` by default; use `var` only when mutation is required.
- Avoid force unwraps (`!`) unless there is a documented, safe reason.
- Avoid implicitly unwrapped optionals except for framework-required cases.
- Prefer `guard` for early exits and clearer control flow.
- Keep types small and focused.
- Use meaningful names; avoid abbreviations unless they are standard Apple terminology.

## SwiftUI
- Keep views declarative and lightweight.
- Move business logic out of `View` structs and into view models, models, services, or reducers. This is the single rule that governs all "keep X out of views" guidance below (media loading, persistence, etc.).
- Use `@State` for local view-only state.
- Use `@Binding` for parent-owned mutable state.
- Prefer the Observation framework (`@Observable`) for new development.
- Use `@State` when a view owns an observable model.
- Use `@Bindable` when a child view requires editable access to an observable model.
- Use environment-based dependency injection sparingly and only for app-wide concerns.
- Avoid multiple sources of truth for the same state.
- Keep business logic outside of SwiftUI views.
- Avoid large `body` implementations; extract subviews when readability suffers.
- Do not perform network requests directly inside `body`.

## Architecture
- Separate UI, domain logic, networking, persistence, and navigation where practical.
- Prefer dependency injection over singletons for testable code.
- Keep platform/framework code isolated from business rules when reasonable.
- Avoid over-engineering for small features, but preserve clear boundaries.

## Scope Control

- Make the smallest change necessary to satisfy the request.
- Do not rewrite unrelated code.
- Preserve existing behavior unless the request explicitly requires a change.
- Do not introduce new architectural patterns without clear justification.
- If a request requires significant architectural changes, document tradeoffs before implementation.

## Concurrency
- Prefer Swift Concurrency (`async`/`await`) for new asynchronous code.
- Update UI state on the main actor.
- Mark UI-facing observable types with `@MainActor` when appropriate.
- Avoid blocking the main thread.
- Handle cancellation for long-running tasks.

## Networking
- Centralize networking behavior instead of scattering `URLSession` calls across views.
- Decode API responses into strongly typed models.
- Handle loading, success, empty, and error states explicitly.
- Do not assume network availability.
- Avoid logging sensitive request or response data.

## Privacy & Security

- Never commit secrets, API keys, tokens, certificates, provisioning profiles, or personal data.
- Store sensitive user data in Keychain rather than UserDefaults.
- Use HTTPS for all network communication.
- Avoid logging personally identifiable information.
- Do not transmit private code, credentials, or user data to external services without approval.

## Images, Media, Thumbnails and Video Playback

- Use appropriately sized images for the display context.
- Prefer thumbnail-first rendering; load full-resolution assets only when needed.
- Downsample large images before display when practical.
- Generate thumbnails asynchronously.
- Never generate thumbnails on the main thread.
- Cache expensive image and video thumbnails.
- Use `AVAssetImageGenerator` for video preview generation.
- Avoid regenerating thumbnails during SwiftUI view updates.
- Load images, thumbnails, and media metadata asynchronously.
- Prefer lazy loading for large media collections.
- Design media grids and lists to scale to large collections without loading all assets simultaneously.
- Avoid holding large image collections in memory when thumbnails are sufficient.
- Use bundle URLs directly for bundled media rather than copying files locally.

- Use `VideoPlayer` for simple SwiftUI playback when custom controls and advanced playback features are not required.
- Use `AVPlayerViewController` via `UIViewControllerRepresentable` when the app needs system playback controls, scrubbing, full-screen behavior, subtitles, AirPlay, or Picture in Picture.
- Keep `AVPlayer` instances owned by a stable state object or view model, not recreated directly inside a SwiftUI `body`.
- Do not create a new `AVPlayer` every time a SwiftUI view redraws.
- Pause playback when the view disappears unless background playback is explicitly intended.
- Release player references when playback is no longer needed.
- Observe playback state intentionally and clean up observers when no longer needed.
- Handle playback errors and unavailable media gracefully.
- Do not enable Picture in Picture, background audio, AirPlay, or entitlement-related behavior without confirming app requirements.

(Keep media-loading logic out of SwiftUI views — see the SwiftUI section.)

## Persistence

- Store only the minimum data needed, preferably stable identifiers rather than full objects.
- For small, simple preferences or lightweight lists, prefer `UserDefaults`.
- Use SQLite, SwiftData, or Core Data only if the data model becomes larger, relational, query-heavy, or needs more robust migration support.
- Avoid storing large media, thumbnails, or full asset metadata in `UserDefaults`.
- For a most-recently-used list, use LRU semantics: on re-access move the item to the front rather than duplicating it, preserve ordering so the most recent appears first, and evict the oldest once the list exceeds its cap.
- Keep persistence logic out of SwiftUI views (see the SwiftUI section); use a store, service, or view model.

(The recently-viewed feature's concrete spec and required tests live in `PROJECT_RULES.md`.)

## Testing
- Add unit tests for business logic, parsing, formatting, and state transitions.
- Add UI tests for critical user flows when practical.
- Run the test suite before merging any feature, bug fix, or refactor.
- Add or update tests when changing business logic, state management, parsing, formatting, networking, persistence, or navigation behavior.
- Do not remove, skip, or weaken existing tests unless explicitly justified.
- Test both success and failure paths.
- Include tests for empty states, loading states, error states, and edge cases.
- Prefer unit tests for view models, services, models, and pure logic. (Keeping business logic out of views — see the SwiftUI section — is what makes this testable.)
- Use dependency injection so networking, persistence, dates, UUIDs, and clocks can be mocked or controlled in tests.
- Avoid tests that depend on real network calls, live APIs, system time, or execution order.
- Keep UI tests focused on critical user flows rather than every visual detail.
- When fixing a bug, add a regression test when practical.
- AI-generated code is not complete until it compiles, relevant tests pass, and the change has been manually reviewed.
- If tests cannot be run locally, document what was not tested and why.

## Accessibility
- Provide accessibility labels for interactive controls when the visible label is insufficient.
- Support Dynamic Type where practical.
- Avoid color-only communication of state.
- Maintain sufficient contrast.
- Ensure tappable targets are reasonably sized.

## Performance
- Avoid unnecessary work in SwiftUI `body`.
- Be careful with expensive computed properties in views.
- Use lazy containers for large lists or grids.
- Avoid retain cycles in closures.
- Profile before making major performance optimizations.

## Xcode Project Safety

- Do not modify Xcode project settings, signing settings, bundle identifiers, entitlements, deployment targets, or build configurations unless explicitly requested.
- Do not add new Swift Packages or third-party dependencies without approval.
- Do not rename targets, schemes, asset catalogs, or project files without approval.
- Do not modify project-wide settings unrelated to the requested change.
