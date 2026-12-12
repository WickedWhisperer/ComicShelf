# ADR-0008: Library categories, queries and metadata overrides

- **Status:** Accepted
- **Date:** 2026-12-12
- **Milestone:** 1 — Local CBZ library and reader

## Context

The library must evolve from the import review list into a Mihon/Komikku-style collection surface without confusing a local archive with a canonical series, issue, or tracker record. The PR 2 schema stores one local archive and its page index; catalogue and tracker entities are later milestones.

## Decision

- Keep library queries in the data boundary. Widgets provide immutable query parameters; SQL performs filtering and ordering.
- Add a versioned schema migration for user-created categories, hidden-category state, comic/category assignments, display preferences and user metadata overrides.
- Treat PR 3 categories as manual local groupings. Do not fabricate Reading/Planned/Completed states before the series/issue tracker exists; those computed system views belong with the tracker model in PR 6.
- Keep imported ComicInfo values immutable from the user's perspective. Store edits in separate override columns and resolve effective values as override first, imported metadata second.
- Removing a local library record deletes only ComicShelf database rows and generated cover thumbnails. It never deletes, renames or modifies the original archive.
- Support compact grid, comfortable grid, cover-only grid and list presentation with adaptive columns and semantic labels.
- Search and filters are SQL-backed. Initial filters use fields available in local import data; unread/progress/bookmark/source filters wait for those features.
- Multi-select supports category assignment and remove-from-library. Read/unread and download actions wait for tracker and source capabilities.

## Consequences

- The library is manageable offline without catalogue APIs or an account.
- User corrections survive future metadata refreshes because they are separate from ComicInfo values.
- Tracker filters are deferred rather than exposing controls with no real data.
- A local archive is not silently promoted to a canonical series or issue; matching arrives with the catalogue milestone.

## References

- Mihon library: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/library/LibraryTab.kt
- Mihon library content: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryContent.kt
- Mihon library pager: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryPager.kt
- Mihon library item: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/CommonMangaItem.kt
- Mihon toolbar: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryToolbar.kt
- Komikku: https://github.com/komikku-app/komikku
- Flutter architecture: https://docs.flutter.dev/app-architecture/recommendations
- Drift migrations: https://drift.simonbinder.eu/migrations/
