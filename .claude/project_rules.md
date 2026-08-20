## Project Context

This application is called **PawTrack**, a mobile app for pet sitters. Sitters receive daily visit assignments, can check in and out of visits, and capture photos as proof of service. Connectivity can be unreliable at client homes.

The application should be written using:
* SwiftUI for the UI Layer
* Swift 5.9

There is an existing tab view that we will continue to work within with 2 existing tabs: Visits and Settings.

The application consists of 3 required features that we will be building out in the Visits tab:

1. Visit List
* The Visits tab needs to display today's assigned visits in a scrollable list:
  * Assume today is: 2026-04-03
  * Each row should show:
    * Pet name
    * Address
    * Scheduled time window
    * Status badge (color-coded)
* The list should support pull-to-refresh. 
* Handle loading, empty, and error states appropriately.

2. Visit Detail + Status Transitions
* Tapping a visit opens a detail view showing all visit information. 
* The sitter can transition the visit through these statuses:
  * upcoming → en_route → in_progress → completed
  * Transitions must be sequential (no skipping steps)
  *  Each transition should record a timestamp
  * The UI should clearly indicate which transitions are available
  
3. Photo Capture
* From the detail view, the sitter can capture a photo (camera or photo library):
* Photos are associated with the visit
* Captured photos display in the detail view
* Handle camera permission denial gracefully (direct user to Settings)

If Time permits, we can implement one or both of the bonus features:

1. Offline Persistence
* Visits and captured photos persist locally so the app works after relaunch without network.
* If you implement this, describe your storage choice and sync strategy in DECISIONS.md.

2. Filter & Search
* Filter visits by status and search by pet name or address. 
* Filter state should survive navigation (going into detail and back).

## Data

* We will be using the provided MockData from `visits.json` and `pets.json`.
* There is an existing NetworkClient.

## Design System

* Reusable UI components should be preferred over one-off implementations.
* Any icons and assets should include both light and dark mode versions.

<!-- ## Images, Media, Thumbnails and Video Playback

General media, thumbnail, and playback rules: see `SWIFT_STANDARDS.md`. Legacybox-specific decisions:

### Thumbnails

* Cache generated thumbnails in a single in-memory, byte-bounded cache
  (`NSCache`) keyed by memory id, shared across the grid and recently-viewed
  surfaces. The cache is sized by total decoded bytes (`totalCostLimit`) and
  evicts automatically under system memory pressure.
* Cache only generated thumbnails, never the full-resolution originals.
* Eviction is intentionally non-deterministic (cost- and pressure-driven), not
  strict LRU; a cache miss simply regenerates the thumbnail off the main thread.

## Media Detail View

### Photos

* Photo assets must support pinch-to-zoom.
* Photo assets must support double-tap zoom.
* Photo assets must include a fullscreen icon that, when tapped, shows the image in full screen view.

## Scalability

* Keep thumbnail generation isolated behind a service layer.
* Keep recently viewed functionality isolated behind a store abstraction.
* Prefer feature-folder organization for:
  * Asset Browser
  * Media Detail
  * Design System
  * Shared Services
* New features should integrate with existing reusable components before introducing new implementations. -->