# Reader UI and performance audit

> Research date: 14 December 2026. This is a code-path comparison and implementation plan, not a claim that the current Android build has been benchmarked on a physical device.

## Scope

Compared ComicShelf's current Flutter reader with the Mihon and Komikku reader lifecycle, archive loading and control layout. The goal is to reproduce proven interaction and resource-management patterns while keeping ComicShelf's Western-comic defaults (LTR, cover-first spreads and issue terminology).

## Findings in ComicShelf before this follow-up

### Reader controls and layout

Before the reader UI follow-ups, the reader placed back, title, bookmark, direction, reading mode, cover pairing, rotation, crop, background and fit controls in one top Row. PR #27 compacted the toolbar, and PR #31 (merged 15 December 2026) moved advanced controls into a grouped, scrollable settings bottom sheet. The top bar now focuses on back/title/bookmark/bookmarks/settings; the bottom page slider and tap-zone navigation remain separate.

### Page loading

CbzComicDocument.loadPageImage previously ran compute for every unique page request. Each worker invocation:
1. Opened a new InputFileStream for the same CBZ.
2. Parsed the ZIP directory again with ZipDecoder.decodeStream.
3. Scanned the archive entries linearly to find the requested page.
4. Read and decoded that image, resized it and encoded it again for the Flutter image widget.
5. Closed the stream and discarded the archive index.

That repeated archive setup is avoidable. The page cache did not deduplicate concurrent requests for the same page, and the reader did not impose a decode concurrency limit. Continuous mode's two-viewport scroll cache could create a burst of page widgets and page requests on a phone. Those specific issues were subsequently addressed by in-flight request deduplication, a bounded cache, a FIFO request limiter and one-viewport continuous-mode cache extent. The remaining gap is that the limiter is FIFO: it cannot promote the visible page ahead of queued speculative work or cancel obsolete queued requests after a jump/session change.

## Upstream behavior worth adopting

### Mihon

Relevant code:
- [PageLoader.kt](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/PageLoader.kt)
- [ArchivePageLoader.kt](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/ArchivePageLoader.kt)
- [ReaderActivity.kt](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/ReaderActivity.kt)
- [ReaderAppBars.kt](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/reader/appbars/ReaderAppBars.kt)

Mihon's PageLoader has an explicit lifecycle: getPages, asynchronous loadPage, onPageSelected for prioritization, retry support and recycle for resource cleanup. Its archive loader owns one ArchiveReader for the chapter session, enumerates entries once and exposes lazy page streams from that reader. The viewer is a separate abstraction, so loading and presentation modes are not the same responsibility.

The app bars are separated from page content and have distinct top/bottom responsibilities. The top bar focuses on navigation/title/bookmark and supported external actions; page navigation and reader settings are handled through dedicated controls/settings UI. Insets and display cutouts are accounted for.

### Komikku

Relevant code:
- [ArchivePageLoader.kt](https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/ArchivePageLoader.kt)
- [ReaderAppBars.kt](https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/reader/appbars/ReaderAppBars.kt)
- [ReaderActivity.kt](https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/tachiyomi/ui/reader/ReaderActivity.kt)

Komikku retains the session-scoped archive reader and adds explicit archive strategies:
- Stream page data from the open archive reader.
- Load page bytes into memory, with archive reads guarded by a mutex.
- Extract pages to a temporary disk cache and use a directory loader.

Its temporary extraction is removed when the loader is recycled. This demonstrates that archive strategy, memory pressure and cleanup should be explicit choices, not accidental behavior hidden inside a page widget.

## Changes in this follow-up branch

- Compact the top bar to back, title, bookmark, bookmarks and one reader-settings overflow menu. Reading mode, direction, spread pairing, rotation, crop, background and fit remain available from the menu.
- Persist settings when the user changes reading mode, rotation, crop and background.
- Reduce continuous-mode preloading from two viewports to one to avoid creating an excessive number of simultaneous page requests on compact devices.
- Add in-flight page request deduplication and a FIFO request limiter.
- Keep a CBZ archive reader alive for the reader session in a dedicated isolate. Parse the ZIP directory once, then serve page requests from that session worker. Close the worker before deleting a temporary archive.
- Use a lower-cost resize interpolation and Flutter image filter quality after downscaling.

## Follow-up work after this slice

1. Add page-request priority so the visible page always outranks speculative preloads; cancel queued requests when the session closes or the user jumps far away.
2. Add timings for archive open/index, page extraction, decode, resize, encode, cache hit and first-page readiness.
3. Profile representative large CBZ files on low/mid-range Android hardware. Record first-page latency, next-page readiness, peak memory and dropped frames.
4. Consider user-selectable stream / memory / disk-cache modes only after measuring real archive sizes and device memory. Do not eagerly extract every archive by default.
5. Add a dedicated reader settings sheet with grouped sections rather than growing the top bar or overflow menu indefinitely.
6. Continue testing landscape, display cutouts, gesture navigation, rotation, process recreation, and long/large-page comics.

## Validation boundary

Automated tests can verify page ordering, archive worker reuse, request deduplication, bounded concurrency and cleanup. They cannot prove smooth page turns on the user's phone. Physical Android profiling remains a release gate; do not report the reader as smooth until that test is performed.


## Progress persistence and document-open lifecycle follow-up

The follow-up implementation on `fix/reader-progress-write-order` addresses two P0 items from the ComicShelf implementation audit:

- A new `ReaderProgressWriteQueue` serializes progress writes. The screen captures the comic ID, page index and page count before enqueueing, so an older asynchronous write cannot observe or overwrite a newer session snapshot.
- `ReaderScreen._openDocument` now treats a newly opened document as provisional until all persisted reader state has loaded and the screen adopts it. Any unsuccessful path closes that document. When replacing an active document, the previous one is closed only after the replacement state is ready.

Regression tests cover FIFO execution and continued queue operation after an individual write fails. These tests do not replace Android verification of backgrounding, route disposal, process recreation or database failure during open.


## Grouped reader settings follow-up

The settings entry point is now a single compact toolbar action that opens a scrollable bottom sheet. Controls are grouped into reading mode, direction, spread layout, page appearance, background and image fit. The sheet returns a typed action to the existing reader state handler; preference persistence remains in the reader's existing action paths. This is a UI organization change, not a claim of measured rendering-performance improvement.

Physical Android verification remains required for compact-height layouts, gesture navigation, landscape, display cutouts and settings selection while reading.

## Current request-pipeline gap and next implementation slice

The current `PageRequestLimiter` bounds active work and releases waiters FIFO. `CbzComicDocument` deduplicates identical in-flight page requests, caches decoded bytes and keeps one decode worker for the open document. `ReaderScreen` uses a one-viewport scroll cache in continuous mode. However, there is no request-priority signal from the active reader page to the document, no priority queue, and no cancellation handle for queued work. A rapid page jump can therefore leave speculative requests ahead of the newly visible page. PR #33 is the active draft implementing explicit request intent (visible/current versus neighbor preload), queued-work promotion, cancellation outside the active window and stale-result rejection before caching. It preserves bounded concurrency and in-flight deduplication and adds deterministic scheduler tests for promotion, cancellation, close behavior and queue recovery. Formatting, analysis and the full Flutter test suite passed on run `49468236973`; the Android debug APK build remains in progress. PR #33 is still unmerged pending that build and review. Active archive decodes are not interrupted mid-operation; stale results are discarded. Add stage timing and device profiling as separate follow-ups.

The grouped settings sheet is merged; it is a layout/organization improvement, not evidence of faster rendering. Device profiling and timings for archive open/index, extraction/decode/resize, cache hit/miss, first-page readiness, memory and dropped frames remain outstanding.
