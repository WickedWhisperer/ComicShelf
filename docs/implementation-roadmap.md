# ComicShelf Implementation Roadmap

The master project specification's milestone order is binding. Each PR should deliver a coherent, testable vertical slice and avoid unrelated refactors. The commit lists below are the intended commit sequence for upcoming PRs; keep commits conventional and independently understandable.

## PR 1 — Foundation and app shell

**Branch:** `feat/milestone-0-foundation`  
**Status:** In progress  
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
**Milestone:** 1  
**Commits:**
1. `feat(db): add local library schema and migration v1`
2. `feat(files): add SAF URI selection and persistent grants`
3. `feat(archive): add bounded CBZ/ZIP indexing and safe entry validation`
4. `feat(metadata): parse ComicInfo.xml with provenance`
5. `feat(library): add import review, duplicate detection and cover extraction`
6. `test(import): add archive fixtures, corrupt-file and permission tests`

Acceptance:
- Import CBZ/ZIP and folders selected by the user.
- Persist document URI grants where Android permits.
- Natural page ordering, image validation, path traversal rejection, archive bomb/resource limits.
- ComicInfo values remain raw-preserved; issue number remains text.
- Import never blocks the UI isolate and can recover from revoked/missing URIs.
- Imported files appear in a real local library with restart persistence.

## PR 3 — Library management and comic detail

**Branch:** `feat/library-management`  
**Milestone:** 1  
**Commits:**
1. `feat(library): add grid and list presentation modes`
2. `feat(library): add categories, sort and filter state`
3. `feat(library): add search and continue-reading query`
4. `feat(library): add multi-select and bulk actions`
5. `feat(comic): add local item details and metadata editor`
6. `test(library): cover filters, sorting, categories and bulk operations`

Acceptance:
- Grid/list density, category tabs, sorting, filters, search and bulk operations work on persisted data.
- Hidden categories are respected.
- Empty, loading and error states are real and accessible.
- User overrides are not overwritten by imported metadata.

## PR 4 — Reliable CBZ reader vertical slice

**Branch:** `feat/cbz-reader`  
**Milestone:** 1  
**Commits:**
1. `feat(reader): define ComicDocument and PageProvider contracts`
2. `feat(reader): add isolated CBZ page decoder and bounded cache`
3. `feat(reader): add paged LTR and RTL viewer`
4. `feat(reader): add fit modes, zoom and page navigation`
5. `feat(reader): persist page progress and resume position`
6. `test(reader): add document, page ordering and progress tests`

Acceptance:
- Open an imported CBZ from Library and read it end-to-end.
- Page decode is asynchronous/off-main-isolate; memory/cache limits are enforced.
- Progress survives app restart and is keyed to the original page index.
- Back returns to the previous Library route and tab.
- Corrupt pages show recoverable errors rather than crashing the reader.

## PR 5 — Reader modes and polish

**Branch:** `feat/reader-modes`  
**Milestone:** 2  
**Commits:**
1. `feat(reader): add continuous vertical mode`
2. `feat(reader): add double-page and cover-first spreads`
3. `feat(reader): add crop, rotation and background controls`
4. `feat(reader): add bookmarks and page picker`
5. `feat(reader): add PDF adapter and CBR feasibility spike`
6. `test(reader): add gesture, mode-switch and memory regression tests`

Acceptance:
- Modes can change without losing progress.
- RTL, spread pairing and cover rules are tested.
- PDF is implemented only after package/platform validation.
- CBR/CB7 remains gated on native library license, platform, memory and fixture tests.

## PR 6 — Western comic catalogue and tracker

**Branch:** `feat/comic-catalogue`  
**Milestone:** 3  
**Commits:**
1. `feat(catalogue): add publisher, imprint, creator and series models`
2. `feat(catalogue): add issue, variant, printing and edition identity`
3. `feat(tracker): add library ownership and reading states`
4. `feat(tracker): add ratings, notes, grading and purchase details`
5. `feat(metadata): add manual matching and conflict resolution`
5. `feat(metadata): add GCD adapter proof-of-concept after API/license validation`
6. `test(catalogue): cover reboots, annuals, variants and collected editions`

Acceptance:
- Local file can exist without a catalogue match.
- Reboots and duplicate issue numbers cannot collide.
- Metadata provenance and user overrides survive refresh.
- Tracker remains fully local without an account.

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
7. `test(sources): add fake source and malicious manifest fixtures`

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

## PR 11 — Android APK source bridge (separate gated PR)

**Branch:** `feat/android-source-runtime`  
**Milestone:** 5 follow-up  
**Commits:**
1. `spike(android): prototype extension package metadata and signer inspection`
2. `feat(android): define versioned Kotlin source bridge`
3. `feat(android): add explicit source trust and permission UX`
4. `feat(android): isolate extension lifecycle and diagnostics`
5. `test(android): add invalid signature and incompatible ABI fixtures`

Acceptance:
- Do not merge production APK execution until threat model, signer trust, compatibility, permission UX, install/uninstall and malicious fixture tests pass.
- APK extensions are Android-only and are never described as sandboxed.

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
