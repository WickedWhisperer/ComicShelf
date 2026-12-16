# ComicShelf — Detailed Product and Engineering Roadmap

> Status: planning baseline, 14 December 2026. This document expands the milestone outline in AGENTS.md into implementation work packages and testable exit criteria. It describes planned work, not features already shipped. Re-audit the active branch before starting each phase.

## Roadmap principles

1. Build complete vertical slices, not disconnected screens. Each feature includes domain rules, persistence/migrations, repository/use case, UI states, tests, documentation and platform verification.
2. Keep ComicShelf useful offline. Local import, library, reading and progress must not depend on an account, remote metadata or source availability.
3. Keep provider facts, imported file facts, user overrides and reading state separate. Provider refreshes must never silently overwrite user-authored values.
4. Model Western comic concepts explicitly: publisher, imprint, creator/role, series, volume, issue, edition, printing, variant, arc, event, reading order and local file.
5. Use stable internal IDs and database-enforced uniqueness. Provider IDs/URLs are external identifiers, not domain identity.
6. Keep widgets presentation-focused. Orchestration belongs in application/use-case/controller layers; persistence and network access belong behind repositories/adapters.
7. Treat archives, provider manifests, URLs and remote metadata as untrusted input. Never execute arbitrary downloaded Dart code.
8. Background downloads, metadata refresh, backup and sync must not block interactive reading.
9. A milestone is complete only when its exit criteria pass; a visible route or placeholder is not evidence of a finished feature.

## Cross-cutting definition of done

Every feature must satisfy the applicable gates:
- Domain ownership, identity, ordering, nullability, provenance and deletion semantics are documented.
- Database migrations preserve existing user data; migration, foreign-key and rollback behavior are tested.
- Loading, empty, partial, error, retry, cancellation and permission-revoked states are explicit.
- Unit tests cover domain rules; repository tests cover persistence/network boundaries; widget/integration tests cover user journeys.
- Large archives/libraries, slow storage, low-memory devices and process interruption are considered.
- Android platform behavior is verified on a physical device when SAF, lifecycle, permissions, file access or background work is involved.
- Documentation and known limitations are updated. No performance claim is made without measurements.

---

## Milestone 0 — Repository and engineering foundation

### Work packages
- Confirm and pin Flutter/Dart, Android Gradle Plugin, Kotlin, JDK and Android SDK compatibility. Document local setup and CI versions.
- Establish feature-first structure and dependency direction: presentation → application/use cases → domain; data adapters implement domain contracts.
- Confirm state management, routing, dependency injection, database, serialization and logging choices. Avoid duplicate frameworks for one responsibility.
- Establish Material 3 theme tokens, typography, spacing, shapes, icon and motion conventions; implement light/dark themes and system insets.
- Establish adaptive five-destination navigation, route/deep-link policy and honest not-yet-implemented states.
- Configure format, analyze, unit/widget tests and Android debug build in CI. Add deterministic fixtures and architecture decision record conventions.
- Establish privacy/security baseline: no secrets in source, least-privilege permissions, HTTPS, safe logging and no arbitrary provider code.
- Document unofficial GitHub distribution, artifact naming, versioning and debug/release signing without committing signing keys.

### Exit criteria
- A clean clone can resolve dependencies, format, analyze, test and build a debug APK using documented tooling.
- The app launches on a supported Android device and navigation works.
- CI validates the exact PR head. Placeholders are not presented as completed features.

## Milestone 1 — Local comic files, library and dependable reader

### Local access and import
- Implement Android Storage Access Framework document/folder selection and persisted URI grants where supported.
- Provide explicit import and link modes. Explain that copied files are app-managed while linked files remain in the selected location.
- Validate archive contents rather than trusting extensions. Enforce path traversal, absolute-path, duplicate-entry, encrypted archive, entry-size, total-size and decompression-ratio limits.
- Implement batch import with per-file results, cancellation, retry and cleanup of partial copies and temporary files.
- Parse ComicInfo.xml defensively; malformed/missing metadata must not make an otherwise valid comic unreadable.
- Generate cover thumbnails and metadata previews without decoding every page into memory.
- Support relinking after file moves or revoked permissions; missing files must not erase catalogue/user metadata.

### Domain and persistence
- Define local document, archive page/entry, series grouping, issue/file record, cover, import job and reading progress models.
- Enforce stable identity/uniqueness in the database. File URI/path is mutable so relinking does not create duplicate identity.
- Add migrations, foreign-key checks, transaction boundaries and rollback tests.
- Keep imported metadata separate from user overrides; preserve unknown ComicInfo fields where practical.

### Library and detail screens
- Deliver compact grid, comfortable grid, cover-only grid and list modes with stable sort/filter state.
- Add series grouping, issue/file status, search, read/unread filters, selection, bulk mark-read and category/collection organization.
- Add series and issue/file detail with file availability and metadata provenance.
- Handle empty library, no search matches, unavailable covers, import progress and partial import.

### Reader
- Establish one explicit reader-session owner with deterministic open/close/dispose semantics.
- Separate archive/document loader, page model, cache, renderer/viewer, navigation/input, progress writer and preloader.
- Deliver paged single-page LTR reading, fit modes, page slider and visible page indicator.
- Persist progress and explicit read/unread state. Capture immutable snapshots and serialize writes.
- Close provisional documents on every failed-open path; close the old session only after a replacement is ready.
- Add bookmarks/resume without allowing stale async work to update a newer session.

### Exit criteria
- An offline user can import or link a CBZ, restart the app, reopen it and resume from the saved page.
- Corrupt archives, duplicates, cancellation, revoked permission, relink and partial batch failure have recoverable outcomes.
- Progress ordering is deterministic across debounce/lifecycle/route exit; a failed write does not poison later writes.
- Archive workers, streams, temporary files and image resources are released on success, failure and cancellation.
- Physical Android walkthrough: import → restart → reopen → progress/bookmark resume.

## Milestone 2 — Reader completeness, interoperability and performance

### Work packages
- Add continuous vertical mode with bounded viewport preloading and stable scroll restoration.
- Add landscape/double-page presentation, cover-first pairing, split-wide-page option and configurable reading direction where meaningful.
- Add rotation, crop/margins, background, fit modes, page picker, bookmark list and grouped reader settings.
- Add page-request deduplication, bounded decode workers, visible-page priority, neighbor prefetch, cancellation and stale-session rejection.
- Measure archive open/index, first-page readiness, extraction/decode/resize, cache hit/miss, memory and dropped frames.
- Define cache budgets/eviction; do not eagerly extract every page or retain unbounded decoded images.
- Add PDF through a validated adapter with document lifecycle and rendering tests.
- Investigate CBR/RAR separately. Validate RAR4/RAR5 support, dependency provenance, licensing and archive security before shipping.
- Add Android open-with/share behavior only with correct URI grants and privacy handling.

### Exit criteria
- Reader modes/settings survive restart without corrupting progress.
- Duplicate page requests are deduplicated; worker concurrency and memory are bounded.
- Page jumps/session close cancel obsolete work and stale results never render.
- Representative small, large and image-heavy archives are profiled on low/mid-range Android devices. Record device, archive characteristics, first-page latency, memory and dropped frames.
- Unsupported/corrupt documents fail clearly and release resources.

## Milestone 3 — Western-comic catalogue and issue tracking

### Work packages
- Finalize normalized entities/relationships for publisher, imprint, creator, creator role, series, volume, issue, edition, printing, variant, arc, event, collection and local file.
- Define identity/matching for renumbering, legacy numbering, annuals, specials, one-shots, reprints, collected editions and variant covers.
- Keep catalogue entities independent from local files; users can track owned/read issues they have not downloaded.
- Add manual creation/editing, merge candidates, duplicate review and provenance display.
- Match ComicInfo and external catalogue candidates with confidence and field-level source attribution.
- Add issue states (wanted, owned, reading, read, loaned or documented alternatives), series status, rating, notes, dates and reading sessions.
- Add creator credits/role ordering, series/issue navigation, next-unread logic and collection/ownership summaries.
- Integrate external metadata only after API terms, rate limits, attribution, licensing and share-alike obligations are reviewed.

### Exit criteria
- Users can track issues without files and attach multiple local files to the correct issue/edition.
- Variants, editions and reprints are not silently conflated.
- Manual metadata survives provider refresh; conflicting candidates are reviewable and never silently overwrite user data.
- Matching, merge, duplicate and deletion semantics are tested and reversible where possible.

## Milestone 4 — Reading orders, events and personal lists

### Work packages
- Model reading orders independently from release chronology; store source, version, attribution and update date.
- Support required, optional, tie-in, recap, prologue, epilogue and alternate-path entry roles.
- Track event progress separately from issue read state; completing an event must not falsely mark optional issues as read.
- Add user-created lists with manual ordering, grouping, notes, visibility and completion tracking.
- Add event/order screens with missing-issue indicators, ownership/download status and issue navigation.
- Research optional connectors (including Metron) only after access/API/data-use terms are verified.
- Provide validated, versioned import/export for user lists.

### Exit criteria
- A crossover can be followed across series with required and optional tie-ins.
- Reordering a list does not mutate issue identity or global read state.
- Missing issues remain visible without blocking the rest of an order.
- Imported lists report skipped/ambiguous entries before applying.

## Milestone 5 — Browse, provider contracts and source engine

### Work packages
- Define a versioned capability-based ComicSource contract with stable source IDs, typed DTOs, pagination, search, details, metadata, acquisition and optional update capabilities.
- Separate provider DTOs from ComicShelf domain/UI models; validate all boundaries.
- Build source registry/lifecycle with enable/disable, health, per-source settings and typed error isolation.
- Implement fake providers and contract tests before live providers.
- Add OPDS 1.2 browsing/acquisition and declarative HTTP source manifests with schema validation and explicit capabilities.
- Add repository management: add, validate, refresh, disable, remove, trust state and troubleshooting.
- Build Discover, Sources, Feed and Repositories UI only as underlying operations become functional.
- Add global search with pagination, cancellation, rate limits, retry/backoff and per-source result/error state.
- Keep credentials in secure storage and redact secrets from logs/backups.
- Validate URLs, redirects, MIME types, manifests, archive payloads and resource limits.
- Keep any native Android bridge narrow and versioned. APK extension installation/signature trust is a separate security gate; never execute downloaded Dart code.

### Exit criteria
- Fake and real providers pass the same contract tests.
- A slow, broken or rate-limited source cannot block local library/reader.
- Users can add a test repository, browse catalogues and acquire a legal test publication.
- OPDS pagination/acquisition supports cancellation, retries and clear unsupported-feature messaging.
- Provider IDs never leak into domain identity or UI assumptions.

## Milestone 6 — External catalogues and remote libraries

### Work packages
- Harden General Comic Database integration only after license, attribution, share-alike and API/data access requirements are confirmed.
- Evaluate Open Library for edition/ISBN enrichment with clear provenance; do not treat book records as authoritative comic issue records.
- Evaluate Metron only with documented API/token policy and user consent.
- Add optional Komga/Kavita connectors for user-owned remote libraries; remote records remain distinct from local files.
- Add artwork attribution, caching, fallback and user override.
- Add connector capability discovery, connection health, pagination and credential revocation.
- Ensure remote outages never make local content unavailable.

### Exit criteria
- Multiple adapters contribute candidates without provider-specific assumptions in the domain layer.
- Users can inspect provenance and choose among conflicting candidates.
- Remote records are not mistaken for downloaded files.
- Disconnecting a service removes credentials and stops requests without deleting unrelated local data.

## Milestone 7 — Backup, accounts and cross-device sync

### Backup and restore first
- Define a versioned .comicvault format with manifest, checksums, schema version, attachment inventory and migration policy.
- Export user metadata, library structure, reading state, bookmarks and preferences with explicit inclusion choices.
- Exclude source secrets and comic binaries by default; clearly label optional file inclusion and storage impact.
- Stage restore into temporary storage; validate manifest, checksums, size limits, IDs and migrations before applying.
- Apply restore transactionally with rollback and preview adds, updates, conflicts and unsupported records.
- Never interpret corrupt, incomplete or inaccessible remote backup as an empty backup.

### Optional accounts and sync
- Keep accounts optional; local-only remains fully usable.
- Define event/outbox, idempotency keys, per-entity revisions, tombstones and conflict policy before sync UI.
- Prevent stale progress events from undoing explicit manual Mark Read/Unread actions.
- Use secure authentication and server-side row-level authorization; never trust client-supplied user IDs.
- Add incremental sync, retry/backoff, offline queue, conflict inbox, last-sync status and interrupted-sync recovery.
- Use optimistic concurrency/ETags or equivalent revision checks; surface conflicts rather than silently overwriting.
- Keep source credentials, tokens and comic files out of default cloud sync.

### Exit criteria
- Backup export, validation, preview and restore cannot corrupt the current library on failure.
- Local-only use has no sign-in or network dependency.
- Two-device tests cover offline edits, duplicate event delivery, stale progress, tombstones, conflicts and interrupted sync.
- Server authorization is tested independently of client UI restrictions.

## Milestone 8 — Advanced capabilities and product polish

### Work packages
- Add statistics, reading history summaries and optional year-in-review with transparent counting rules.
- Add barcode scanning/ownership inventory only where identifiers and data coverage justify them.
- Explore guided panel view and auto panel detection as opt-in enhancements; manual navigation remains the reliable baseline.
- Add advanced search syntax, saved searches, smart lists and filter serialization with strict validation and bounded result caps.
- Add release calendar, pull-list and new-issue notifications only where legal/available data sources support them.
- Add user-created theme palettes, typography/accessibility settings and high-contrast options.
- Polish tablet, foldable, desktop and other Flutter targets after Android phone behavior is stable.
- Consider profiles/community lists only after reader/source reliability, privacy and moderation requirements are designed and funded.

### Exit criteria
- Every advanced feature has evidence of user value, documented maintenance/security cost and a complete vertical slice.
- Advanced UI does not weaken offline reading, local data ownership or accessibility.
- Optional social features are isolated from core library/reader data and can be disabled without losing core functionality.

## Cross-milestone release gates

| Gate | Required evidence |
|---|---|
| Code health | Format, analyze, focused tests, full tests and Android debug build pass on exact candidate commit |
| Data safety | Migration, rollback, foreign-key, duplicate, import/restore and corruption tests pass |
| Reader reliability | Session cleanup, ordered progress, cancellation, retry, memory bounds and restart/resume tests pass |
| Android integration | Physical-device SAF, permission revocation, lifecycle, process recreation, cleanup and navigation checks pass |
| Security | Archive limits, path traversal, untrusted URL/manifest validation, credential handling and backup privacy reviewed |
| Performance | Representative archive/library measurements recorded; no unmeasured performance claims |
| Distribution | Release artifact reproducibly built; signing, checksum, versioning and GitHub release notes verified |

A milestone may ship a safe, independently useful subset behind a capability flag. It must not introduce a hidden dependency on a later milestone. Keep a visible deferred-work list and update it after each implementation audit.

## Recommended execution order from the current audit

1. Finish the reader progress/document lifecycle PR: format, analyze, tests, Android build and physical-device checks.
2. Close remaining P0 reader/import/SAF issues; add regression tests for every confirmed defect.
3. Complete P1 boundaries: repository/use-case separation, import/document tests, pagination and migration integrity.
4. Complete and physically verify the local-first journey before source ecosystem work.
5. Implement normalized catalogue and issue tracking.
6. Add reading orders/events and personal lists.
7. Build provider contract and OPDS/declarative adapters after local core stability.
8. Add external metadata/remote libraries after terms and provenance are verified.
9. Deliver backup/restore before optional accounts and sync.
10. Add advanced features only while reliability, performance and privacy gates remain green.



## Execution status note — 15 December 2026

This note records repository delivery status; the milestone descriptions above remain planned scope and acceptance criteria.

- PR #31 (grouped reader settings bottom sheet) is merged into `main` at `d9d8e6e26228787832d2ce5a4bff25485fbf918a`.
- PR #30 progress-write ordering and failed-open cleanup, and PR #31 grouped settings, are now both on main. The core local CBZ journey and reader remain subject to physical Android verification; CI alone does not close that gate.
- The CBZ page pipeline currently deduplicates in-flight requests, uses a bounded cache and a FIFO concurrency limiter, and owns a session-scoped archive worker. It does not yet prioritize the visible page or cancel obsolete queued preloads.
- PR #33 is the active draft for the next Milestone 2 slice: visible-page request priority, cancellation of queued work outside the active page window, and stale-result rejection before caching. Formatting, analysis and the full Flutter test suite passed on run `49468236973`; the Android debug APK build is still running. PR #33 remains unmerged pending that build and review. Add stage timings after the request lifecycle is stable, then profile representative archives on physical low/mid-range Android devices.
- PDF and CBR/RAR remain separate adapter decisions. Do not add them before the selected package, licensing, security, import, lifecycle and device gates in ADR-0010 are satisfied.
- The merge-triggered Android debug build for PR #31 passed on GitHub Actions run `49466380330`. Physical-device verification has not been performed by CI.

The Mihon/Komikku research informs boundaries and operational lessons; it does not mean copying Android/Compose/Kotlin implementation details or manga-only domain assumptions. Re-check upstream source and licenses when a milestone selects a specific integration or algorithm.


## Execution status update — 15 December 2026 (after PR #33)

- PR #30 and PR #31 remain merged; PR #32 reconciled the reader documentation.
- PR #33 is now merged into `main` at `47a867bbb1b4079091a0ffce5f12b6c1f6c7946e`. Visible-page priority, queued-preload cancellation, stale-result rejection and scheduler regression tests are now part of the main reader pipeline.
- The next Milestone 2 implementation slice is stage-level reader timing instrumentation. It must measure archive open/index, entry extraction, image decode/resize/encode, cache hit/miss, total page request latency and first-page readiness.
- Physical Android validation remains outstanding. CI does not verify SAF grants/relinking, reader gestures, process recreation, low-memory behavior or real-device page-turn smoothness.
- PDF and CBR/RAR remain gated adapter decisions under ADR-0010; do not add them as part of the timing work.


## Execution status update — 15 December 2026 (after PR #34)

- PR #34 is merged into main at `3ddbe9e14cb5b39685bb9652b261029ed5054aa3`. Its exact-head Flutter CI run `49477093873` passed formatting, analysis, the full Flutter test suite and the Android debug APK build.
- CBZ stage timing is now available through the `ComicShelf.reader.*` Dart VM timeline events. This is diagnostic instrumentation, not evidence of a performance improvement.
- Physical Android profiling remains outstanding. Use [the reader device profiling runbook](research/READER_DEVICE_PROFILING.md) to record device/OS, archive size/page count, cold and repeat first-page/next-page readiness, memory and dropped frames for small, large and image-heavy CBZ fixtures.
- Keep Android SAF, permission revocation/relinking, process recreation, progress/bookmark restoration, gestures, landscape, display cutouts and low-memory checks as separate manual validation items.
- PDF is the next format candidate under ADR-0010, but it must be implemented as a complete SAF import/index-to-reader vertical slice with explicit page lifecycle, bounded rendering, progress restoration, tests and a lockfile generated by the pinned Flutter toolchain. RAR/CBR remains gated; do not infer support from the PDF work.


## Execution status update — 15 December 2026 (after PR #41)

- PR #41 is merged into `main` at `cc1e5f49d483b1357c657ee6af7a57d5ec4cb3eb`. Reading-order detail now supports drag reordering backed by a transactional exact-permutation check and collision-safe dense position updates. Unmatched entries and entry-scoped completion are preserved.
- The next Milestone 4 slice is being developed on `feat/comic-event-progress`: schema v10 event-membership-scoped completion, local event list/detail screens, issue role presentation and separate display of global read/ownership state.
- Event completion must not mutate global issue read status, ownership, local reader progress or reading-order progress. The new progress table is keyed by event and issue membership and cascades only when that membership is removed.
- Story-arc presentation/progress, missing-issue placeholders, direct issue-to-reader navigation, download availability, pull/wishlist collections and validated import/export remain outstanding.
- PR #41's merge-triggered Android debug build was still in progress at the time of the follow-up audit. Physical Android validation remains a separate gate.


## Execution status update — 15 December 2026 (category integrity)

- PR #43 is merged into `main` at `8e26b4495dee3c51d03c43a8ced3ccd509df0c75`; story-arc browsing and membership-scoped progress are now part of main.
- PR #44 is the active draft for category integrity: it serializes next-position allocation and insertion, adds duplicate/case-equivalent and rename-collision tests, verifies concurrent creation, ordering and assignment cascades, and maps duplicate names through a typed domain exception in both create and rename UI paths.
- Physical Android validation remains separate from automated tests, particularly category interaction, SAF permission/relinking and reader lifecycle checks.


## Execution status update — 15 December 2026 (after PR #44)

- PR #44 is merged into main at 8e6547617975cf6eb520309f284981f373179179. Category position allocation and insertion are transactional; create/rename duplicate conflicts use a typed domain exception while the case-insensitive unique index remains the final guard.
- The next P1 architecture slice begins extracting feature-scoped persistence APIs without creating multiple database owners. The first slice isolates library-category SQL/transactions in a Drift accessor while retaining forwarding methods for incremental migration.
- Keep the broader P1 work in view: move widget orchestration into feature application layers, add paginated library queries and query-plan review, fake-storage import/document tests, and migration rollback/foreign-key integrity coverage.
- Reader/SAF profiling and physical Android validation remain separate gates. Do not interpret CI success as device verification, and do not begin source/provider work before the local-first core gates are addressed.


## Execution status update — 15 December 2026 (library query boundary)

- PR #45 is merged into main; LibraryCategoryDao now owns category SQL and category-assignment transactions while ComicShelfDatabase remains the sole connection/schema/migration owner.
- The next P1 slice extracts local library filtering, sorting, comic lookup and row mapping into LibraryComicDao. Existing database methods remain compatibility forwarders; query behavior and ordering must remain unchanged.
- Follow this extraction with a separate paginated query contract and query-plan review, then move widget orchestration into feature application/repository layers. Fake-storage import/document tests and migration rollback/foreign-key integrity coverage remain outstanding.
- Physical Android verification of SAF, reader lifecycle, category interactions and library behavior remains a separate gate from CI.
