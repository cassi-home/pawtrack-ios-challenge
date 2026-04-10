# PawTrack — Design Decisions

## Architecture
I structured the app using a lightweight SwiftUI + MVVM approach with a small services layer for persistence. The goal here was to keep responsibilities clear without introducing unnecessary abstraction for a time‑boxed take‑home.

Views are responsible only for presentation and user interaction, while `ObservableObject` view models coordinate state transitions and persistence through `VisitStore` and `PhotoStore`. Domain logic (for example, sequential visit status transitions) lives on the `Visit` model itself so that business rules remain consistent regardless of where the model is used. This keeps state transitions deterministic and prevents UI layers from becoming the source of truth for workflow rules.

I considered introducing a repository layer or a shared global store, but chose not to because the current scale of the problem did not justify the extra indirection. Instead, dependency injection via initializer parameters keeps the code testable and predictable while staying simple.

Trade‑off: this approach favors clarity and speed of iteration over scalability. In a production app, I would likely centralize persistence behind a shared data store or adopt SwiftData/Core Data depending on sync requirements.


## Data Modeling
The provided JSON was treated as seed data and loaded at launch, then merged with locally persisted visit updates stored on disk. This allows the app to behave like a real offline‑capable workflow tool where visit progress and attached photos persist across launches.

Rather than mutating the bundled dataset directly, I layered persisted visit updates on top of the baseline JSON using visit IDs as the merge key. This keeps the initial dataset deterministic while still allowing local state changes.

I also added structured timestamp storage (`VisitStatusTimestamps`) instead of storing timeline state implicitly. This makes the status timeline UI a direct projection of model state rather than a derived guess.

Trade‑off: a file‑backed JSON store is intentionally simple and appropriate for the scope of the assignment. A production implementation would likely migrate to SwiftData/Core Data for indexing, relationships, and background writes.


## Data Quality
The dataset included a few realistic edge cases such as missing addresses and pets without names. Instead of assuming ideal inputs, I handled these cases explicitly with safe display fallbacks (for example, “Unknown Pet” and “Address unavailable”).

This keeps the UI resilient and reflects how production apps typically need to tolerate incomplete upstream data.

I also avoided tightly coupling UI formatting to raw JSON structure by introducing computed display properties on `Visit`. That keeps presentation concerns separate from transport concerns.


## State Management
Visit status transitions are enforced sequentially: Upcoming → En Route → In Progress → Completed.

Rather than allowing arbitrary mutation of status values, I exposed a single “next status” progression path and recorded timestamps at each transition. This ensures the timeline always reflects a valid progression and prevents inconsistent intermediate states.

Business rules for transitions live inside the model layer instead of views. View models coordinate persistence and UI updates, but they do not define transition rules themselves. This keeps logic centralized and easier to reason about.

Trade‑off: this assumes a strictly linear workflow. If visits later supported branching states (for example skipped, canceled, reassigned), I would move transition handling into a dedicated state machine abstraction.


## Photo Storage
Proof‑of‑service photos are stored on disk in the app’s Application Support directory, while metadata (IDs and timestamps) are stored alongside visits in the persisted visit JSON.

This separates binary storage from structured visit data and keeps serialization fast and predictable. The visit model only needs to reference photo identifiers rather than embed image data.

For photo capture:
- the photo library flow uses SwiftUI’s native `PhotosPicker`
- the camera flow uses a small UIKit wrapper around `UIImagePickerController`

UIKit was introduced intentionally here because SwiftUI does not currently provide a native camera capture interface. Wrapping `UIImagePickerController` allowed the feature to remain consistent with system behavior while keeping the integration isolated to a single component.

Trade‑off: this approach keeps implementation simple and platform‑native, but does not yet include background image processing or thumbnail caching. Those would be natural next steps for performance at scale.


## Starter Code
I preserved the overall structure of the starter project and extended it incrementally rather than restructuring early. This kept changes easy to follow and ensured the original navigation scaffolding remained intact.

I replaced the placeholder settings surface with a lightweight `SettingsView` that reflects camera permission state. Since photo capture was the only permission‑sensitive feature added during the exercise, this provided a meaningful use of the existing tab without introducing speculative settings.

I also introduced:
- `VisitStore` for visit persistence
- `PhotoStore` for image storage
- model helpers for timeline derivation
- status transition enforcement logic

These additions were scoped to support requested functionality without expanding beyond the assignment.


## What I'd Do With More Time
If this were extended into a production feature set, I would focus next on:

- introducing a shared persistence layer so list and detail screens observe a single source of truth
- adding thumbnail generation and caching for attached photos
- supporting deletion and reordering of proof‑of‑service photos
- expanding the settings surface to include photo library permission visibility alongside camera access
- adding unit tests around status transitions and persistence merge behavior
- introducing structured error handling and retry affordances for disk operations

I would also consider migrating persistence to SwiftData if the app needed richer relationships or background synchronization support.
