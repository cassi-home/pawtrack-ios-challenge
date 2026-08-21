# PawTrack — Design Decisions

## Architecture
> What pattern did you use and why? What trade-offs did you consider?

**MVVM with the Observation framework (`@Observable`), organized by feature folder.**

- `VisitListViewModel` (`@Observable`, `@MainActor`) is the **single source of truth** for
  visit runtime state. `VisitState` is a value type, so both the list and the detail screen
  read it (as snapshots) and mutate it *through the same view model* rather than holding their
  own copies — a status change or new photo in detail is reflected in the list automatically,
  with no manual syncing and no duplicated state.
- Views stay declarative and logic-free; all business logic lives in the model layer
  (`VisitStatus` transition rules) and the view model.
- `NetworkClient`, `PhotoStore`, and `VisitStore` are injected protocols/values, and the
  reference `today` and `Calendar` are injected too — together that's what makes the suite
  fully deterministic (see Tests).

**Trade-off considered:** a separate router/coordinator or per-screen view models. For an
app this size that felt like more structure than necessary. Keeping one view model as
the source of truth and passing a visit *id* through navigation keeps the data flow easy to
follow.

## Data Modeling
> How did you handle the provided data? Any issues you encountered?

I split the data into two types: one for what the server sends, and one for what changes as
the sitter works a visit.

- `Visit` is the server's data, decoded as-is. Its fields line up one-to-one with an entry in
  `visits.json`, and every property is a `let` (a constant), so once a visit is decoded nothing
  can quietly change it. That immutability is deliberate: because a `Visit` can't be edited after
  it's loaded, the app can re-fetch visits from the network at any time and trust they still
  match the server. `Visit` holds no app-only state, and its only logic is a few display
  fallbacks for missing values (see Data Quality).
- `VisitState` holds everything that changes while a sitter works a visit: the current `status`,
  a `statusTimestamps` map recording when each step happened, and `capturedPhotoURLs` for the
  photos taken this session. It wraps an immutable `Visit` rather than duplicating its fields.

Keeping these two apart means a network refresh can replace the server data without disturbing
the sitter's in-progress work, and the decoded `Visit` never accumulates fields that were never
part of the server payload.

`VisitStatus` is an enum with raw values matching the JSON strings and a custom decoder that
maps any unrecognized value to `.unknown` instead of throwing, so a status the backend adds
later still decodes cleanly instead of breaking the whole list.

**Timezone note:** the `…Z` timestamps are treated as **exact moments in time**, so both the displayed
time window and the today-filter use the **device's local timezone** (`autoupdatingCurrent`) —
a sitter sees each visit in the device's local time, which is what they actually care about.
Display and filter share the same timezone in the app only because both default to the device zone
(`autoupdatingCurrent`). A `09:00Z` window therefore reads as, e.g., 5:00 AM on a US-Eastern device;
for the mock data every visit still lands on Apr 3 in US zones. See the What I would do with more time section for how I would clarify this in production.

## Data Quality
> Did you encounter any issues with the provided data? How did you handle them?

`visits.json` contains deliberate issues; each is handled at decode/normalize time:

| Issue | Handling |
|---|---|
| `v_003` duplicated (same id twice) | Dedup by id in the view model, keeping the first. |
| `v_004` `petName: null`; various `specialInstructions: null` | Optional fields; display fallback "Unnamed pet", instructions section hidden when absent. |
| `v_005` empty `address` | Fallback "No address on file". |
| `v_006` inverted window (17:00 → 15:30) | `ScheduledWindow.isValid` (`start < end`) flags it; shown as "Time unavailable". |
| `v_007` `scheduledWindow: null` | Optional; "Time unavailable". |
| `status: "cancelled"` (outside the required flow) | Represented as a terminal, non-actionable badge. |
| `photos` referencing bundle files that don't ship (`v_007` has two, `v_008` has one) | Resolve to `nil` → graceful "image unavailable" placeholder, never a blank or crash. |

**Filter policy:** visits are filtered to *today* by window start date. "Today" is **pinned to a
fixed reference date** (`2026-04-03`, `VisitListViewModel.defaultToday`, wired in at
`PawTrackApp.swift`) because every visit in the mock data is authored for Apr 3 — a live `Date()`
would filter the whole sample away on any other day. The date is injectable, so a real build would
pass the current date instead. Visits whose window is missing or invalid can't be date-filtered,
so they are **kept** rather than silently dropped — a sitter is still assigned that work, and
hiding it would be worse than showing it with a "time unavailable" treatment.

## State Management
> How do you manage visit state transitions? Where does business logic live?

- The transition rules **live on `VisitStatus` itself and depend only on the status value** —
  given a status they return an answer without touching the UI, reading outside state, or
  changing anything, which makes them easy to test on their own. The actionable path is a fixed
  order held in `activeSequence`: `upcoming → enRoute → inProgress → completed`. Two helpers read
  from it: `next` returns the one status a visit is allowed to move to (the step right after its
  current one), and `canTransition(to:)` just checks whether a proposed status is that next step.
- When a visit has nowhere left to go, `next` is `nil`. That's the case for `completed` (the end
  of the path), and for `cancelled` and `unknown` (which aren't on the path at all). Because the
  UI only ever asks for `next`, it shows an action button when there is one and nothing when
  there isn't — it never needs to check for specific statuses.
- `VisitListViewModel.transition(_:to:at:)` enforces those rules: it advances only on a
  legal sequential step and records a timestamp; illegal transitions (skips, reversals,
  advancing a terminal visit) are ignored. The timestamp is an injectable parameter for
  deterministic tests.
- The detail UI surfaces **only the next allowed step** as a single primary button, and a
  summary line at terminal states — again driven entirely by `next`, not by view-side
  conditionals.

**Persistence & Sync (Offline Persistence bonus):** visits and captured photos persist so the
app works after relaunch without network.

- **Storage:** `VisitStore` writes the normalized snapshot as JSON (`PersistedVisit`) to
  `Documents/visit_cache.json`, off the main actor, best-effort (a missing/corrupt file is never
  fatal). This mirrors `PhotoStore`'s injectable-file design and is unit-tested with a
  temp file. Chosen over SwiftData for consistency with the app's value-type/injectable-store
  approach and lighter testing.
- **Sync strategy (offline-first merge):** on load, the network supplies visit *definitions*
  (address, window, notes); the sitter's *runtime state* (status, timestamps, photos) is overlaid
  and **wins** on conflict — those are the sitter's own actions with nowhere to push. A cold
  launch overlays from the on-disk snapshot; a pull-to-refresh overlays from the in-memory set
  (a superset of the snapshot) and skips the disk read. If the network fails on a **cold** launch
  the app loads entirely from the snapshot, erroring only when nothing is cached; if a list is
  **already on screen**, a failed refresh keeps it rather than reverting to a staler snapshot. A
  successful *empty* response clears the cache so unassigned visits can't resurface offline.
  (One caveat: the offline snapshot path isn't re-run through the today-filter the way a live
  fetch is. That's harmless today because `today` is pinned to Apr 3 and the cache only ever
  holds already-filtered visits — but a real build using a live `Date()` would want the
  offline path to re-filter, otherwise a day-old cache could surface a prior day's visits
  until the next successful fetch.)
  Mutations (transition, addPhoto) re-persist the snapshot.
- **Not** a write-back into `visits.json` — that stays the immutable server payload. A real app
  would push local changes to the backend with conflict resolution.

## Photo Storage
> How and where are captured photos stored? Why?

Captured photos are written to **disk as JPEGs, not held in memory**:

- `PhotoStore` writes each `UIImage` to `Documents/VisitPhotos/{visitId}_{uuid}.jpg`
  (compression ~0.8), off the main actor, and returns the file `URL`. Documents (not Caches)
  so the OS won't purge proof-of-service photos mid-session. The base directory is injectable
  for tests.
- `VisitState.capturedPhotoURLs` holds only those lightweight **URLs**, never `UIImage`s.
- `ImageLoader` (rewritten — see Starter Code) **downsamples** off the main thread via ImageIO
  (`CGImageSourceCreateThumbnailAtIndex`, bounded pixel size) into a thread-safe, byte-bounded
  `NSCache`, so a full-resolution camera frame is never fully decoded just to render a grid tile.
  `VisitPhotoView` renders through it in a `.task` with progress and "unavailable" placeholders.

**Persistence (Offline Persistence bonus — implemented):** the visit → photo association now
persists. Each photo is stored in the snapshot as a **filename** (not an absolute URL, which
could break across app-container path changes) and rebuilt at load against
`PhotoStore.directory`; a filename whose file no longer exists is dropped. See the Persistence
& Sync note under State Management.

## Starter Code
> Did you modify any of the provided code? What and why?

- **`Visit`** — made `petName`/`scheduledWindow`/`specialInstructions` optional (the `null`s
  were throwing the *entire* `[Visit]` decode, so the list silently showed an error), modeled
  `status` as an enum with `.unknown` fallback, and added validation + display fallbacks.
- **`VisitListViewModel`** — rewritten from a delegate-based class that mutated state and
  called its delegate **off the main actor** into an `@Observable @MainActor` model with an
  explicit `LoadState` enum. The delegate pattern is a poor fit for SwiftUI.
- **`ImageLoader`** — rewritten. The original blocked the main thread with synchronous
  `Data(contentsOf:)` and used a non-thread-safe `[URL: UIImage]` dictionary (a data race).
  It now reads/decodes off the main thread and caches into a byte-bounded, thread-safe
  `NSCache`. This also gives the previously-dead loader a real job as the photo render path.
- **`startPolling()` / `stopPolling()`** — **removed** during the view-model rewrite. They
  were dead code (no call sites), the `Timer` closure strongly captured `self` (a retain
  cycle), and 30-second polling doesn't fit an offline mock-data app that already refreshes
  via `.task` and pull-to-refresh. If real-time updates were needed, the right shape today is
  an `async` sequence / task tied to the view lifecycle, not a `Timer`.
- **`ContentView`** — placeholder tabs replaced with the real `VisitListView`
  (in a `NavigationStack`) and a real `SettingsView`.
- **`MockNetworkClient` / `NetworkClient`** — left as-is; the protocol was already
  well-suited for injecting a stub in tests.

## What I'd Do With More Time
> If this were a real project, what would you add or change next?

1. **Upload the sitter's changes to the server when the device comes back online.** Offline
   persistence is implemented locally today (see Persistence & Sync), but changes never leave
   the device. The next step is to treat each status transition and captured photo as a pending
   update: while the device is offline the updates queue up, and when connectivity returns they
   upload automatically (photos as file uploads, statuses with their timestamps), retrying failed
   ones. That queue is also what makes real conflict resolution possible — comparing the sitter's
   changes against the server's using the timestamps we already record — rather than the current
   local-always-wins rule.
2. **Filter & search:** filter by status, search by pet name/address, with filter state that
   survives navigation.
3. **Use the extra pet details in `pets.json`.** The app doesn't read `pets.json` at all today —
   every pet field it shows (name, type) comes from `visits.json`. That separate file has richer
   per-pet information the UI never surfaces: breed, age, weight, temperament, feeding
   instructions, and a vet contact. The next step is to load it, match each visit to its pet, and
   show those details on the detail screen. The two files share no pet id, so matching would have
   to be by pet name. That happens to work for the eight named visits in the mock data — each
   matches exactly one pet — but it isn't robust: `v_004` is a rabbit with a `null` `petName`, and
   `pets.json` has no rabbit entry at all (8 named pets, none matching), so that visit can't be
   joined either way, and name matching breaks entirely if two pets ever share a name.
   A real API should provide a stable pet id.
4. **Clarify the timezone semantics and implement accordingly.** The mock times are authored
   as UTC instants; I currently display and filter in the device's local timezone (treating
   them as exact moments in time — see Timezone note). The open question is whether a `…Z` time means
   "this exact instant" or "9 AM at the pet's location." I'd confirm this with the API/product
   owner, and if it's the latter, carry an **explicit per-visit timezone** so day-filtering and
   display use the *visit's* zone rather than assuming the sitter shares it.
5. **Clarify whether full-resolution photos are ever needed, and support it if so.** The
   `ImageLoader` currently caches only downsampled grid thumbnails. If a flow needs the full
   image — e.g. a pet parent tapping a photo to view it larger, or pinch-to-zoom — the loader
   should fetch full-resolution **on demand** for that view (a separate size/cache tier) rather
   than only ever holding thumbnails. The follow-on polish is then a full-screen viewer with
   pinch/double-tap zoom and delete-photo support.
6. **UI test coverage** for the capture and transition flows to complement the unit suite.
