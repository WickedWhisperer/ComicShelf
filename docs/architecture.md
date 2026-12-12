# ComicShelf Architecture Baseline

This document records the implementation baseline from the master project specification. The master specification remains authoritative if a detail differs.

## Product boundaries

- **Reader/library:** local files, import, page delivery, reading progress, bookmarks and local settings.
- **Catalogue:** provider-sourced publishers, imprints, creators, series/runs, issues, variants, editions and events.
- **Tracking:** user-owned library membership, series/issue states, ownership, ratings, notes, reading sessions and lists.
- **Content sources:** local files, OPDS, declarative HTTP providers and (Android-only, later) trusted native extensions.
- **Cloud:** optional sync/backup. It must never gate local use or upload comic pages by default.

Catalogue records do not imply file availability. Source results do not become canonical catalogue records until mapped. User tracking state must survive provider removal.

## Runtime dependency direction

```text
Flutter Views
    ↓
Riverpod feature state / view models
    ↓
Domain use cases (only where logic is complex or reused)
    ↓
Repository interfaces
    ↓
Drift / SQLite | File & archive services | HTTP/OPDS adapters | Optional sync
```

Presentation never talks directly to SQLite, files, archive libraries or provider APIs. Services wrap external capabilities; repositories own caching, persistence, mapping and error policy. Domain models remain independent of Flutter, Drift-generated classes and provider DTOs.

## Navigation

Five persistent top-level destinations, following Mihon/Komikku:
1. Library
2. Updates
3. History
4. Browse
5. More

Use a persistent nested navigation shell. Compact screens use bottom navigation; wider layouts use a navigation rail/sidebar. Browse owns nested Discover, Sources, Feed and Repositories destinations. Reader is a full-screen route outside the shell and restores the prior tab/stack on exit.

## Local-first data

Drift/SQLite is the device source of truth. Use UUIDs for user-owned records, explicit migrations from schema version 1, foreign keys and SQL-side filtering/pagination. Keep comic bytes outside SQLite. Store SAF URI grants/file references, hashes, metadata and page indexes only.

Separate:
- catalogue entities (publisher, imprint, series, issue, variant, edition, creator, character, story arc);
- local content (file, archive entry/page index, download/cache);
- user state (library membership, category, issue status, ownership, progress, bookmarks, ratings, notes, sessions);
- provider identity/provenance (external IDs, source IDs, licenses, artwork origin).

## Source boundary

All sources implement a typed `ComicSource` capability contract. Initial portable integrations are OPDS 1.2 and validated declarative HTTP manifests. No arbitrary downloaded Dart/JavaScript execution. A future Android APK extension engine is isolated in Kotlin behind a versioned typed bridge; signer verification and explicit trust are mandatory, and APK code must be treated as fully privileged host-process code.

A source receives only its own credential store and network scope. It never receives a database handle, unrelated file access or cloud admin secrets. Per-source errors must not affect local reading or other sources.

## Reader boundary

The reader consumes a format-agnostic `ComicDocument` / page-provider contract. CBZ/ZIP, folders, PDF, CBR and remote pages are adapters. Archive indexing, XML parsing and image decoding run off the UI isolate, use bounded resources and reject unsafe paths/oversized content. Progress stores stable original page indexes, independent of display mode or RTL layout.

## Milestone 0 implementation scope

- Establish the Flutter app shell and theme.
- Add Riverpod, go_router and Drift dependencies compatible with the checked-in SDK.
- Implement five persistent adaptive navigation destinations.
- Add baseline ADRs and CI for format, analyze, test and Android debug build.
- Do not create mock comic catalogues or pretend unfinished features work.


## First local-import vertical slice (PR 2)

The Library route is now connected to a real local repository. The import boundary is:

```text
LibraryScreen
  → ComicImportService
    → AndroidSafStorage (Dart interface)
      → Kotlin SAF MethodChannel
        → ContentResolver / DocumentsContract
    → temporary app-private archive copy
    → compute worker
      → ComicArchiveIndexer
        → ZIP central directory / page entry index
        → ComicInfoParser
        → bounded cover thumbnail
    → ComicShelfDatabase (Drift / SQLite)
      → local_comics
      → comic_pages
```

### Storage invariants

- Persist the original SAF content URI; never treat it as a permanent absolute path.
- Persist a read grant when the provider supports it. A missing grant is surfaced as an import warning, not hidden.
- The temporary copy is app-private and removed after indexing. The original comic archive is never modified or moved.
- Comic page bytes remain in the source archive. SQLite stores metadata and page descriptors, not image blobs.
- Cover thumbnails are app-private derived files and can be regenerated from the source archive.

### Import invariants

- Batch work is sequential and cancellation is observed between archives.
- Archive/XML/image indexing is dispatched through Flutter's worker boundary on native platforms.
- ZIP entry paths and declared resource sizes are checked before page indexing.
- ComicInfo page indexes refer to original archive image-entry order. Natural filename ordering is only the fallback.
- Duplicate identity is first source URI, then a streaming SHA-256 content hash.
- A single malformed archive produces a per-file failure and does not abort the remaining batch.

### Current database schema

Schema version 1 contains:

- `local_comics`: stable local ID, source URI, original filename, file size, import timestamp, SHA-256, ComicInfo fields/raw XML, cover thumbnail path, page count and metadata warning.
- `comic_pages`: stable page key, parent comic ID, display index, archive entry path, compressed/uncompressed sizes, CRC32, ComicInfo page role and double-page marker.

The first schema uses Drift's low-level SQL API with an explicit migration. Keep SQL schema changes versioned and add migration tests before changing the schema. As query complexity grows, prefer generated typed Drift table definitions and repository queries rather than allowing raw SQL to spread through presentation code.

### Deliberately deferred

- Format-agnostic `ComicDocument` and page-provider contract, page decoding, reader session and progress: PR 4.
- Grid/list, categories, sorting, filters, search and bulk operations: PR 3.
- Raw image-folder documents, PDF and RAR/CBR adapters: later format work.
- Metadata providers, OPDS, source extensions, cloud sync and accounts: later milestones.


## Library management (schema v2)

Library screens submit immutable `LibraryQuery` values to Riverpod family providers. The Drift repository performs search, filters, category membership and sorting in SQL; widgets do not load all rows and sort them locally. Schema v2 adds manual `library_categories`, `comic_category_assignments`, `library_preferences` and separate user override columns on `local_comics`. Imported ComicInfo values remain unchanged. Category membership is a user grouping; tracker-derived Reading/Planned/Completed views are added with the series/issue tracker milestone rather than fabricated on local archive records. Removing an entry removes the database record and generated thumbnail only; original SAF documents are untouched.


## Reader engine (PR 4, schema v3)

The reader UI depends on the format-agnostic ComicDocument and ComicDocumentRepository contracts. The first adapter is a local CBZ/ZIP document. The repository resolves the saved SAF URI, makes a temporary private copy for the active reading session, verifies its byte size and SHA-256 against the imported record, and deletes that copy when the document closes. If a provider grant has been revoked, the reader can request a replacement selection and only relink when its SHA-256 matches the imported archive.

Page descriptors are read from the existing comic_pages index; the original page index and stable key remain independent of reading direction or presentation. Each page request reopens the ZIP central directory, reads only the requested entry, verifies ZIP data and decodes the raster on a worker isolate. The returned image is downscaled to the current viewport before it reaches the Flutter view. A small LRU cache is scoped to the open document and bounded by both entry count and encoded bytes.

Schema v3 adds comic_reader_progress, keyed by local comic ID, and stores the zero-based original page index plus its update timestamp. Writes are debounced during navigation and flushed when the app is backgrounded or the reader route closes. Read/completed state remains separate and is not inferred merely from opening a document.


## Catalogue and tracker schema (PR 6, schema v6)

The catalogue is a separate local domain from imported files. Schema v5 adds normalized publisher, imprint, creator, series/run, issue, variant, collected-edition, issue-credit, external-identifier and field-level metadata-provenance records. Schema v6 adds persisted provider metadata candidates and explicit conflict resolution; selecting a candidate updates the reviewed field and supersedes competing pending values. Schema v7 adds story arcs, ordered arc issues, personal reading lists and ordered reading-list entries. Unresolved issue placeholders retain their display metadata when no catalogue issue is available. The issue display_number is text and deliberately has no uniqueness constraint: 1, 1A, 1/2, Annual 2, 0, -1 and reprints can coexist in one run when source data says they are distinct.

local_file_link connects an imported archive to a catalogue issue only after explicit or sufficiently confident matching. An imported local comic remains valid with zero links. Provider IDs are stored as external identifiers, never as internal primary keys.

Personal state is separate:
- library_series / library_issue represent membership.
- user_series_state stores Planned / Reading / On Hold / Dropped / Completed.
- user_issue_state stores Unread / In Progress / Read, progress, rating, notes, ownership, owned format, condition/grade and optional purchase details.
- read_session records issue reading sessions.

Ownership does not imply read status. Catalogue facts never contain a user's personal rating, notes or purchase data. All state is local-first; no account is required.

### Metadata matching and provenance

IssueMatchInput is scored against catalogue candidates using provider identity, barcode/ISBN, normalized series title, publisher/imprint, run year/volume, exact display issue number, issue title/date and creator overlap. The result exposes score, matched fields and mismatches. Auto-link requires a high score and a clear lead; otherwise the user selects a series and issue in the manual matching flow. Issue number alone is never sufficient.

Field merge precedence is user override > local ComicInfo > primary provider > secondary provider. Provider refreshes cannot overwrite user edits; provenance rows retain provider, field, retrieval time, license, source URL, confidence and payload hash.

The GCD adapter is a versioned payload mapper, not an assumption that GCD's current API schema is stable. It maps documented v1 fields, rejects missing required fields, stores the GCD identifier separately and carries CC BY-SA 4.0 attribution metadata. Cover artwork is intentionally not imported by this adapter because GCD states cover-image rights are reserved separately. There is no automatic bulk sync or background crawler.


## Source engine implementation (PR 8)

The source feature is a provider boundary, not a dependency of the local reader.

- ComicSource describes capabilities and returns Western-comic series, issues and page descriptors.
- OPDS 1.2 Atom feeds preserve navigation, acquisition media types, cover links, OpenSearch templates and pagination.
- Declarative HTTP sources are data-only manifest adapters. They issue GET requests and map versioned JSON response shapes; manifests cannot execute downloaded code.
- Source definitions and saved searches are stored in SQLite schema v8. Removing a source cascades only its saved searches and never removes local comics or catalogue tracking records.
- Source bearer credentials are keyed by source ID and credential name. Android encrypts values with AES-GCM using an Android Keystore key; credentials are never stored in source manifests or the database.
- HTTP requests require HTTPS and an exact configured host allowlist, reject userinfo/fragments, limit redirects to the original host, apply response-size and time limits, and do not follow arbitrary cross-host redirects.
- The Android com.comicshelf/sources channel exposes a versioned bridge and credential storage only. It does not load APKs or execute third-party code; that remains the separately gated PR 9.

Browse follows the Mihon/Komikku nested-destination pattern: Catalogue, Sources and Feed live inside Browse. Source failures are displayed per source and do not block local Library, Reader, catalogue or reading-order features.
