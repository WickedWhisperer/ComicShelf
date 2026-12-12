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
