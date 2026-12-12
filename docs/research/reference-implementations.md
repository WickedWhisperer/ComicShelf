# Reference Implementations and Flutter Adaptation

Research snapshot: 12 December 2026. The master project specification remains authoritative. These references are implementation studies, not code to copy.

## Mihon — primary interaction and source reference

Repository: https://github.com/mihonapp/mihon

Files inspected:
- `app/src/main/java/eu/kanade/tachiyomi/ui/home/HomeScreen.kt`
- `app/src/main/java/eu/kanade/tachiyomi/ui/library/LibraryTab.kt`
- `app/src/main/java/eu/kanade/presentation/library/components/LibraryContent.kt`
- `app/src/main/java/eu/kanade/presentation/library/components/LibraryPager.kt`
- Source API: `source-api/src/main/kotlin/eu/kanade/tachiyomi/source/Source.kt`

Observed behavior and adaptation:
- The home shell has five top-level destinations: Library, Updates, History, Browse and More. Tablet/large layouts switch from bottom navigation to a navigation rail. Implement this with Flutter's `StatefulShellRoute.indexedStack`, Riverpod state and a width-adaptive NavigationBar/NavigationRail.
- Library state is richer than a grid: category pages, search, active filters, selection, bulk actions, refresh, random open and continue-reading. Use a LibraryViewModel and repository queries; do not put sorting/filter logic inside widgets.
- Category pages are horizontally paged. Preserve the selected category when switching tabs and restore each branch's nested navigation state.
- Long-press enters selection; while selection is active, taps toggle selection rather than opening a comic. Range selection and select/invert/all are explicit operations.
- Pull-to-refresh is disabled while bulk selection is active. Updates are background work and expose progress/errors rather than blocking the screen.
- Source contracts cover popular/latest/search, detail, chapter list and page list. For Western comics rename the concepts to catalogue entry/series, issue and page/document; do not retain manga's title/chapter assumptions.
- Reselecting a top-level tab can perform a contextual action (for example, open global search); implement this deliberately rather than relying on default tab behavior.

## Komikku — feed and workflow reference

Repository: https://github.com/komikku-app/komikku

Files inspected:
- `app/src/main/java/eu/kanade/tachiyomi/ui/home/HomeScreen.kt`
- `app/src/main/java/eu/kanade/tachiyomi/ui/browse/BrowseTab.kt`

Observed behavior and adaptation:
- Browse is a nested destination, not one giant catalogue screen. It contains Sources, Feed, Extensions and source migration in the inspected version.
- Feed is integrated as a first-class browse tab and can be reordered/hidden through preferences. Saved searches and per-source latest content are useful for ComicShelf, but should be added after basic source discovery works.
- Komikku adds grouped updates, saved-search chips, source/language labels, bulk favorites, merge and range selection, source-repository enable/disable, and update-error management.
- These behaviors map naturally to Flutter nested routes, persistent feature state, async providers and background task state.
- Source migration is not just changing a source ID. It requires matching entries, preserving library state, and resolving ambiguous duplicates. Keep it a later feature.

## Comicko / komikku-flutter — Flutter implementation study

Repository: https://github.com/vvnling/komikku-flutter

Files inspected:
- `lib/ui/shell/k_app_shell.dart`
- `lib/ui/screens/library/library_screen.dart`
- `lib/ui/screens/reader/reader_screen.dart`
- `lib/ui/screens/reader/chapter_session.dart`
- `lib/ui/screens/reader/paged_viewer.dart`
- `lib/data/sources/source.dart`
- `lib/data/sources/local_source.dart`
- `lib/data/db/database.dart`
- `lib/data/db/repositories.dart`

Useful patterns:
- A custom app shell can keep page state alive while switching tabs; Flutter's indexed navigation shell is a more maintainable starting point for ComicShelf.
- Library query state includes category, search, downloaded/unread/started/tracked filters, sort order, hidden categories and bulk selection. These should become explicit immutable UI state and repository query parameters.
- A reader session separates chapter/page acquisition from the viewer. ComicShelf should go further: a format-agnostic ComicDocument/PageProvider interface must isolate CBZ, PDF, folder, remote and future CBR readers.
- The paged viewer demonstrates the complexity of gesture arbitration: page flip, pinch zoom, double-tap, tap zones, autoscroll and chapter edges must cooperate. Implement these as tested interaction state, not a large build method.
- Drift tables and repositories are a practical local-first basis, but Comicko's manga-shaped data model is not suitable for Western issue identity.
- Its local source uses path-oriented folder access and synchronous directory/archive operations. Do not copy this as-is: ComicShelf must use Android Storage Access Framework URI grants, persist access where supported, and move indexing/decompression/image work off the UI isolate.
- Its app-wide service locator and source/page models are a reference only; ComicShelf uses repository interfaces, Riverpod dependency injection and explicit source capability/security boundaries.

## Comic reading and library UX references

- Panels: https://www.panels.app/
- YACReader feature overview: https://www.yacreader.com/features
- ComicScreen: https://play.google.com/store/apps/details?id=com.viewer.comicscreen
- Perfect Viewer: https://play.google.com/store/apps/details?id=com.rookiestudio.perfectviewer
- Komga: https://komga.org/
- Kavita: https://www.kavitareader.com/

Study these for cover handling, continuous scroll, double-page spreads, crop/fit behavior, page navigation, metadata editing and server-backed libraries. Do not assume feature descriptions imply an available public API.

## Western comic catalogue and collection references

- Grand Comics Database: https://www.comics.org/
- GCD API implementation: https://github.com/GrandComicsDatabase/gcd-django
- Metron API: https://github.com/Metron-Project/metron/blob/master/api/README.md
- League of Comic Geeks: https://leagueofcomicgeeks.com/
- CLZ Comics: https://clz.com/comics/mobile
- Comic Vine API: https://comicvine.gamespot.com/api/
- Open Library API: https://openlibrary.org/developers/api

Important integration constraints:
- GCD's website documents an initial REST API, but explicitly says endpoint URLs are stable while fields and response formats are not yet stable. GCD also offers structured exports. Its database data is CC BY-SA 4.0; cover image rights remain with their respective copyright holders. Prototype against a versioned adapter and preserve attribution; do not hardcode a fragile schema as the canonical ComicShelf model.
- Metron exposes a substantial REST API for series, issues, publishers, imprints, creators, arcs, variants and collection workflows. Its documented API requires authentication; users can create revocable bearer tokens. It publishes per-account rate limits and attribution metadata. It is a candidate optional user-connected provider, not an anonymous default backend.
- Comic Vine requires an API key, is non-commercial only, asks for attribution/backlinks, limits requests to 200 per resource per hour and prohibits redistribution/reproduction of raw data. It must not be treated as an unrestricted bundled catalogue provider.
- League of Comic Geeks documents that its API access is retailer-only. Do not depend on undocumented private endpoints.
- Open Library is useful for collected editions/ISBN-oriented book records, not a complete single-issue comic database.
- Catalogue metadata and cover art are different rights domains. Never infer cover redistribution permission from metadata API access.

## File metadata and source protocols

- ComicInfo.xml home/schema: https://github.com/anansi-project/comicinfo
- ComicInfo documentation: https://anansi-project.github.io/docs/comicinfo/documentation
- OPDS 1.2: https://github.com/opds-community/specs/blob/master/opds-1.2.md
- Android Storage Access Framework: https://developer.android.com/training/data-storage/shared/documents-files
- Android document provider model: https://developer.android.com/guide/topics/providers/document-provider

Implementation implications:
- ComicInfo's `Number` is text, not a numeric column. `Volume` can be an ordinal or year; alternate-series fields exist. Preserve raw values and source provenance.
- Parse ComicInfo.xml defensively with size limits and a schema-aware parser. It is one metadata source, not the complete catalogue model.
- OPDS distinguishes navigation feeds from acquisition feeds. Preserve link relations, media types, pagination and acquisition links; do not reduce OPDS to a list of URLs.
- Android SAF `ACTION_OPEN_DOCUMENT` and `ACTION_OPEN_DOCUMENT_TREE` grant user-selected access. Use persistable URI permissions when offered and handle moved/deleted/revoked documents gracefully.

## Flutter stack references

- Flutter architecture: https://docs.flutter.dev/app-architecture
- Flutter architecture recommendations: https://docs.flutter.dev/app-architecture/recommendations
- Riverpod: https://riverpod.dev/
- go_router: https://pub.dev/packages/go_router
- Drift: https://pub.dev/packages/drift
- archive: https://pub.dev/packages/archive
- pdfx: https://pub.dev/packages/pdfx
- file_picker: https://pub.dev/packages/file_picker

The repository requires Dart >=3.14.2. CI is pinned to Flutter 3.50.3 (the Flutter release selected for the required Dart SDK), with flutter_riverpod 3.5.0, go_router 18.2.0, Drift 2.36.0, drift_dev 2.36.0 and build_runner 2.17.1. PR 2 adds archive 4.7.1, image 4.13.1, crypto 3.0.8, path_provider 2.1.6 and xml 7.2.0. The committed lockfile must be regenerated from this exact toolchain and then checked with --enforce-lockfile.


## PR 2 — local import implementation research

### Android SAF choice

The Android platform documentation recommends the Storage Access Framework for user-selected documents and folders. ComicShelf uses ACTION_OPEN_DOCUMENT for multi-file selection and ACTION_OPEN_DOCUMENT_TREE for folder selection, with persistable read permission when offered. The app stores the URI rather than a path and opens it through ContentResolver.

A native bridge is used instead of assuming that every Flutter file picker returns a durable path. The current file_picker Android SAF feature has an implementation report describing AndroidSAFOptions being ignored because the Dart and Kotlin argument nesting differs, which can result in transient rather than persistent grants. This is a version-specific report, not proof that every file_picker release is broken; it is enough reason for this first critical storage path to use a small, app-owned bridge with a testable contract.

References:
- https://developer.android.com/training/data-storage/shared/documents-files
- https://developer.android.com/reference/android/content/Intent#ACTION_OPEN_DOCUMENT
- https://developer.android.com/reference/android/content/Intent#ACTION_OPEN_DOCUMENT_TREE
- https://developer.android.com/reference/android/content/ContentResolver#takePersistableUriPermission(android.net.Uri,int)
- https://github.com/vicajilau/flutter_file_picker/issues/2257

### Archive and image package choice

The archive package is used only for ZIP/CBZ. Its v4 API exposes InputFileStream, ZipDecoder.decodeStream and ZipFile entry metadata. The implementation uses a file-backed input stream and does not extract every page. It checks central-directory metadata and decompresses only bounded prefixes, ComicInfo.xml and the selected cover during import. Per-page decoding/CRC handling is reserved for the reader adapter.

The package's 4.4/4.6/4.7 changelog includes fixes around crafted ZIP64 sizes, truncated archives, symlinks/path handling and oversized declared entries. Those fixes do not replace ComicShelf's own limits and validation.

The image package is pure Dart and supports JPEG, PNG, GIF, WebP and BMP decoding/resizing. Cover decoding is capped by payload size and pixel budget. It is not used to decode every page during import.

References:
- https://pub.dev/packages/archive
- https://pub.dev/documentation/archive/latest/archive/InputFileStream-class.html
- https://pub.dev/documentation/archive/latest/archive/ZipDecoder-class.html
- https://pub.dev/documentation/archive/latest/archive/ZipFile-class.html
- https://pub.dev/packages/image
- https://pub.dev/packages/xml
- https://pub.dev/packages/crypto
- https://pub.dev/packages/path_provider

### Flutter execution and persistence

Flutter's compute API provides the native worker-isolate boundary for archive indexing, XML parsing and cover decoding. The batch is sequential so many large archives cannot create an unbounded number of isolates or decompression tasks. On web, compute does not guarantee a separate worker; web remains outside the P0 target.

Drift's low-level customSelect/customInsert/customStatement APIs allow an explicit SQL schema and transactions without placing SQL access in widgets. PR 2 uses that API for a small schema version 1; future complex queries should move toward typed Drift tables and generated query code.

References:
- https://api.flutter.dev/flutter/foundation/compute.html
- https://drift.simonbinder.eu/guides/migrating_to_drift/
- https://pub.dev/documentation/drift/latest/drift/GeneratedDatabase-class.html

### Import safety policy implemented

- 512 MiB compressed input ceiling.
- 20,000 archive-entry ceiling and 1,024-character path ceiling.
- 128 MiB per-entry and 2 GiB total declared expansion ceilings.
- 200:1 compression-ratio ceiling for entries larger than 1 MiB.
- 1 MiB ComicInfo.xml ceiling; DTD/entity declarations rejected.
- 32 MiB cover payload and 40-million-pixel decode ceiling.
- Path traversal, absolute paths, drive-letter paths, symlinks and NUL-containing names rejected.
- Page images identified by signatures, not extensions.
- The archive is never extracted wholesale during import.


## Library management implementation notes

PR 3 adapts Mihon's category pager, display modes, contextual selection toolbar and cover badges to a local-file collection. ComicShelf deliberately does not copy Mihon's manga-specific chapter/unread semantics: before PR 4 there is no reading progress, and before PR 6 there is no canonical series/issue tracker. Current badges therefore identify local availability only. The initial local filters are restricted to actual imported metadata (publisher, year, metadata presence); progress, bookmarks, update and source filters appear only when those data providers exist. User metadata overrides are stored separately from embedded ComicInfo values. References: Mihon `LibraryTab.kt`, `LibraryContent.kt`, `LibraryPager.kt`, `CommonMangaItem.kt` and `LibraryToolbar.kt` listed above.


## PR 4 — CBZ reader implementation research

The first reader adapter reuses the archive 4.7.1 and image 4.13.1 dependencies already selected in PR 2; no new package is required. ZipDecoder.decodeStream supports ZIP validation and ArchiveFile.readBytes reads the selected entry. Page decoding uses the image package's decoder pixel budget and decodes only frame zero for animated raster files. The Flutter worker-isolate boundary is used for archive decompression, image decoding and viewport downscaling. The UI receives bounded encoded bytes rather than a full-resolution decoded image.

References:
- Flutter isolates and background work: https://docs.flutter.dev/perf/isolates
- Flutter background parsing: https://docs.flutter.dev/cookbook/networking/background-parsing
- archive 4.7.1: https://pub.dev/packages/archive/versions/4.7.1
- archive ZipDecoder API: https://pub.dev/documentation/archive/latest/archive/ZipDecoder-class.html
- archive ArchiveFile API: https://pub.dev/documentation/archive/latest/archive/ArchiveFile-class.html
- image 4.13.1: https://pub.dev/packages/image/versions/4.13.1
- image decoder pixel limits and performance: https://github.com/brendan-duncan/image/blob/main/doc/performance.md
- Mihon reader settings: https://mihon.app/docs/guides/reader-settings
- Mihon reader loader/viewer references: https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader and https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/viewer

The initial Western-comic reader defaults to left-to-right, offers a right-to-left override, single-page paging, fit-screen/width/height/original-size modes, pinch zoom and a page slider. Continuous scroll, double-page spreads, split-wide-pages, crop, rotation, bookmarks and PDF/CBR adapters remain PR 5 or later.
