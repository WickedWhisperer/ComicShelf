# ComicShelf Implementation Roadmap

The master project specification's milestone order is binding. Each PR should deliver a coherent, testable vertical slice and avoid unrelated refactors. The commit lists below are the intended commit sequence for upcoming PRs; keep commits conventional and independently understandable.

## Current milestone status — 15 December 2026 (updated after PR #33 merge)

This status block supersedes older planning labels below where implementation state has since changed. A feature is not considered device-verified merely because CI is green.

| Milestone | Current status | Remaining gate / next work |
|---|---|---|
| 0 — Repository foundation | **Complete** | Continue routine CI/toolchain maintenance. |
| 1 — Local CBZ library and reader | **Implemented; device verification outstanding** | Test SAF grants/relinking, real archives, process recreation and reading on Android hardware. PR #30 adds ordered progress writes and failed-open cleanup; exercise those paths on-device. |
| 2 — Reader polish and file interoperability | **Active; not complete** | PR #27 compacted reader controls and improved the CBZ worker/request pipeline. PR #30 hardened progress persistence and document cleanup. PR #31 merged the grouped settings sheet into main (merge commit `d9d8e6e26228787832d2ce5a4bff25485fbf918a`). PR #33 is merged into main at `47a867bbb1b4079091a0ffce5f12b6c1f6c7946e`, adding visible-page priority, queued-preload cancellation and stale-result rejection. The merge-triggered Android debug build is still being verified. The next implementation slice adds timeline instrumentation for archive open/index, extraction, decode, resize, encode, cache outcomes and first-page readiness. Physical-device profiling and PDF/CBR adapter/device validation remain separate gates. Do not claim smoothness without measured Android results. |
| 3 — Comic catalogue and issue tracking | **Local-first implementation present** | Physical Android verification remains; live GCD transport is deferred to Milestone 6 and must retain provenance/licensing safeguards. |
| 4 — Reading orders, events and personal lists | **Not started** | Begin only after the local reader/catalogue foundations are stable. |
| 5 — Browse and source engine | **Research completed; implementation not started** | Build the comic-native source contract, OPDS and constrained declarative providers. Keiyoushi source findings prioritize XOXO, BatCave and Read Comics Online for adapter investigation; ReadAllComics is held as retired/unverified. Do not treat source-tree presence as live uptime. |
| 6 — External catalogue and remote libraries | **Deferred** | Harden GCD only after API/licensing validation; optional Metron/Open Library/Komga/Kavita integrations remain independent. |
| 7 — Sync, accounts and backup | **Implemented only on a stacked feature branch; absent from main** | PRs #20–#23 and #25 were merged into their parent feature branches, not into main. PR #24 was closed unmerged. The current main tree contains no ComicVault/sync implementation. Promote the complete dependency stack only after reviewing its final combined diff and completing physical SAF/restore validation. |
| 8 — Advanced features and polish | **Deferred** | No social/statistics expansion ahead of reader, source and core reliability. |

### Recent PR status and branch promotion

- **PR #26 — Library loading/dialog lifecycle:** merged into main (merge commit 482aa5c1a99d7b94abb1c6abb14db64c25563478).
- **PR #27 — Reader performance/UI:** merged into main (merge commit 1c1d2bd10ff4f7ea357c0a9cbb350fc44afa3982).
- **PR #30 — Reader progress ordering, failed-open cleanup and detailed roadmap:** merged into main (merge commit 859ae1851244fd9ebba6dcfd92188c85c57cb321).
- **PR #31 — Grouped reader settings:** merged into main (merge commit `d9d8e6e26228787832d2ce5a4bff25485fbf918a`).
- **PR #33 — Visible-page priority and queued-preload cancellation:** merged into main (merge commit `47a867bbb1b4079091a0ffce5f12b6c1f6c7946e`). The merge-triggered Flutter CI run `49471538876` passed format, analyze and tests; the Android debug APK build was still running at the time of this update.
- **PRs #20–#23 and #25:** closed as merged into successive parent feature branches, but that stack has not been promoted to main; do not describe its features as shipped.
- **PR #24:** closed without merge. Its diagnostic changes must not be assumed to exist on main.
- **PR #28:** merged into main; it added contribution/PR workflow conventions. **PR #29** was superseded and closed unmerged.
- PR #31 is merged into main. Re-query open PRs before acting; this is not a permanent status.

The PR merge state and the target branch both matter: merged into a feature parent is not the same as present on main. Verify the current main tree before promoting any stacked work.

### PR #31 — Grouped reader settings (merged 15 December 2026)

- The grouped, scrollable reader settings bottom sheet is present on `main`; its controls return typed actions to the existing reader state handler and preserve existing preference persistence.
- PR #31 CI format, analyze and full Flutter tests passed (67 tests). Its merge-triggered Android debug APK build passed on GitHub Actions run `49466380330`.
- Physical-device checks remain outstanding: compact-height layouts, landscape, gesture navigation, display cutouts, opening/closing the sheet while reading, and settings persistence after restart.
- PR #33 delivered visible-page request priority and cancellation of obsolete queued preloads. The next Milestone 2 engineering slice is stage-timing instrumentation, followed by measured physical-device profiling. Do not claim smoothness without measured Android results.


## PR 1 — Foundation and app shell

**Branch:** `feat/milestone-0-foundation`  
**Status:** Merged into `main` (PR #1).  
**Scope:** repository agent contract, architecture decisions, Riverpod/go_router/Drift selection, adaptive five-tab shell, light/dark theme, Android min SDK 26 and Flutter CI.

Intended commit grouping:
1. `docs: add repository agent instructions and baseline ADRs`
2. `build: add core app architecture dependencies`
3. `feat: add adaptive five-destination navigation shell`
4. `ci: add Flutter analyze, test and Android debug build`

Acceptance:
- App starts in Library.
- Five destinations preserve their branch navigation state.
- Bottom navigation on compact screens and navigation rail on wider screens.
- Light/dark themes follow system.
- `flutter pub get`, format, analyze, tests and Android debug build pass.
- Commit the regenerated `pubspec.lock` after dependency resolution.
- The complete 185 KB master product specification is committed at the repository root as `AGENTS.md`; all coding agents must read it before implementation.

## PR 2 — Local import and archive indexing

**Branch:** `feat/local-comic-import`  
**Status:** Open PR #2 — https://github.com/WickedWhisperer/ComicShelf/pull/2 (based on `main`); Android Kotlin scanner compile error fixed and latest CI run green. Lockfile enforcement remains a pre-merge follow-up.  
**Milestone:** 1 — local import/indexing foundation (the reader remains PR 4).  
**Scope boundary:** CBZ/ZIP files selected individually or discovered under a selected folder. Raw image-folder reading, PDF, CBR/RAR and page rendering are not claimed here.

### Commit plan and implementation record

The current branch keeps implementation changes separated by concern. The logical commit groups are:

1. **Dependency and CI bootstrap**
   - Add `archive`, `crypto`, `image`, `path_provider` and `xml`.
   - Resolve and commit the exact lockfile, then restore strict lockfile enforcement before PR completion.
2. **Domain and metadata contracts**
   - Add local comic, import candidate, page-index and ComicInfo metadata models.
   - Add a defensive ComicInfo parser that preserves unknown tags and raw XML.
3. **Android SAF storage**
   - Add a Kotlin bridge for `ACTION_OPEN_DOCUMENT` and `ACTION_OPEN_DOCUMENT_TREE`.
   - Persist read grants when offered; enumerate selected folders with depth/count limits.
   - Copy selected URIs to app-private cache with a streaming 512 MiB ceiling; never relocate the source file.
4. **CBZ/ZIP indexing and safety**
   - Use file-backed `InputFileStream` and `ZipDecoder.decodeStream`.
   - Validate ZIP signatures, entry names, symlinks, declared sizes, compression ratios and raster signatures.
   - Use ComicInfo image indexes against archive order; fall back to natural numeric sorting.
   - Generate bounded cover thumbnails without extracting every page.
5. **Drift persistence and import workflow**
   - Add version-1 local comics/page-index tables and transactional writes.
   - Detect duplicates by URI and streaming SHA-256.
   - Add scan progress, cancel-between-files behavior, import review and a persisted Library list.
6. **Tests and documentation**
   - Add parser, archive-indexer, database and widget tests.
   - Add ADR-0007 and update reference research and architecture.

### Acceptance

- [x] Select multiple CBZ/ZIP files using Android SAF.
- [x] Select a folder and recursively discover CBZ/ZIP files within explicit bounds.
- [x] Persist read URI grants when Android/provider allows them; surface a warning otherwise.
- [x] Copy selected content to a temporary private cache with a strict input-size cap; delete the cache after scan.
- [x] Reject unsafe archive paths, symbolic links, unsupported signatures and unreasonable declared expansion.
- [x] Identify JPEG, PNG, GIF, WebP and BMP pages by bytes, not suffix alone.
- [x] Preserve ComicInfo fields/raw XML; keep issue numbers as text.
- [x] Use archive-order ComicInfo indexes when valid and natural numeric ordering as fallback.
- [x] Generate a local cover thumbnail and persist local comic/page records.
- [x] Detect duplicate source URIs and identical file hashes.
- [x] Keep batch processing sequential, move archive/XML/cover work to a worker on native platforms, and allow cancellation between files.
- [x] Commit the lockfile resolved by CI and restore `flutter pub get --enforce-lockfile`.
- [x] Pass formatter, analyzer, parser/archive/database/widget tests and Android debug APK CI (PR 4 run 48955133513).
- [ ] Complete Android device verification for local file providers, cloud providers, folder grants and revoked permissions.

### Known limitations carried into later PRs

- The first local CBZ reader and page-provider implementation is delivered in PR 4; continuous mode, spreads, crop/rotation and bookmarks remain PR 5.
- The import UI currently lists imported files; grid/list modes, categories, filters and metadata editing are PR 3.
- The selected folder is a container for CBZ/ZIP discovery, not yet a raw image-folder comic document.
- Page bytes remain lazy-loaded by the reader; a damaged page displays a recoverable page-level error.
- The reader can relink a revoked source grant after SHA-256 verification; physical Android provider verification remains outstanding.

## PR 3 — Library management and comic detail
 
**Implementation record**
- Added schema v2 migration for manual categories, category membership, display preferences and user metadata override columns.
- Added SQL-backed search, publisher/year filters and sort modes for the imported local records.
- Added category create/rename/hide/delete data operations and bulk category assignment/removal.
- Added compact/comfortable/cover-only grid and list display modes with adaptive columns, category tabs, selection overlays and contextual actions.
- Added local comic detail and metadata editing. User edits are stored separately from ComicInfo metadata.
- Added tests for category membership/counts, hidden state, search, filtering, sorting and metadata override precedence.
- Added ADR-0008 explaining why tracker-derived system categories remain deferred until PR 6.

**Current acceptance**
- [x] Grid/list modes and cover-first library presentation.
- [x] User-created categories, category counts, hidden-category data state and category assignment.
- [x] SQL-backed title/file/issue/publisher search and publisher/year filters.
- [x] Sort by title, date added, publisher, series, issue number, year and file size.
- [x] Multi-select, category assignment/removal and safe remove-from-library behavior.
- [x] Local comic detail and user metadata overrides separate from imported metadata.
- [x] UI controls for hide/show/rename/delete categories; persist display mode, sort and selected category.
- [x] CI: formatting, analysis, tests and Android debug APK build passed (run 48951265955).
- [ ] Verify schema v1-to-v2 migration with an on-disk fixture.
- [ ] Verify SAF, responsive layouts and category/detail interactions on physical Android devices.

## PR 4 — Reliable CBZ reader vertical slice

**Branch:** `feat/cbz-reader`  
**Milestone:** 1  
**Status:** This review is based on the merged PR 3 feature branch; PR 3 had been merged into feat/local-comic-import rather than main, so its library changes are included in this promotion to main.  
**Commits:**
1. `feat(reader): define ComicDocument and PageProvider contracts`
2. `feat(reader): add isolated CBZ page decoder and bounded cache`
3. `feat(reader): add paged LTR and RTL viewer`
4. `feat(reader): add fit modes, zoom and page navigation`
5. `feat(reader): persist page progress and resume position`
6. `test(reader): add document, page ordering and progress tests`

**Implementation record**
- Added the format-independent ComicDocument contract and local CBZ document adapter.
- Added isolate-based ZIP entry decoding, image pixel/page-size limits, viewport downscaling and a document-scoped LRU cache.
- Added immersive single-page navigation with LTR/RTL, fit-screen/width/height/original-size modes, pinch zoom, tap zones, previous/next controls and page seeking.
- Added schema v3 comic_reader_progress persistence and resume from the original page index.
- Added source archive size/SHA-256 verification and checksum-gated SAF relinking for revoked grants.
- Added reader-session, bounded-cache, generated-CBZ decoding and database progress tests.
- Restored strict lockfile enforcement and a non-mutating formatter CI check.

**Acceptance**
- [x] Open an imported CBZ from Library and read it end-to-end.
- [x] Decode pages off the UI isolate with page-size, decoded-pixel and cache bounds.
- [x] Persist and restore progress by original page index.
- [x] Return through the previous comic detail/library route without losing the library branch.
- [x] Show recoverable page errors for corrupt/unsupported page content.
- [x] Support LTR default, optional RTL, fit modes, pinch zoom, tap zones and page seeking.
- [x] Verify the original archive checksum and provide checksum-gated source relinking.
- [ ] Add an on-disk schema v2-to-v3 migration fixture test.
- [ ] Verify SAF relinking, real CBZ files and reader gestures on physical Android devices.

## PR 5 — Reader modes and polish

**Branch:** `feat/reader-modes`  
**Milestone:** 2  
**Status:** Implementation complete; final CI validation is running.  
**Commits:** the reader-mode, spreads, controls, bookmarks, feasibility and regression-test groups described above.

Acceptance:
- [x] Modes can change without losing original-page progress.
- [x] RTL, spread pairing and cover rules have deterministic tests.
- [x] Continuous mode uses lazy, viewport-bounded page construction.
- [x] Bookmarks persist against original logical page indexes.
- [x] Schema v2→v3→v4 and v3→v4 upgrades have on-disk migration fixture coverage.
- [x] Reader tap-zone policy covers LTR/RTL, center toggles and zero-width safety.
- [x] Dart format, analyze, tests and Android debug APK build passed on the pre-restoration validation run; final restored-workflow run is the merge gate.
- [ ] Physical Android verification with real CBZ files, SAF permissions/relinking, RTL, continuous scrolling, spreads, bookmarks and lifecycle resume.

### Implementation record (complete; device verification outstanding)

- Added a presentation grouping model that preserves original page indexes and covers single-page, continuous-vertical and double-page presentation, including cover-first and ComicInfo-declared double pages.
- Integrated lazy continuous scrolling and grouped spread rendering into the existing reader. Mode changes map the active original page into the new presentation instead of rewriting progress.
- Added reader controls for page fit, crop-to-fill, quarter-turn rotation, background, reading direction and cover-first behavior.
- Added schema v4 bookmarks keyed to comic and original page index, with add/list/remove operations and reader UI. The existing page slider remains the page picker.
- Added layout tests for page-group identity across mode changes, missing-page handling, and LTR/RTL tap zones. Added on-disk SQLite migration fixtures for v2→v3→v4 and v3→v4, including preservation of existing reading progress.
- Evaluated `pdfx 2.11.1` (MIT, Android PdfRenderer) and the `rar` package (native libarchive/FFI). The package/adapter gate and required fixture checks are recorded in [ADR-0010](decisions/ADR-0010-pdf-and-rar-feasibility.md). No PDF or CBR dependency is added until the full import-to-reader path and platform validation can be completed.
- The physical Android checks remain explicitly outstanding; automated CI does not substitute for SAF/provider and real-device gesture/lifecycle testing.

## PR 6 — Western comic catalogue and tracker

**Branch:** `feat/comic-catalogue`  
**Milestone:** 3  
**Status:** Local-first catalogue/tracker implementation complete; automated validation is running. Physical Android verification remains a manual device gate. Live GCD transport is explicitly deferred to the external-catalogue milestone because this PR only ships a deterministic mapper, not a network client.

### Implementation record

- Added schema v5 catalogue/tracker tables and schema v6 provider-candidate review storage. The normalized model covers publisher, imprint, creator, series/run, issue, issue variant, edition, edition-to-issue, issue credit, external identifier, metadata field provenance, local-file link, library membership, series/issue tracking, read sessions and competing provider candidate values.
- Preserved issue display numbers as text and intentionally avoided uniqueness by issue number/title so annuals, suffixes, fractional numbering and reboots remain distinct.
- Kept local imports independent of catalogue links; matching is an optional relationship, not a requirement for library membership.
- Added domain models for catalogue entities, variant/edition records and separate series/issue reading and ownership state.
- Added local catalogue persistence and Browse UI for manual series/issue creation, series library membership, series status, issue read status and ownership status. Issue detail editing also covers rating, personal notes, condition, grade and purchase amount/currency/store.
- Added a scored manual local-file-to-issue matching sheet from comic detail. Candidates expose score, run identity, publisher, matched fields and mismatches; a high-confidence unique candidate is highlighted but the user confirms the link.
- Added explainable match scoring with matched fields/mismatches and a conservative auto-match threshold/lead rule.
- Added field-level metadata merge precedence: user override > ComicInfo > primary provider > secondary provider.
- Added a versioned GCD v1 payload mapper. It does not make live requests or import cover artwork; GCD's API schema is unstable and cover-art rights are separate from metadata licensing.
- Added creator directory search, creator detail with issue-credit history, manual issue-credit entry, and a metadata provenance browser showing provider, field, retrieval time, license, confidence and source URL. Added a real field-conflict review workflow: persist provider candidate values, compare each against the current catalogue value, accept a provider value or retain the current value, and mark competing candidates selected/dismissed/superseded.
- Added schema v1→v6, v2→v6 and v4→v6 migration coverage, including preservation of historical local comic metadata and page-index records; catalogue/tracker persistence, issue-matching, metadata precedence, provider-candidate resolution, GCD mapping, creator-credit and provenance-query tests.

### Remaining acceptance

- [x] Verify schema v1→v6 upgrade on a full historical local-comic/page fixture, preserving existing metadata and page records.
- [x] Persist competing provider candidate values and provide an explicit field-conflict review/selection workflow.
- **Deferred to PR 10:** live GCD API transport and a captured live-response fixture. PR 6 intentionally ships only the versioned mapper. The production API is experimental and its response schema is explicitly unstable; no synthetic payload is labelled as a captured response.
- [x] Add issue-level ratings, notes, grade/condition and purchase-detail editing UI.
- [x] Add catalogue creator detail/navigation and issue credits UI.
- [ ] Run formatter, analyzer, all tests and Android debug build on the final PR head after the conflict-review changes.
- [ ] Verify Browse, matching, creator credits and tracker interactions on physical Android.

### Provider constraints

- GCD API v1 is isolated behind a versioned mapper; its API field schema and response format are explicitly unstable, and anonymous access is documented as limited/testing-only. Live transport and captured-response validation are deferred to PR 10. CC BY-SA 4.0 attribution/provenance must accompany imported data. Cover scans are not assumed licensed for app display or caching.
- Metron remains optional and requires user-supplied authentication; its adapter is deferred to PR 7/10 and read-only first.
- Comic Vine is not integrated because its published terms are restrictive for replacement/redistribution use.
- No provider account is required for local catalogue/tracker functionality.

## PR 7 — Events and reading orders

**Branch:** `feat/reading-orders`  
**Milestone:** 4  
**Commits:**
1. `feat(events): add story arcs and cross-series event models`
2. `feat(reading-orders): add ordered lists and custom sequences`
3. `feat(reading-orders): add progress and next-issue navigation`
4. `feat(tracker): add pull and wishlist collections`
5. `spike(metadata): validate Metron auth, permissions and read-only adapter contract`
6. `test(reading-orders): cover order, gaps and cross-series progress`

Acceptance:
- Reading order can span series/runs and preserve user-defined order.
- Missing issues are visible and do not break progress.
- Issue completion can advance a reading list without forcing source/content availability.

## PR 8 — Source engine and OPDS

**Branch:** `feat/source-engine`  
**Milestone:** 5  
**Commits:**
1. `feat(sources): define capability-based ComicSource contracts`
2. `feat(opds): parse OPDS navigation and acquisition feeds`
3. `feat(sources): add versioned declarative HTTP manifest schema`
4. `feat(browse): add source catalogue and per-source search`
5. `feat(feed): add latest feed and saved searches`
6. `security(sources): add host allowlists, redirect and payload limits`
7. `feat(android): add Kotlin source API and versioned Flutter bridge contract`
8. `test(sources): add fake source and malicious manifest fixtures`

Acceptance:
- Local sources continue working when remote sources fail.
- OPDS navigation/acquisition links, media types and pagination are retained.
- Manifest validation is strict; no arbitrary downloaded code.
- Per-source credentials are isolated and user-controlled.

## PR 9 — Android APK source runtime (gated)

**Branch:** `feat/android-source-runtime`  
**Milestone:** 5  
**Commits:**
1. `spike(android): prototype extension package metadata and signer inspection`
2. `feat(android): implement versioned Kotlin source bridge`
3. `feat(android): add explicit source trust and permission UX`
4. `feat(android): isolate extension lifecycle and diagnostics`
5. `test(android): add invalid signature and incompatible ABI fixtures`

Acceptance:
- Do not merge production APK execution until threat model, signer trust, compatibility, permission UX, install/uninstall and malicious fixture tests pass.
- APK extensions are Android-only and are never described as sandboxed.
- This milestone may ship with portable OPDS/manifest sources only if the APK proof-of-concept is not safe or reliable.

## PR 10 — External catalogue and remote libraries

**Branch:** `feat/metadata-connectors`  
**Milestone:** 6  
**Commits:**
1. `feat(metadata): add provider interface and provenance records`
2. `feat(metadata): harden GCD adapter and attribution handling`
3. `feat(metadata): harden optional user-token Metron adapter`
4. `feat(metadata): add optional Open Library collected-edition lookup`
5. `feat(server): add Komga and Kavita connectors`
6. `test(metadata): add fixtures, attribution and rate-limit tests`

Acceptance:
- Each adapter is optional, independently disableable and replaceable.
- Provider-specific IDs never become internal primary keys.
- GCD's evolving API is version-isolated; Metron tokens are user-supplied and securely stored.
- Comic Vine is not integrated by default because its published API terms are non-commercial and restrict redistribution.

## PR 11 — Optional accounts, sync and backup

**Branch:** `feat/optional-sync`  
**Milestone:** 7  
**Commits:**
1. `feat(sync): define outbox events and per-entity sync cursors`
2. `feat(auth): add optional Supabase account flow`
3. `feat(sync): add conflict policy and offline retry`
4. `feat(backup): add versioned local export and restore`
5. `feat(backup): add optional user-selected cloud destination`
6. `test(sync): cover offline queue, conflict and migration recovery`

Acceptance:
- App remains fully usable logged out.
- Sync excludes comic page bytes by default.
- Conflicts are deterministic and recoverable.
- Backup restore is versioned, validated and never silently overwrites the only copy.

## PR 12 — Release readiness

**Branch:** `release/beta`  
**Milestone:** 8  
**Commits:**
1. `ci: pin Flutter/Java toolchain and enforce lockfile`
2. `ci: add Android release build and artifact checks`
3. `docs: add privacy, source governance and license notices`
4. `feat(settings): add diagnostics and exportable support bundle`
5. `release: prepare beta changelog and checksums`

Acceptance:
- Debug and release application IDs are separated.
- Release APK is signed with protected secrets; keystore is never committed.
- SHA-256, changelog, version and commit SHA accompany release assets.
- No mock sources, test data or debug menus ship enabled.


## PR #34 — Reader stage-timing instrumentation

**Branch:** `perf/reader-stage-timing`  
**Milestone:** 2  
**Status:** Implementation in progress; CI and physical-device profiling are pending.

### Scope

- Add Dart VM timeline events around archive open/index in the session worker.
- Measure archive-entry extraction, image decode, resize and encode independently.
- Record page-cache hits/misses and in-flight request deduplication.
- Trace total page-request latency, including scheduler wait, and first-page readiness.
- Keep instrumentation observational: no scheduling, cache, persistence or UI behavior changes.

### Validation and limitations

- Run format, analyze, focused reader tests, the full Flutter suite and Android debug APK build on the exact PR head.
- Inspect the named events in Flutter DevTools on an Android device.
- Profile representative small, large and image-heavy CBZ fixtures; record device/OS, archive characteristics, cold/warm timings, memory and dropped frames.
- Timeline instrumentation is not a substitute for device measurements. No performance improvement is claimed by adding events.
