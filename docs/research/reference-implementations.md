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

The initial repository lockfile declares Dart >=3.14.2 and Flutter >=3.47.0. The foundation branch selects Flutter 3.47.0, flutter_riverpod 3.5.0, go_router 18.2.0, Drift 2.36.0, drift_dev 2.36.0 and build_runner 2.17.1. CI must resolve and verify this exact combination before the lockfile is accepted.
