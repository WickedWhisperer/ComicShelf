# ComicShelf Implementation Roadmap

The master project specification's milestone order is binding. Each PR should deliver a coherent, testable vertical slice and avoid unrelated refactors. The commit lists below are the intended commit sequence for upcoming PRs; keep commits conventional and independently understandable.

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
**Status:** In progress; schema v7, local event/reading-list persistence, custom ordering, missing-issue placeholders, progress and More-screen entry point are implemented. CI validation is pending.

### Implementation record

- Added story-arc/event records and ordered issue references with roles and optional tie-ins.
- Added local reading lists with distinct custom, event, pull and wishlist types.
- Reading-list entries can link catalogue issues or preserve unresolved issue placeholders with series/issue snapshots.
- Added drag-reorder persistence, required-versus-optional progress, missing-issue counts and next-unread selection that skips unresolved placeholders without losing their position.
- Added list/detail screens from More, with issue completion controls and a continue action that opens a linked local file when one exists; otherwise it identifies the next issue without requiring a source download.
- Added database tests for cross-series ordering, gaps, optional tie-ins, completion advancement, custom reorder and pull/wishlist separation.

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

### PR 8 implementation notes

The source engine keeps OPDS/manifest providers portable and separate from local content. SQLite schema v8 stores source definitions and saved searches. Android Keystore-backed AES-GCM storage isolates per-source bearer credentials. The source bridge reports API version 1 and exposes credential operations only; it does not execute extension APKs. Production APK execution remains gated by PR 9.

## PR 9 — Android APK extension inspection and signer trust prototype (gated)

**Branch:** `feat/android-source-runtime`  
**Milestone:** 5  
**Status:** Inspection/trust prototype only. Production APK installation and runtime execution remain disabled.

### Implementation record
- Added a versioned v2 Android source bridge while preserving the v1 credential operations.
- Added bounded user-selected APK inspection (100 MB maximum) using Android package metadata APIs.
- Extracts package identity, version, declared ComicShelf API version, source entry-point metadata, capabilities, language, content warning and SHA-256 signing-certificate fingerprints.
- Added an explicit per-device signer trust/revoke flow. Trust is shown separately from API compatibility and never silently granted.
- Added Browse → Extensions UI with signer review, trust revocation and clear inspection-only status.
- APKs are copied to a temporary cache file for inspection and deleted afterward. They are not installed, loaded, reflected into, or executed.
- Added bridge contract tests and documented the extension metadata contract and security boundary.

### Deliberate safety gate
- This PR does **not** enable production APK execution or claim extensions are sandboxed.
- A signer fingerprint authenticates the package publisher; it does not establish benign behavior.
- No dynamic class loading, PackageInstaller flow, shared-package install, or extension source registration is enabled.
- A future runtime implementation requires a separate threat model, reviewed API compatibility and permissions, lifecycle/cancellation design, signer-rotation and downgrade policy, invalid/tampered APK fixtures, malicious-extension review, and physical-device install/uninstall testing.
- If that gate cannot be satisfied safely, ComicShelf remains on portable OPDS/declarative HTTP sources.

### Acceptance status
- [x] Inspect user-selected APK metadata without executing code.
- [x] Display and persist explicit signer trust/revocation on device.
- [x] Reject unreadable/unsigned APKs and flag missing or incompatible ComicShelf API metadata.
- [x] Keep Android-only extension controls out of portable source adapters.
- [ ] Production extension installation and runtime loading — intentionally deferred.
- [ ] Invalid-signature, signer-rotation, downgrade and malicious-extension integration fixtures.
- [ ] Physical Android verification of document picker and APK inspection on supported API levels.

## PR 10 — External catalogue and remote libraries

**Branch:** feat/metadata-connectors  
**Base:** feat/android-source-runtime (stacked on PR 9)  
**Milestone:** 6  
**Status:** Merged into `feat/android-source-runtime`. Push-triggered CI passed (format, analyze, 87 tests and Android debug APK). Live-provider/device validation remains outstanding.

### Implementation record

- Added a provider-neutral ExternalMetadataProvider contract and registry with independent provider enablement persisted in Drift schema v9.
- Added a bounded HTTPS JSON client with same-origin endpoint enforcement, redirects blocked, connection/response timeouts, 2 MiB response ceiling and explicit 429/Retry-After errors.
- Added optional GCD series search through the existing versioned GcdMetadataAdapter, bounded three-page pagination, ten-minute in-memory cache and one bounded 429 backoff retry. The provider is disabled by default; the mapper version, CC-BY-SA-4.0 identifier, attribution, canonical source URL and retrieval time travel with each candidate.
- Added optional read-only Metron series search using a user-generated Bearer token stored in Android Keystore-backed storage, bounded three-page pagination, up to ten detail hydrations, in-memory search/detail caches, Last-Modified conditional detail requests and X-RateLimit header reporting on 429. No shared token or write operation is included.
- Added Open Library work search followed by actual edition-detail requests for returned OLIDs. The adapter is rate-spaced at one request per second, caps detail resolution at five editions per search, and captures ISBN, publisher, publication date and page count. Edition IDs are linked through external_identifier; Work IDs are never treated as Edition IDs.
- Added explicit Metadata settings/search UI, provider toggles, secure credential configuration, result provenance details and artwork-rights notice.
- Added a user-confirmed local-series picker. GCD/Metron candidates add supported field values to the existing conflict-review queue and link the provider ID separately from the local ID.
- Added Open Library collected-edition creation with ISBN and external identifier. Edition fields receive provenance records.
- Added optional Komga and Kavita server connection UI, HTTPS-only URL validation, Android Keystore-backed API key storage, connection checks and read-only series search. Remote servers remain separate from OPDS source definitions and metadata provider configuration.
- Added schema v9 metadata provider configuration plus schema v10 API/mapping-version and attribution columns on metadata candidates/provenance; v4→v10 migration coverage verifies accepted candidate provenance.
- Added provider registry/security tests and documented API, licensing, attribution and artwork boundaries in docs/research/external-catalogue-and-remote-library-providers.md and ADR-0014.

### Acceptance status

- [x] Each metadata adapter is optional, independently disableable and replaceable.
- [x] Provider failures are isolated so one unavailable API does not hide results from other enabled providers.
- [x] Provider-specific IDs remain external identifiers and never become local primary keys.
- [x] GCD mapping is version-isolated and imported fields carry CC BY-SA 4.0 attribution/provenance.
- [x] Metron is optional, user-token-only, securely stored and read-only.
- [x] Open Library resolves real edition IDs and enriches collected editions/ISBNs.
- [x] Artwork rights are shown separately; no GCD, Metron or Open Library cover images are fetched or cached.
- [x] Initial Komga/Kavita connection and series-search vertical slice is available.
- [x] Schema v4→v10 migration and provider registry/security tests are included.
- [ ] Capture and verify a real GCD API response fixture. No live response is claimed or fabricated.
- [ ] Implement complete Komga/Kavita library → collection → series → book browsing, book streaming/page loading, reader integration and compatible read-progress sync.
- [x] Add bounded Metron pagination, detail hydration, rate-limit backoff/header reporting and conditional detail caching.
- [ ] Add provider HTTP integration tests using recorded GCD/Metron/Open Library fixtures and local mock servers; CI must not depend on live APIs.
- [ ] Test real Komga and Kavita servers and Android Keystore/connection flows on physical devices.

### Scope and safety notes

The current Komga/Kavita code is a browse/search connector foundation, not a complete remote reader. It does not yet stream a remote book or synchronize reading progress. Do not describe those features as implemented. GCD live-response validation remains pending; synthetic fixtures must not be labelled as captured. Open Library edition records do not automatically imply which periodical issues they contain, so no EditionIssue links are guessed. Comic Vine remains excluded by the project's restrictive API terms.

### Reference alignment

The UI keeps Mihon/Komikku's separation between local library, browse/search and source management, while adding a comic-specific Metadata destination. The implementation does not copy manga source assumptions into the comic catalogue: GCD/Metron series candidates, Open Library collected editions and Komga/Kavita remote content remain distinct types. Provider failure does not block local reading.


## PR 11 — Optional accounts, sync and backup

**Branch:** `feat/optional-sync`  
**Base:** `feat/android-source-runtime` (PR 10 merged)  
**Milestone:** 7  
**Status:** Local outbox, conflict foundation, Supabase event-store schema, email-auth UI/client and account-link preview are implemented. Strict version-1 typed payload codecs cover nine personal-data entity types. A first dependency-aware transactional applier now applies eight entity upsert types plus typed deletes, with idempotent receipts, per-entity clocks, manual read-state precedence and bookmark fingerprint resolution. Revisioned complete reading-list snapshots are now applied atomically; legacy item-level upserts remain deferred. Authenticated event transport and backup/restore remain in progress.  
**Implementation record:**
- Added schema v11 local installation identity, immutable sync outbox and per-user/device pull checkpoints, with an additive v10→v11 migration.
- Added versioned JSON sync event contracts and persistent UUIDv4 device identity.
- Added transaction wrapper that commits an eligible local mutation and its outbox event atomically; duplicate event IDs are idempotent.
- Added bounded pending batches, acknowledgement, retry scheduling and allowlisted failure codes so raw server errors/tokens are not persisted.
- Added deterministic per-entity conflict policies: manual read state outranks automatic progress; page position has stable timestamp/device/event ordering; concurrent same-base text edits retain a conflict copy.
- Added a Supabase append-only event-store migration with per-user RLS, device ownership constraints, idempotent event IDs and no client update/delete privilege on accepted events.
- Added a versioned `.comicvault` ZIP codec using the specified `comicvault-backup` manifest fields, database schema version, include/exclude groups, data-file layout and per-file SHA-256 checksums. Strict section/field allowlists, safe source-repository URLs and archive/expanded-size/path validation are enforced. Database snapshot extraction, export UI and transactional merge/replace restore remain outstanding.
- Added optional Supabase email/password authentication using build-time `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` values. Refresh tokens use the existing Android Keystore-backed credential bridge; access tokens remain in memory. The More destination links to the account screen, which clearly distinguishes authentication from active sync.
- Added auth client tests for password grant, confirmation-required signup, refresh-token rotation, revoked refresh tokens, retryable network failures and sanitized errors.
- Added an authenticated first-link preview: local syncable entity counts are read from Drift, and the signed-in user's append-only cloud event count is fetched with PostgREST exact-count semantics. The UI offers upload-and-merge, download-cloud and keep-separate choices; the selected preference is stored per account in local preferences.
- The preview explicitly labels the cloud total as an event count, not a distinct-record count. No transfer begins when the preference is saved; the server currently has no materialized per-entity projection, and typed event application/transport are still pending.
- Added strict version-1 typed payload models/codecs for library categories and membership, series/issue tracking state, read sessions, reading lists/items and comic bookmarks. The registry enforces exact field allowlists, known enum values, numeric bounds, schema-version/entity allowlists and empty delete payloads; bookmark identity is a content SHA-256 fingerprint, not a local path or comic row ID. Codec round-trip, malformed-field, unsupported-version/entity, delete, range and bookmark-safety tests are included.
- Added schema v12 tables for applied-event receipts and per-entity conflict clocks, plus persisted `read_state_is_manual` metadata on issue state.
- Added schema v13 `reading_list.revision` and a bounded `reading_list_revision` snapshot codec. A newer snapshot replaces all ordered items atomically; older revisions are ignored and equal revisions converge by timestamp/device/event ID. Stale receipts never rewind the conflict clock, and missing dependencies roll back without a receipt.
- Added transactional remote application for category, library membership, series/issue state, read sessions, reading-list metadata and bookmarks. Duplicate receipts are idempotent; dependency failures roll back and remain retryable; stale events are receipt-only; remote application does not enqueue local outbox events.
- Bookmark application resolves the SHA-256 fingerprint against a local comic and never transmits or stores local paths/SAF URIs.
- Legacy `reading_list_item` upserts and deletes intentionally remain deferred. Reorder synchronization uses one complete, revisioned snapshot event rather than independent item-level LWW. Snapshot validation enforces a maximum of 500 entries, unique IDs and contiguous sequence positions.
- Added tests for duplicate application, no-echo, missing dependencies, fingerprint-based bookmark deferral, list-item deferral and manual read-state precedence. Full CI is the validation gate for this stacked branch.
- Supabase migration and RLS tests have passed in the local Supabase CI workflow. Flutter CI passed on the initial sync foundation; the latest auth/UI commits are awaiting their CI run.
  
**Remaining implementation sequence:**
- Conflict-copy storage foundation (schema v14) is implemented in PR #13. PR #14 adds schema v15 field clocks, backward-compatible v2 text base-value payloads, transaction-bound local event clock capture and remote applier conflict-copy integration. Series and issue tracking-state database write APIs now emit schema-v2 events with prior text values captured before mutation; issue writes preserve the caller's explicit manual-read marker. The local row, outbox event and field clocks are transactionally committed. Two-device conflict/recovery validation remains outstanding.
1. `feat(sync): add account-link preview and initial merge choice`
2. `feat(sync): complete dependency-aware transactional appliers for typed sync entities, including list-revision conflict handling`
3. `feat(sync): implement authenticated bounded upload/pull and atomic cursors`
4. `feat(backup): add database snapshot extraction, file export and transactional restore`
5. `feat(backup): add optional user-selected cloud destination`
6. `test(sync): verify offline retry and two-device conflict recovery`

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


## PR 16 — Bounded authenticated sync transport primitives

**Branch:** `feat/sync-bounded-server-transport`  
**Base:** `feat/sync-tracking-state-events` (PR #15)  
**Status:** Open — implementation in progress; backend SQL tests and CI validation pending.  
**Milestone:** 7 — Sync, accounts and backup.

**Scope**
- Add authenticated Supabase RPCs for idempotent event upload (maximum 50 per request) and bounded event download (maximum 100 per page).
- Verify the registered device belongs to the authenticated user; keep the event log append-only.
- Return a server-revision cursor without advancing a durable server acknowledgement. The Flutter client must commit remote event application and its local cursor in one SQLite transaction.
- Add pgTAP coverage and document retry/cursor semantics.

**Out of scope**
- No Flutter transport activation, background worker, automatic sync toggle or UI claim that sync is enabled.
- No hosted Supabase migration push. Validate against a disposable local Supabase stack first.
- No comic files, page bytes, source credentials, APKs or SAF paths in event payloads.

**Acceptance**
- [ ] Push accepts at most 50 events and rejects malformed envelopes or unregistered devices.
- [ ] Duplicate event IDs are idempotently ignored.
- [ ] Pull returns an ordered bounded page and a cursor matching the final returned server revision.
- [ ] RLS and function authorization prevent cross-user/device access.
- [ ] `supabase db reset` and `supabase test db` pass on a disposable local stack.
- [ ] Flutter CI remains green; no client sync is enabled until local atomic page/cursor integration is implemented.


## PR 17 — Authenticated Flutter transport and atomic pull pages

**Branch:** `feat/sync-client-transport`  
**Base:** `feat/sync-bounded-server-transport` (PR #16)  
**Status:** Implemented; Flutter CI passed. First-link enforcement and two-device/offline recovery remain follow-up gates.  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Add an authenticated Supabase RPC client that uses the publishable key plus the active user's JWT; no service-role key is accepted.
- Register the installation's persistent UUID device identity through the authenticated user's RLS-scoped `devices` endpoint.
- Enforce the server's 50-event push and 100-event pull limits, validate event/device ownership in outbound batches, and strictly validate revision order and cursor consistency in returned pages.
- Add a bounded foreground coordinator that uploads pending outbox events, acknowledges only the exact submitted event IDs after a successful idempotent RPC response, pulls from the saved cursor and records retry timing/failure codes for failed uploads.
- Apply all events in a remote page and persist the next cursor in the same local SQLite transaction. Deferred events, missing dependencies, malformed pages or cursor races leave the previous cursor intact and roll back earlier page mutations.
- Keep sync optional and avoid adding sync claims or controls to the Mihon/Komikku-inspired five-destination shell in this infrastructure PR.

**Validation gates**
- [ ] Transport tests cover authenticated headers, request envelopes, batch bounds, ordered pull pages and invalid cursors.
- [ ] Database tests prove page/cursor atomicity, rollback on a missing dependency and cursor race rejection.
- [x] Flutter format, analyze and full tests pass.
- [x] Android debug APK build passes.
- [ ] Two-device offline edit/retry/recovery tests remain a separate gate before enabling sync in the UI.
- [ ] Verify first-link choice is enforced before the coordinator is made reachable from the application UI.



## PR 18 — Enforce first-link account choice

**Branch:** `feat/sync-account-link-enforcement`  
**Base:** `feat/sync-client-transport` (PR #17)  
**Status:** Implementation in progress; validation pending.  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Require an explicitly saved first-link choice before the sync coordinator registers a device or sends any request.
- Block transport when no choice exists or when the user selected `keepSeparate`.
- Fail closed for `downloadCloud` until a safe restore/merge preview and transactional import path are implemented; this prevents the current upload-first coordinator from violating the user's download-only choice.
- Permit only the currently supported `uploadLocalAndMerge` mode through the coordinator gate.
- Remove the default first-link radio selection; the user must actively choose an option before saving.
- Add policy regression tests and document the gate.

**Acceptance**
- [ ] No saved choice causes zero transport calls.
- [ ] `keepSeparate` causes zero transport calls.
- [ ] `downloadCloud` causes zero transport calls until safe import exists.
- [ ] `uploadLocalAndMerge` is the only choice allowed to enter the current coordinator.
- [ ] Flutter format, analyze, tests and Android debug build pass.

**Next Milestone 7 work**
- Add database snapshot extraction and user-selected `.comicvault` export.
- Add validated restore preview and explicit merge/replace transaction.
- Complete two-device offline/retry/recovery tests before any sync UI activation.


## PR 19 — Two-device offline sync and retry recovery tests

**Branch:** `test/sync-two-device-recovery`  
**Base:** `feat/sync-account-link-enforcement` (PR #18)  
**Status:** Implementation in progress; validation pending.  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Add a deterministic in-memory Supabase transport fake for auth, device registration, idempotent push and ordered pull.
- Exercise two independent Drift databases sharing one server event log.
- Simulate concurrent offline edits to the same category, synchronize in separate passes and verify deterministic convergence on both devices.
- Verify each device advances only its own durable cursor.
- Simulate an upload outage, assert the event remains unacknowledged with a bounded failure code and retry timestamp, then recover after the retry becomes due.
- Verify successful retry is idempotent and the recovered event is applied/checkpointed.

**Acceptance**
- [ ] Two-device offline edits converge deterministically.
- [ ] Each device checkpoint is independent and reaches the server revision it applied.
- [ ] Failed upload does not acknowledge or lose the event.
- [ ] Retry after the stored retry time uploads once and advances the cursor.
- [ ] Flutter format, analyze, full tests and Android debug build pass.

**Remaining physical-device gate**
- Run the refresh-token, offline/online, account-switch and concurrent-edit flows on two real Android devices or emulators. The in-memory integration tests are not a substitute for physical-device verification.

## PR 20 — Manual metadata-only ComicVault export

**Branch:** `feat/comicvault-backup-export`  
**Base:** `test/sync-two-device-recovery` (PR #19)  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Extract a bounded, deterministic database snapshot from one SQLite read transaction so concurrent mutations cannot create mixed-state backups.
- Write the version-1 `.comicvault` ZIP layout with a manifest and JSON datasets for catalogue, user library, tracking, reading lists, bookmarks, settings and source repositories.
- Preserve local file associations through content SHA-256 fingerprints without exporting SAF URIs, absolute paths, cover cache paths or archive page paths.
- Exclude comic archives/page bytes, sync outbox/checkpoints, credentials, OAuth tokens and account secrets.
- Strip source URL user-info, query and fragment components before exporting repository definitions.
- Cap each dataset at 200,000 rows and the uncompressed/compressed archive at 64 MiB.
- Add per-dataset SHA-256 checksums to the manifest for future restore validation.
- Persist the last successful export timestamp, compressed file size, filename and included scope; show these in Backup status.
- Add Android Storage Access Framework `ACTION_CREATE_DOCUMENT` export through the existing storage method channel.
- Add a Backup & restore entry under More and an explicit metadata-only explanation.

**Validation gates**
- [ ] Flutter format, analyze, full tests and Android debug APK build pass.
- [ ] Verify a generated archive with the test fixture and confirm excluded paths/tokens are absent.
- [ ] Verify the Android document picker writes to a user-selected local/cloud document provider on a physical device.

**Next slice**
- Add strict archive/manifest/schema validation, restore preview and duplicate detection.
- Implement explicit merge/replace through a staged transactional restore with rollback.
- Never silently replace a populated local library.



## PR 21 — ComicVault restore archive validation

**Branch:** `feat/comicvault-restore-validation`  
**Base:** `feat/comicvault-backup-export` (PR #20)  
**Status:** Draft; archive validation and automated validation in progress.  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Add a read-only validator for version-1 `.comicvault` ZIP archives.
- Enforce the 64 MiB compressed and uncompressed limits, entry-count bounds and an exact allowlist of archive paths.
- Require the complete version-1 dataset set and validate the manifest format, app version, creation time and database schema compatibility.
- Verify every dataset's SHA-256 checksum before parsing its JSON.
- Validate the expected flat and grouped dataset shapes and enforce the 200,000-row per-dataset limit.
- Return immutable validated datasets and per-dataset record counts; validation itself never mutates the database.
- Add tests for valid archives, malformed ZIPs, missing manifests/datasets, unsupported format/schema versions, checksum mismatch, path traversal and row-limit violations.

**Remaining acceptance**
- [x] Formatter, analyzer, full tests and Android debug APK build pass on the PR head.
- [ ] Add database-aware duplicate detection and a user-visible restore preview.
- [ ] Add the SAF file-selection/import flow.
- [ ] Implement explicit merge/replace with staged transactional rollback in the follow-up restore-apply slice.
- [ ] Verify a real exported `.comicvault` file can be selected and previewed on Android.

**Safety boundary**
- No database writes or destructive restore actions are included in this validation-only slice.
- Unknown ZIP entries, incomplete datasets, unsupported schema versions and checksum failures are rejected before any preview can be applied.


## PR 22 — Database-aware ComicVault restore preview

**Branch:** `feat/comicvault-restore-preview`  
**Base:** `feat/comicvault-restore-validation` (PR #21)  
**Milestone:** 7 — Sync, accounts and backup.

**Implemented in this slice**
- Add SAF selection of a single `.comicvault` file through the existing Android document picker.
- Copy the selected file to a bounded temporary cache (64 MiB maximum), validate the archive with the PR #21 validator, and clean up the temporary file.
- Compare validated dataset records with the local SQLite database using stable primary/composite identities; local comic records and their reading state are matched by content SHA-256 rather than file URI or path.
- Show backup metadata, per-dataset counts, already-present records and new records in a read-only preview.
- Keep the operation read-only: no database rows are inserted, updated or deleted.

**Validation gates**
- [ ] Dart format, Flutter analyze, full tests and Android debug APK build pass on the final PR head.
- [ ] Verify selection and preview of a real exported `.comicvault` file on Android.

**Next slice**
- Implement explicit merge/replace using staged transactional restore with rollback.
- Require a final user confirmation before any mutation; never silently replace a populated library.

## PR 23 — Transactional ComicVault restore planning and apply

**Branch:** `feat/comicvault-restore-apply`  
**Base:** PR #22 restore-preview branch.  
**Status:** Open draft; staged restore planner and transactional applier are implemented. Physical Android SAF verification remains a release gate.

**Implemented in this slice**
- Add an immutable Merge/Replace restore plan built from the validated archive and read-only database preview.
- Preflight stable identities, secondary unique constraints, foreign-key dependencies, local-file SHA-256 matches, ambiguous matches and unmatched file-specific state before writes.
- Keep Merge additive: existing local records win on stable-identity conflicts and no local records are deleted.
- Define Replace as replacement of backup-managed metadata/tracking state, never comic bytes or local file records.
- Preserve unmatched local comics, their file-specific state and categories; block Replace when retaining a local link would otherwise leave a dangling catalogue reference.
- Apply the selected plan in one SQLite transaction, require an explicit matching confirmation, reject stale database fingerprints, check foreign keys and roll back on any failure.
- Keep sync transport tables and the encrypted credential vault outside restore.
- Harden ZIP preflight before decompression, including central/local header consistency, entry overlap, path allowlists, compression ratios and ZIP64/encryption rejection.
- Add ADR-0016 documenting restore conflict and replacement semantics.
- Add regression coverage for Merge/Replace, stale plans, duplicate and missing file matches, unmatched links, preservation/deletion counts, confirmation and rollback.

**Validation gates**
- [ ] Confirm the final PR head passes locked dependency resolution, Dart format, Flutter analyze, full tests and Android debug APK build.
- [x] Add Merge/Replace planning controls, planned-change summary, conflict gating and explicit mode-specific confirmation before calling the transactional applier.
- [ ] Exercise export and restore through Android SAF on a physical device using a real backup and a non-empty library, covering both Merge and Replace.
- [ ] Verify local comic bytes, page rows, SAF URIs/permissions, unmatched local file state, sync transport tables and credentials remain untouched.
- [ ] Keep the PR in draft until dependent preview/export device checks and restore apply checks are complete.

**Next slice / current validation**
- [x] Add widget coverage for Merge/Replace planning, conflict gating, confirmation cancellation and apply success/stale-plan error states in `test/features/backup/backup_screen_test.dart`.
- [ ] Run the complete automated workflow on the final head, including formatter, analyzer, full tests and Android debug APK build.
- [ ] Perform physical-device backup/export/preview/restore validation before promoting the stacked backup PRs.
- [ ] Verify that local comic bytes, page rows, SAF permissions/URIs, unmatched local state, sync transport tables and credentials remain untouched through both restore modes.

## PR 25 — Persist reader sessions for history and statistics

**Branch:** `feat/reader-session-history`  
**Base:** `feat/comicvault-restore-apply` (PR #23)  
**Milestone:** 8 — Advanced features and polish.

**Implemented in this slice**
- Start a local read-session record when an imported comic has exactly one unambiguous catalogue issue link.
- Record the starting page, ending page, timestamps and active reading duration.
- Close the active session when the app backgrounds or the reader route closes; start a new session when the app resumes.
- Keep session-history failures isolated from page navigation and progress persistence.
- Avoid attributing local files with no issue link or multiple issue links to an arbitrary catalogue issue.

**Acceptance**
- [ ] Unique issue links create and persist a complete session.
- [ ] Missing or ambiguous issue links do not create a misleading session.
- [ ] Background/resume and route disposal close sessions without counting background time.
- [ ] Flutter format, analyze, full tests and Android debug APK build pass.
- [ ] Physical Android testing confirms session lifecycle behavior across app switching and reader exit.

**Next slice**
- Add a History screen backed by persisted sessions, then build reading statistics from verified session data.

