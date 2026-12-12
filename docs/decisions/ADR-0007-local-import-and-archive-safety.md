# ADR-0007: SAF-backed local import and bounded CBZ indexing

- **Status:** Accepted
- **Date:** 2026-12-12
- **Milestone:** 1 — Local CBZ library and reader
- **Scope:** First local-content vertical slice; does not claim that the reader is complete.

## Context

ComicShelf must import files and folders selected by the user without assuming that Android document providers expose stable filesystem paths. A document can be on removable storage or a cloud-backed provider, and access can be revoked or the original document moved. The product specification requires SAF URI grants, safe ZIP/CBZ indexing, ComicInfo.xml parsing, natural page ordering, bounded resource use, cover generation, duplicate detection and a real local library.

A naive implementation that asks a file-picker plugin for a path and stores that path would fail for content:// URIs and would not guarantee access after a restart. Copying/extracting every page during import would waste storage and violate the reader's lazy page-delivery strategy.

## Decision

### 1. Android document access

Use a small Kotlin bridge in MainActivity with two user-initiated SAF actions:

- ACTION_OPEN_DOCUMENT for one or more files.
- ACTION_OPEN_DOCUMENT_TREE for a user-selected folder, traversed through DocumentsContract.

Request read access and call takePersistableUriPermission when the provider offers a persistable grant. Persist the original content URI in SQLite. A non-persistable grant is retained as a visible import warning rather than silently represented as permanent access.

The bridge returns document metadata to Dart. It copies a selected URI to an app-private temporary cache using a bounded 64 KiB streaming loop, enforces a 512 MiB input limit, and removes temporary files after indexing. The original document is never renamed, moved or modified. Folder enumeration is capped at 2,000 archive candidates and 16 directory levels.

A separate Dart AndroidSafStorage interface keeps the UI and import service independent from the platform channel. This is intentionally Android-first; additional platforms require their own storage adapters.

### 2. Archive and image processing

Use archive 4.7.1 for ZIP/CBZ only. InputFileStream and ZipDecoder.decodeStream keep the compressed archive file-backed while the central directory and entry metadata are inspected. The import path does not extract the entire archive.

Before indexing:
- Require a ZIP signature and a plausible file length.
- Cap archive entries at 20,000 and entry names at 1,024 characters.
- Reject absolute paths, drive-letter paths, .. path segments, symbolic links and NUL-containing names.
- Ignore known operating-system metadata entries.
- Cap one uncompressed entry at 128 MiB and total declared expansion at 2 GiB.
- Reject implausible compression ratios above 200:1 for entries larger than 1 MiB.
- Identify page images by their file signatures, not their filename extensions.
- Read only small image prefixes for page identification; fully decode only the selected cover.
- Limit the cover payload to 32 MiB and cover decoding to 40 million pixels, then write a 360-pixel JPEG thumbnail to app-private support storage.

Archive indexing, XML parsing and cover decoding run through Flutter's compute worker boundary on native platforms. The batch service scans sequentially, avoiding unbounded parallel decoders. Cancellation is honored between archive files; the currently running archive is allowed to finish cleanly.

The import does not treat a successful index as proof that every page is decodable. Individual page decompression and CRC validation belong to the reader's page-provider stage, where a failure can be reported against a specific page.

### 3. ComicInfo.xml

Use the xml package with a strict 1 MiB input limit. Reject DTD/entity declarations before parsing; the parser never loads external DTDs or entities. Map commonly used Western-comic fields while preserving unknown tags and the original XML for forward compatibility.

Number remains a string. ComicInfo Image indexes are mapped against the archive's original image-entry order, not against a filename-sorted list. If the index set is incomplete, duplicated or out of range, use deterministic natural filename ordering and surface a metadata warning. Prefer Type=FrontCover; preserve all page roles, including Delete, as metadata.

Malformed metadata must not reject an otherwise readable archive.

### 4. Persistence and duplicate policy

Use Drift/SQLite with a version-1 local schema:
- local_comics stores source URI, file identity, hash, import time, cover path, metadata and page count.
- comic_pages stores stable page keys, original archive entry paths, sizes, CRC values and ComicInfo page roles.
- Foreign keys cascade page-index removal with the parent comic.

Comic bytes remain outside SQLite. Covers live in the app-private support directory. Insert a comic and its page index in one database transaction.

Detect duplicates first by exact source URI, then by a streaming SHA-256 content hash. This first version hashes the selected archive during import; a future UX may offer a skip-hash option for very large batches.

### 5. User experience

The Library is now backed by persisted records. Import is explicitly user-initiated, supports multiple files or a selected folder, shows a review list with detected title/page count/cover/warnings, skips duplicates, and reports per-file failures without aborting the rest of the batch.

If the user cancels a batch, already-scanned candidates remain available for review; the current archive finishes before the scan stops. Canceling the review removes generated cover thumbnails for candidates that were not imported.

## Consequences

### Positive

- Works with Android content:// documents rather than relying on raw paths.
- Retains user-selected document grants where Android supports persistence.
- Leaves original archives untouched and avoids extracting all page data.
- Resource limits are explicit and independently testable.
- ComicInfo remains interoperable and forward-compatible.
- Library records survive app restarts without an account or network.
- Archive and XML work is moved away from the UI isolate on Android.

### Trade-offs and limitations

- The bridge is Android-specific; other platforms need separate adapters.
- A provider may revoke access or fail to persist a grant. The app must offer reauthorization when a later reader cannot reopen a URI.
- The initial vertical slice supports CBZ and ZIP only. PDF, CBR/RAR, CB7/7z, image folders as reader documents and remote pages remain later work.
- Page decoding, reading progress, reader UI and full library presentation modes are not implemented by this ADR.
- The database currently uses Drift's low-level SQL APIs with an explicit schema; convert complex queries to typed Drift table definitions as the domain grows.
- compute runs in a native worker isolate on Android; web's compute implementation is not a guarantee of background CPU execution. Web is not a P0 target.
- A full SHA-256 pass adds I/O during import, but provides content-level duplicate detection independent of filename.

## References

- Android SAF overview: https://developer.android.com/training/data-storage/shared/documents-files
- Android ACTION_OPEN_DOCUMENT: https://developer.android.com/reference/android/content/Intent#ACTION_OPEN_DOCUMENT
- Android ACTION_OPEN_DOCUMENT_TREE: https://developer.android.com/reference/android/content/Intent#ACTION_OPEN_DOCUMENT_TREE
- Android takePersistableUriPermission: https://developer.android.com/reference/android/content/ContentResolver#takePersistableUriPermission(android.net.Uri,int)
- archive package: https://pub.dev/packages/archive
- archive streaming input: https://pub.dev/documentation/archive/latest/archive/InputFileStream-class.html
- archive ZIP decoder: https://pub.dev/documentation/archive/latest/archive/ZipDecoder-class.html
- archive file metadata: https://pub.dev/documentation/archive/latest/archive/ArchiveFile-class.html
- image package: https://pub.dev/packages/image
- XML package: https://pub.dev/packages/xml
- ComicInfo schema: https://github.com/anansi-project/comicinfo
- Drift low-level SQL API: https://drift.simonbinder.eu/guides/migrating_to_drift/
- Flutter compute: https://api.flutter.dev/flutter/foundation/compute.html
- file_picker SAF implementation report: https://github.com/vicajilau/flutter_file_picker/issues/2257
