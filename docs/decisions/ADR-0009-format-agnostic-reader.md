# ADR-0009: Format-agnostic reader and local CBZ adapter

- **Status:** Accepted for the first reader vertical slice
- **Date:** 2026-12-12
- **Milestone:** 1 — Local CBZ library and reader

## Context

PR 2 persists a local archive record and stable page index, while PR 3 provides the library and comic detail entry points. The reader must resume from the original page index and must not make its presentation depend on ZIP-specific implementation details.

## Decision

- Define ComicDocument, ComicPageDescriptor and ComicDocumentRepository as format-agnostic domain contracts.
- Implement CBZ/ZIP as the first document adapter. The adapter reads only the requested page and validates the ZIP entry while decoding.
- Reopen the SAF-backed source through the existing Android storage bridge for each reader session. Verify the copied archive's size and SHA-256 against the imported record before decoding. A private temporary archive copy is deleted when the session closes; the user's original archive is never moved or modified.
- Decode and downscale a requested raster page on a worker isolate. Keep a document-scoped LRU cache bounded by entry count and encoded byte size.
- Persist zero-based original page progress in a separate schema-v3 table. Direction and fit mode never rewrite page identity.
- If the persisted URI is no longer readable, offer file relinking only after SHA-256 matches the originally imported archive.
- Keep progress distinct from read/completed status. Opening or leaving a comic does not silently mark it read.

## Consequences

- The viewer can later consume folder, PDF, RAR, remote or OPDS documents without changing its page contract.
- The first slice supports single-page paging, LTR/RTL, fit modes, pinch zoom and page seeking.
- Continuous mode, spreads, crop, rotation, bookmarks and additional formats remain separate follow-up work.
- Page cache and archive resources are scoped to the reader session and disposed on close.

## References

- Flutter isolates: https://docs.flutter.dev/perf/isolates
- archive 4.7.1: https://pub.dev/packages/archive/versions/4.7.1
- image 4.13.1: https://pub.dev/packages/image/versions/4.13.1
- Mihon reader settings: https://mihon.app/docs/guides/reader-settings
- Mihon page loader/viewer: https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader
