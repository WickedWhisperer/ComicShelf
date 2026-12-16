# Comic Reader — Master Product Specification & Agent Instructions

> **This is the authoritative project document.** It supersedes earlier project briefs and UI notes. Read it before making changes. If the repository already has an `AGENTS.md`, merge these requirements carefully rather than overwriting repository-specific instructions.
>
> **Research snapshot:** 12 December 2026. Package versions, external APIs, repository indexes, Android requirements and upstream implementations change. Verify current upstream documentation before adding or upgrading dependencies.
>
> **Product identity:** A GitHub-distributed, Android-first Flutter comic reader and library manager. The intended experience is strongly inspired by Mihon and Komikku, adapted for Western comic books and strengthened with a comic-specific catalogue, issue tracking, reading orders and optional account/cloud sync.

---

# PART I — PRODUCT DEFINITION

## 1. Product vision

Build a dedicated digital comic ecosystem for Western comic books and graphic novels: Marvel, DC, Vertigo, Dark Horse, Image, IDW, BOOM!, Dynamite, Valiant, independent publishers and other catalogued publishers/imprints.

The product combines three experiences:

1. **A reader and local library** similar in interaction quality and information architecture to Mihon/Komikku, with comic-specific reading controls, file imports and source downloads.
2. **A comic discovery/source ecosystem** where users can add third-party source repositories and browse provider catalogs, similar to Mihon's source/extension model. The application itself does not need to host comic files or operate a publisher store.
3. **A dedicated comic tracker** for runs, issues, variants, collected editions, story arcs and crossover reading orders. It should feel closer to a comic-specific AniList/League of Comic Geeks tracker than a manga tracker.

The product must be useful with no account, no configured source and no network connection after local files have been imported. Online sources, metadata services, cloud sync and tracking integrations must remain optional providers rather than dependencies of the core reader.

## 2. Product positioning

The product is **not**:

- An official Marvel, DC, Dark Horse or other publisher application.
- A publisher subscription service or a DRM circumvention tool.
- A self-hosted server product. It may connect to Komga/Kavita/OPDS servers, but the user should not need to run one.
- A social network in its first release.
- A website wrapper or a generic PDF viewer with a comic-themed home page.
- A single-source downloader. The core must never depend on one website remaining available.

The product **is**:

- A bring-your-own-content reader.
- A Mihon-style extensible client with a first-class local source and user-configured source repositories.
- A personal series/issue catalog and tracking database.
- A single interface for reading local files and content returned by enabled sources.

Do not describe the app as the first comic reader, first tracker or first app with cloud sync. The differentiation is the combination of these capabilities in a mobile-first application.

## 3. Primary users and core use cases

### 3.1 Primary user types

- **Digital reader:** Has CBZ/CBR/PDF archives and wants a polished library, reader and reading progress.
- **Source user:** Browses third-party source repositories, searches a source, adds a series to the library and reads/downloads issues.
- **Completionist/tracker:** Tracks individual issues, variants, rereads, ownership, reading lists and event order.
- **Mixed-platform reader:** Reads through a mix of locally imported files and external/publisher services, but wants one personal tracker.
- **Collection organizer:** Maintains physical and digital ownership separately from reading completion.

### 3.2 Critical user journeys

**Journey A — import and read a local comic**

1. Open the app for the first time.
2. Choose `Import files` or `Choose comic folder`.
3. Select a CBZ/CBR/PDF using Android's Storage Access Framework (SAF).
4. The importer inspects the file, identifies cover/page images, reads `ComicInfo.xml` where present and infers filename metadata where possible.
5. If there is a confident catalog match, link the file to the issue; otherwise create a local item and offer matching later.
6. The comic appears in Library.
7. Open it, read pages, leave the reader and later resume at the exact page/spread.
8. Reading progress and status are saved locally without sign-in.

**Journey B — browse a third-party source**

1. Add a source repository URL in Browse → Repositories.
2. Review repository identity, signing key, available source extensions and trust warning.
3. Install a source extension.
4. Open Browse → Sources and select a source.
5. Search or browse Popular/Latest/catalogue categories supported by that source.
6. Open a series detail screen and select an issue.
7. Stream its pages or download its archive, depending on capabilities.
8. Add the series/issues to the library and tracker.

**Journey C — follow an event reading order**

1. Search a story arc/crossover such as Secret Wars, Crisis on Infinite Earths or a Batman event.
2. Open the event page.
3. Inspect main issues, prologues, tie-ins and epilogues in order.
4. Add the reading order to the personal library.
5. Start at the first unread issue.
6. Mark issues read as they are completed.
7. View overall event progress and continue to the next issue.

**Journey D — cross-device sync**

1. Read an issue on Device A and save progress.
2. Sign in and let local changes upload.
3. Open Device B and download the user's tracking/library records.
4. Device B resumes the issue at the synchronized page/spread.
5. If Device A and B both changed the issue offline, apply the conflict policy defined in Part V, Section 19.

**Journey E — user tracks without owning files**

1. Find a series in the catalog.
2. Add it to the library without importing any issue files.
3. Add issue-level planned/reading/completed/owned states.
4. Continue to use the tracker while acquiring/reading issues elsewhere.

## 4. Product principles (non-negotiable)

1. **Reader-first quality:** opening and turning pages must feel fast, stable and distraction-free.
2. **Offline-first:** core library, progress, bookmarks and settings are local-first.
3. **Provider independence:** no single metadata API, source repository, cloud service or publisher can become a hard dependency.
4. **Separate metadata, content and tracking:** a catalog record is not a comic file; a file is not a tracker state.
5. **Issue-aware data:** Western-comic issue, run, edition, variant and event semantics must be represented correctly.
6. **Mihon/Komikku-inspired UX:** the navigation, library grid, categories, toolbar, browsing and reader interactions should be recognizably in that family, not a generic Material template.
7. **Comic-specific adaptation:** Western comics default to left-to-right, support two-page spreads, and treat collected editions and single issues distinctly.
8. **Extensible but controlled sources:** source code is not trusted solely because it is downloadable. Repository signing identity and user trust are explicit.
9. **No content hosting:** the app should not host or redistribute users' comic files. Cloud sync covers personal metadata/progress by default, not comic pages.
10. **Incremental implementation:** build working vertical slices and test them; do not generate the entire product in one coding pass.

## 5. Supported platform and distribution strategy

### 5.1 Initial target

- Android-first Flutter application.
- Minimum Android version target: API 26 / Android 8.0, subject to validating Flutter/plugin requirements at scaffold time.
- Portrait phone layout first, with landscape phones, tablets and foldables supported by adaptive layouts.
- GitHub Releases as the primary distribution channel. The app is not being designed around Play Store listing or publisher approval.
- APK stable and preview/beta channels.

### 5.2 Future platform support

Keep domain, metadata, file parsing and portable source APIs in Dart. Android-only extension APK loading belongs behind a platform interface and Kotlin native implementation. OPDS and declarative HTTP sources should remain portable. Do not promise iOS extension APK parity: iOS cannot install/load Android extension APKs. For a later iOS/desktop release, support portable HTTP/OPDS source adapters and local-file import without Android APK plugins.

### 5.3 Release requirements

- GitHub Actions builds debug and release APKs.
- Release signing keys must be GitHub Actions secrets, never committed.
- Stable release and preview release must have distinct version/channel handling.
- Attach APK, SHA-256 checksum, version notes and dependency/license inventory to each release.
- Optional in-app update checker may inspect GitHub Releases and hand the APK to Android's package installer. It must not silently bypass Android install confirmation.
- Never make the application depend on GitHub being reachable for local reading.

---

# PART II — RESEARCH AND PRODUCT DECISIONS

## 6. Mihon and Komikku: repository-grounded analysis

### 6.1 Repositories studied

- Mihon: https://github.com/mihonapp/mihon
- Komikku: https://github.com/komikku-app/komikku
- Mihon documentation: https://mihon.app/docs/
- Komikku documentation/site: https://komikku-app.github.io/

Both repositories are Android/Kotlin/Jetpack Compose applications, not Flutter applications. Use them as behavioral and architectural references. Reimplement the experience in Flutter; do not attempt to port Jetpack Compose widgets into Dart.

Mihon's README describes local reading, configurable reader modes, tracker integrations, categories, themes, scheduled library updates and local/cloud backup. Komikku identifies itself as a Mihon/TachiyomiSY-based fork and lists additional features such as source feeds, cover-derived themes, related-title suggestions, bulk actions, hidden categories, custom palettes, source repository management and improved library browsing.

### 6.2 Main navigation pattern

Mihon's current `HomeScreen.kt` uses five top-level destinations:

1. Library
2. Updates
3. History
4. Browse
5. More

It uses adaptive navigation: a bottom navigation bar on compact screens and a navigation rail on wider layouts. Komikku retains the same five destinations and adds a preference for bottom navigation labels. The app shell remembers nested navigation and supports tab re-selection behavior.

**Product decision:** retain these five main destinations. The comic application may call the fourth destination `Browse` rather than `Discover` because it contains sources, repositories, catalogue discovery and feeds.

Source references:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/home/HomeScreen.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/tachiyomi/ui/home/HomeScreen.kt

### 6.3 Library implementation and behavior

Mihon's library is more than a grid. The implementation separates:

- `LibraryTab` / `LibraryViewModel`: screen state, category selection, search, refresh, selection and actions.
- `LibraryContent`: category tabs, pull-to-refresh and a horizontal pager.
- `LibraryPager`: lazy composition of the active page and near-adjacent pages, selection state and display-mode switching.
- `LibraryCompactGrid`, `LibraryComfortableGrid`, `LibraryList`: separate renderers for the supported display modes.
- `CommonMangaItem`: shared cover/item behavior, badges, selection and continue-reading affordances.
- `LibraryToolbar`: regular mode and selection mode actions.
- `LibrarySettingsDialog`: filter, sort and display settings.

Observed interaction patterns:

- Horizontal category tabs are synchronized with swipeable category pages.
- Categories may show item counts.
- The toolbar changes when one or more items are selected.
- Long-press starts selection; range selection is supported in the grid/list.
- Bulk actions include changing categories, marking read/unread, downloading and deleting/removing entries where applicable.
- The library supports compact grid, comfortable grid and list; cover-only grid is also a display mode.
- Cover badges communicate item state such as unread/download count and source/language/local status.
- A continue-reading affordance can appear on cover cards.
- Search can offer global search when no local result is found.
- Filter and sort settings are separate; sorting includes alphabetic, totals, last-read, last-updated, unread count, latest item, date added and random options.
- Grid columns can be configured per orientation.

**Product decision:** reproduce these interaction principles. Replace chapter/unread counts with comic-specific issue/read/owned counts, and add issue progress badges. Category filtering/sorting must be stateful per category. Keep list/grid implementations separate enough to tune visual density without duplicating business logic.

Source references:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/library/LibraryTab.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryContent.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryPager.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/CommonMangaItem.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/components/LibraryToolbar.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/library/LibrarySettingsDialog.kt

### 6.4 Browse and extension architecture

Mihon's Browse destination separates source browsing from extension/repository management. The source browser supports source-specific search, filters, popular/latest listings and global search. Extension management covers repositories, installed extensions, available extensions, updates, install state and source configuration. Komikku adds a source feed/saved-search feed that can show results from multiple sources, configure feed order and manage feed entries.

Mihon code references:
- `app/src/main/java/eu/kanade/tachiyomi/ui/browse/BrowseTab.kt`
- `app/src/main/java/eu/kanade/tachiyomi/ui/browse/source/SourcesTab.kt`
- `app/src/main/java/eu/kanade/tachiyomi/ui/browse/extension/ExtensionsTab.kt`
- `app/src/main/java/eu/kanade/tachiyomi/extension/ExtensionManager.kt`
- `app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt`
- `source-api/src/main/kotlin/eu/kanade/tachiyomi/source/Source.kt`

Komikku's `BrowseTab.kt` contains source/feed/extension/migration nested tabs and allows feed visibility/order preferences. Its additional Feed UI groups saved searches and supports result rows, per-feed selection and actions.

**Product decision:** Browse should have nested tabs or sub-destinations for `Discover`, `Sources`, `Feed`, and `Extensions/Repositories`. Keep the top-level navigation stable and avoid placing source repositories in the main bottom bar.

### 6.5 The real Mihon APK extension model

This is an important technical finding: Mihon extensions are not simply scripts or dynamically loaded Dart modules.

Mihon's current `ExtensionManager.kt` describes extensions installed as separate APKs. Its `ExtensionLoader.kt`:

- Detects packages that declare the `tachiyomi.extension` package feature.
- Reads extension metadata including source class, optional source factory, human-readable name, extension library version and content warning.
- Checks package signatures and repository trust. Untrusted extensions are not loaded until the user explicitly trusts the signing identity.
- Creates a delegate-last class loader for the extension APK and instantiates its source classes (or a `SourceFactory`).
- Supports both shared extensions installed as Android packages and private extension APK files stored under the app's private files directory.
- Checks supported extension library versions and handles load failures per extension.
- Refreshes installed/available extension status from repositories.

The `ExtensionInstaller` downloads the APK, inspects package information and compares its signing identity with the repository's signing key before installation. Extensions can be privately stored or installed as system packages. The `AndroidSourceManager` registers the loaded extension sources and a built-in local source.

**Critical security interpretation:** signature checking proves that an APK was signed by the expected key; it does not prove the code is harmless. Mihon's documentation warns that third-party extensions have full access to the app and may contain malware. Because extensions are loaded into the host app process, treat them as trusted executable code, not sandboxed content.

Source references:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/ExtensionManager.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionInstaller.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/source/AndroidSourceManager.kt
- https://github.com/mihonapp/mihon/blob/main/source-api/src/main/kotlin/eu/kanade/tachiyomi/source/Source.kt
- https://mihon.app/docs/faq/browse/extensions

**Product decision:** Android-first builds should support a Mihon-style APK source extension engine behind a Kotlin platform bridge. This is more compatible with existing source ecosystems than attempting to load arbitrary Dart code into an AOT Flutter release. Portable OPDS and declarative HTTP providers remain available for future non-Android platforms.

### 6.6 Source API pattern

Mihon's current `Source` contract exposes stable identity/name/language and methods corresponding to:

- popular listing
- latest listing
- search with pagination and filters
- fetch series details and/or issue/chapter listings
- return ordered pages for a selected issue/chapter

The current upstream API uses suspend functions for core methods; `CatalogueSource` is marked deprecated in favor of `Source` directly. This is a useful minimal conceptual contract for our own API.

**Product decision:** design our internal source abstraction around `ComicSeries`, `ComicIssue` and `ComicPage`. Provide a compatibility adapter for the Mihon `Source`/`SourceFactory` model where feasible. Do not force the entire application domain to use manga/chapter property names simply because existing extension APIs do.

### 6.7 Reader architecture and controls

Mihon has a dedicated reader activity/view model, page loaders for archives, directories, downloads, EPUB and HTTP pages, and separate viewer implementations for paged, continuous/webtoon and navigation modes. Its reader UI separates content from overlays and bars. The top bar exposes issue/series title, bookmark and optional external actions; the bottom bar exposes reading mode, orientation, crop and settings. Navigation overlays support page navigation/slider and optional auto-scroll. Reader preferences cover display, reading, controls, spread handling, image scale, color filters, volume key behavior, page transitions and e-ink settings.

Useful references:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/ReaderActivity.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/PageLoader.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader/ArchivePageLoader.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/viewer/Viewer.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/reader/appbars/ReaderAppBars.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/presentation/reader/settings/GeneralSettingsPage.kt
- https://mihon.app/docs/guides/reader-settings

**Western-comics adaptation:** default to left-to-right and implement real double-page spreads, first-page/cover offset, landscape spread handling and wide-page splitting. Do not inherit Mihon's default right-to-left manga setting.

### 6.8 Themes and Komikku-specific ideas

Komikku's unique features worth considering include:

- Auto theme color derived from the current series cover.
- Custom theme palettes and additional built-in palettes.
- Panorama/wide-cover support in the detail header.
- Related title/suggestion rows.
- Feed and saved-search organization.
- Long-press and bulk actions across more views.
- Source/language indicators in more places.
- Grouped updates and progress banners.
- Source repository enable/disable and search/filter UX.
- Page preview grids.
- More granular reader zoom and webtoon controls.

Komikku files worth reviewing when implementing an equivalent feature:
- https://github.com/komikku-app/komikku/blob/master/AGENTS.md
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/tachiyomi/ui/browse/BrowseTab.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/browse/FeedScreen.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/theme/TachiyomiTheme.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/manga/components/MangaInfoHeader.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/manga/components/RelatedMangasRow.kt
- https://github.com/komikku-app/komikku/blob/master/app/src/main/java/eu/kanade/presentation/manga/components/PagePreviews.kt
- https://github.com/komikku-app/komikku/blob/master/CHANGELOG.md

### 6.9 What to reproduce vs what not to copy

Reproduce interaction behavior, information hierarchy, configurable density, reader controls, error/loading/empty states and source-management flows.

Do not copy Mihon/Komikku logos, names, artwork, brand identity or proprietary visual assets. Do not copy large code blocks without complying with upstream Apache-2.0 terms and preserving required copyright/license notices. Design a distinct comic-focused visual identity while retaining familiar interaction patterns.

## 7. Established comic applications and lessons

Study these products as specialist references. They are not templates to copy wholesale.

| Product | Primary strength | Lessons to adopt | Do not inherit |
|---|---|---|---|
| Mihon | Library, source ecosystem, configurable reader | Top-level navigation, categories, source management, reader modes, backup philosophy | Manga-only defaults; R-L reading default; chapter-first model |
| Komikku | Richer Mihon fork UX | Feed, related entries, cover theme, customizable palettes, bulk actions | Every fork-specific feature without product need |
| Panels | Polished digital comic reader and OPDS/cloud integration | Fast reader, import, personal file access, OPDS, sync and refined controls | iOS-only assumptions or its branding |
| YACReader | Desktop/mobile/server ecosystem | Continue reading, reading lists, labels, ratings, search, metadata, ComicInfo, file watching, progress sync | Requiring a server for basic reading |
| ComicScreen | Android file/archive reader | Broad file formats, SMB/FTP/network files, page preview, bookmarks, dual/single-page modes, automatic page sort and margin crop | File-manager-only product scope |
| Perfect Viewer | Android image/comic viewer | Bookmarks, favorites, cache next/previous page, zoom/pan, crop, hardware controls and archive browsing | Basic bookshelf as the full library system |
| ComicRack (current documentation/product) | Library/catalog management | Series grouping, smart lists, reading lists, read percentage, metadata matching, `ComicInfo.xml`, missing-file/metadata maintenance | Desktop sidebar density on phone |
| League of Comic Geeks | Comic catalog, pull list and issue tracking | Upcoming releases, pull lists, owned/wanted states, series/issue pages, community reading lists | No assumption that its private backend is an available API |
| CLZ Comics | Personal collection inventory | Barcode/title search, variants, creator data, purchase/grade/box fields, custom fields and cloud backup | Overfocus on physical inventory rather than digital reading |
| Komga | Self-hosted file library/API/OPDS | File scanning, collections, reading lists, ComicInfo parsing, REST/OPDS interoperability | Server requirement as a prerequisite |
| Kavita | Self-hosted multi-format reading server | Smart filters, collections, reading lists, OPDS, rich reader and user management | Server-first scope |

Research links:
- Panels: https://www.panels.app/ and https://apps.apple.com/us/app/panels-comic-reader/id1236567663
- YACReader: https://yacreader.com/features
- ComicScreen: https://play.google.com/store/apps/details?id=com.viewer.comicscreen
- Perfect Viewer: https://play.google.com/store/apps/details?id=com.rookiestudio.perfectviewer
- ComicRack documentation: https://www.comicrack.app/docs/
- ComicRack library guide: https://www.comicrack.app/docs/library/
- ComicRack reading guide: https://www.comicrack.app/docs/reading/
- League of Comic Geeks: https://leagueofcomicgeeks.com/
- CLZ Comics: https://clz.com/comics/mobile
- Komga: https://komga.org/ and https://github.com/gotson/komga
- Kavita: https://www.kavitareader.com/ and https://github.com/Kareadita/Kavita

**Current ComicRack clarification:** At the December 12, 2026 research snapshot, `comicrack.app` describes a new macOS 14+ beta product, not a newly maintained Android app. Its current docs are still useful for library behavior: it imports older ComicRack databases; uses a separate library database; supports watched folders, smart lists and manual reading lists; exposes maintenance views for Missing Metadata, Unidentified and Missing Files; reads ComicInfo.xml; and tracks reading percentage/page position separately from the comic archive. Its reader documentation describes single/two-page, automatic spreads, continuous scrolling, RTL, fit modes, bookmarks and a 95% read threshold. Treat these as UX references, not platform/API dependencies. Links: https://www.comicrack.app/ , https://www.comicrack.app/docs/library/ , https://www.comicrack.app/docs/reading/ , https://www.comicrack.app/docs/getting-started/ .

### 7.1 Product lessons from established apps

- A strong library is not just a folder picker. It needs continue-reading, recent, unread, series grouping, search, smart filters, reading lists, ratings and missing-metadata maintenance.
- Reading progress belongs to a personal library/tracker record, not inside the original comic file unless the user explicitly exports metadata. ComicRack's current macOS beta makes this separation explicit and also lets users import an existing ComicRack for Windows database.
- `ComicInfo.xml` should be read on import and optionally written back only with clear user consent. Preserve hand-edited metadata from being overwritten by automatic parsing or catalog enrichment.
- Series and issue pages should support both catalog browsing and personal collection data.
- Search needs structured fields and filters, not title-only substring matching. Smart lists are valuable because they recompute from rules as the library changes.
- Keep file storage under the user's control; remote services should be optional. Watched folders and background scans are a useful P2 feature, but start with explicit import and controlled rescan.
- Reader modes should remember per-series overrides as well as global defaults.
- Add maintenance views over time: Missing Metadata, Unidentified Items, Missing Files, New Files and Duplicate Candidates. Do not silently discard unlinked comics just because they cannot be matched to GCD/Metron.
- Separate manual Reading Lists from dynamic Smart Lists. A reading list has user-defined order; a smart list is a saved rule/query whose results update as metadata and tracker state changes.
- A library database backup is not a backup of the comic archives themselves. Communicate this clearly and offer separate file backup advice; do not silently package all comics into a `.comicvault` backup.

## 8. Research conclusions and selected technology decisions

| Area | Decision | Reason |
|---|---|---|
| Main UI reference | Mihon first, Komikku second | Mihon has the cleanest baseline; Komikku adds useful polish |
| Reader reference | Panels, YACReader, ComicScreen, Perfect Viewer | Better Western-comic reader patterns and file handling |
| Library metadata reference | ComicRack, CLZ, League, Metron, GCD | Rich series/issue/variant structures |
| Android source extensions | Kotlin APK source runtime behind Flutter platform bridge | Closest match to how Mihon actually works and supports existing source extension concepts |
| Portable sources | OPDS 1.2/2.0 plus declarative HTTP manifests | Works outside Android extension APK support |
| Local database | Drift + SQLite | Relational comic model, migrations, reactive queries and isolates |
| State management | Riverpod | Testable reactive screen state and repository injection |
| Navigation | go_router with stateful shell | Nested routes and persistent five-tab shell |
| Backend | Supabase/PostgreSQL as optional service | Auth, RLS and relational sync without requiring an always-on app server |
| File reading | CBZ first, PDF next, CBR after validation | ZIP is simplest; RAR native dependency and licensing/testing require care |
| Metadata | ComicInfo.xml + local match + GCD/Metron optional adapters | Provider-neutral metadata and issue matching |
| Distribution | GitHub Releases APK | Matches the intended unofficial/open-source distribution model |

---

# PART III — INFORMATION ARCHITECTURE AND UI SPECIFICATION

## 9. Global application navigation

Use a persistent five-destination shell:

1. **Library** — personal series/issues and categories.
2. **Updates** — newly available issues for followed series, source updates and recent additions.
3. **History** — recently read issues and reading sessions.
4. **Browse** — catalog discovery, source browsing, feeds and repositories.
5. **More** — downloads, stats, backup/sync, settings and about.

### 9.1 Adaptive navigation

- Compact width `< 600 logical px`: bottom navigation bar with icons and optional labels (default labels visible).
- Medium width `600–839`: navigation rail; main content uses remaining width.
- Expanded width `>= 840`: navigation rail plus centered content or secondary pane where useful.
- Reader is full-screen and hides the main shell.
- Use `LayoutBuilder`/`MediaQuery` and platform-safe insets. Do not branch on device model names.
- Preserve navigation stacks and selected tab state when switching tabs.

### 9.2 Route map

Recommended route names (adapt implementation syntax to go_router):

```text
/
/library
/library/category/:categoryId
/series/:seriesId
/issue/:issueId
/updates
/history
/browse
/browse/discover
/browse/publishers
/browse/publishers/:publisherId
/browse/creators/:creatorId
/browse/characters/:characterId
/browse/arcs/:arcId
/browse/sources
/browse/sources/:sourceId
/browse/sources/:sourceId/series/:externalSeriesId
/browse/search?q=...
/browse/feed
/browse/repositories
/browse/extensions/:extensionId
/downloads
/reading-lists
/reading-lists/:listId
/stats
/settings
/settings/reader
/settings/library
/settings/sources
/settings/appearance
/settings/sync
/settings/backup
/reader/:issueId
```

`/reader/:issueId` must support deep links from series details, issue details, history, updates, reading lists and notification actions. Preserve the previous screen on reader exit.

## 10. Screen-by-screen requirements

### 10.1 First-run onboarding

Screens/steps:

1. Welcome: explain local files, source repositories and personal tracking in plain language.
2. Choose initial action: `Import comics`, `Add a source`, or `Explore sample library`. Do not force an account.
3. Optional local folder selection using SAF. Explain persistent access if the user selects a folder.
4. Optional source repository explanation and trust warning. Do not preselect an unofficial repository.
5. Theme selection: follow system, light, dark, AMOLED; choose default accent.
6. Optional account/cloud setup; explicitly state that sync is optional and comic files are not uploaded by default.

Do not ask for broad storage permission at startup. Request only relevant file access through Android's picker when the user chooses an import action.

### 10.2 Library screen

**Toolbar**

- Current category title and optional count.
- Search action that expands into an inline search field.
- Filter action; active filters visually indicate state.
- Sort/display action.
- Overflow menu with update/sync/import actions appropriate to current screen.
- On selection, replace the standard toolbar with selected count and select-all/invert/clear actions.

**Category strip**

- Scrollable category tabs beneath toolbar.
- Default categories: `Reading`, `Planned`, `Completed`, `On Hold`, `Dropped`, `All` (implementation may include `All` as default tab and make other categories user-managed).
- User-created categories with counts.
- Swipe horizontally between categories; tab and pager selection stay synchronized.
- Category order can be rearranged.

**Display modes**

- Compact grid: portrait cover with title overlay at bottom. Best for dense browsing.
- Cover-only grid: art-first, no title, with readable badges/actions.
- Comfortable grid: cover then title/subtitle below, with more vertical space.
- List: cover thumbnail, title, publisher/run, issue/read counts, progress, last activity and quick action.

**Cover card**

- Use a comic portrait ratio around 2:3; preserve original crop and avoid stretching.
- Rounded corners consistent with theme; no giant opaque card container around every cover.
- Optional lower gradient for text readability.
- Top-left badges: unread/new issues or overall issue count as relevant.
- Top-right badges: source/local/owned/downloaded status only where useful.
- Bottom-right quick action: Continue reading / Read next when applicable.
- Selection overlays and long-press behavior.
- Show placeholder skeleton and retry affordance for missing cover.
- Cover images should prefer user's actual local cover, then approved catalogue cover, then placeholder.

**Library operations**

- Tap card: open series detail.
- Long-press: enter selection mode.
- Additional taps: select/deselect.
- Optional range selection on drag/long-press for long lists.
- Bulk actions: change category, mark all issues read/unread, add/remove from reading list, download available issues, remove from library, select all/invert.
- Pull to refresh: only triggers relevant source/update work; show proper in-progress feedback.
- Continue reading: opens exact issue/page progress if valid; if file missing, offer source download/import resolution rather than silently resetting progress.

**Empty states**

- Empty library: buttons for Import and Browse sources.
- Empty category: explain that category has no items and offer category management.
- Search no result: offer global source/catalogue search.
- Filter no result: offer clear filters.

### 10.3 Library filter/sort/display sheet

Use a Mihon-like tabbed modal/sheet with `Filter`, `Sort`, `Display` sections.

Filters (P0/P1):
- Reading status: planned, reading, completed, on hold, dropped.
- Issue progress: unread, in progress, read.
- Downloaded/local availability.
- Owned/wanted/borrowed/sold.
- Publisher/imprint.
- Source/provider.
- Format (CBZ/CBR/PDF/etc.).
- Tracking provider linked/unlinked.
- New issues available.
- Custom tags.

Support tri-state filters where useful: include / exclude / disabled. Make active filter count visible and provide `Clear all`.

Sort options:
- Title A-Z/Z-A.
- Publisher.
- Date added newest/oldest.
- Last read.
- Last updated/new issues.
- Unread issue count.
- Read progress.
- Publication/cover date.
- Release/store date.
- Personal rating.
- Random.
- Manual/custom order for custom lists.

Display options:
- Compact grid / cover-only grid / comfortable grid / list.
- Column count by portrait/landscape or automatic.
- Show/hide titles and secondary labels.
- Show/hide progress and badges.
- Cover size/density.
- Group by publisher/series/status when used in appropriate list views.

### 10.4 Series detail screen

**Header area**

- Collapsing/sliver header with cover, optional backdrop derived from cover, subtle blur/gradient and title.
- Publisher and imprint chips.
- Run years, volume/series number, status (ongoing/ended/hiatus/unknown), issue count when known.
- Local/custom cover can override catalogue art.
- In Komikku-inspired style, optional panorama cover and optional auto accent derived from cover. Both are user preferences, not forced behavior.

**Action row**

- Add/remove from Library.
- Start reading / Continue / Read next.
- Track / manage progress.
- Open source details if the series is source-provided.
- Download/select issues where provider supports it.
- Overflow: edit metadata, merge duplicate series records, change cover, share link, add to list, hide, report source issue.

**Metadata sections**

- Description/synopsis with expand/collapse.
- Publisher, imprint, format/type, publication dates, volume/run identifiers.
- Creators with roles; tapping a creator opens creator screen/search.
- Characters, teams, genres/tags.
- Related series and reading arcs.
- External IDs and metadata provenance in an optional info sheet.

**Progress summary**

- Total known issues; read, in-progress, unread and missing-file counts.
- Series-level personal status.
- Current/next unread issue.
- Progress bar.
- Last-read date and personal score.

**Issue list**

- Default chronological order with correct issue sort semantics (not simple lexicographic string sort).
- Show issue number, title, cover/thumbnail, release date, variant label, local/download state, reading state, page progress and ownership state as compact secondary data.
- Filters: unread, read, in progress, owned, downloaded, variants, annuals/specials, available in sources.
- Sort: chronological, publication date, release date, number, title, custom.
- Group by volume, arc, annuals/specials or edition when applicable.
- Tap issue row: issue detail or open directly based on user preference.
- Long-press: issue selection and bulk actions.

### 10.5 Issue detail screen

Must distinguish one issue from a whole series and from a collected edition.

Show:
- Main cover and available variant covers where data exists.
- Series/run title and canonical issue number.
- Variant description/edition label.
- Cover date and store/release date as separate fields.
- Publisher/imprint and format.
- Credits with roles.
- Summary/solicit text.
- Characters/teams/story arc.
- Local files and connected source availability.
- Reading status, page progress, reread count, rating, notes and ownership state.
- Read, Continue, Download/Import, Mark Read, Add to List actions.
- Previous/next issue.

Never assume `Issue #1` uniquely identifies an item. Use series-run ID plus issue/variant identifiers and provider IDs. For reprints, variants and editions, keep separate records or edition relationships as appropriate.

### 10.6 Updates screen

Updates is the user's work queue for followed series:

- Newly discovered issues from sources/providers.
- Recently added local files matched to series.
- Issues with metadata changes where useful.
- Group by series/date/source.
- Filter by publisher, source, category, downloaded, unread.
- Mark reviewed, add to library, download, open issue/series.
- Pull-to-refresh with source-by-source progress and failure states.
- Update frequency per source/series; rate limit requests and avoid aggressive polling.
- Display last checked time and the source that reported the update.

Do not confuse an update check with reading activity. History is reading activity; Updates is availability/new-content activity.

### 10.7 History screen

- Recently opened/read issues with issue and series context.
- Last page/spread and progress.
- Last read timestamp and reading session duration where available.
- Continue reading action.
- Search/filter by series, publisher, read date and completed/in-progress.
- Clear history with confirmation; clearing history must not silently reset issue progress unless the user explicitly chooses it.
- Reread history should support multiple read sessions for one issue.

### 10.8 Browse destination

Sub-destinations/tabs:

1. Discover
2. Sources
3. Feed
4. Extensions / Repositories

On phones, use horizontally scrollable tabs or nested navigation with an obvious active state; on wide screens, use a side rail or secondary pane.

**Discover**
- Global catalog search.
- Browse publishers and imprints.
- Browse creators and roles.
- Browse characters and teams.
- Browse story arcs/events and reading orders.
- Browse recently added/recommended metadata only when a provider supports it.
- Filter by publisher, date, status, genre and format.
- Clearly label metadata provider and freshness; metadata may be incomplete.

**Sources**
- Source list with icon/name/language/repository/source version and enabled/pinned state.
- Pin/reorder sources.
- Filter by language, source name, category and enabled/disabled.
- Source details/settings and login state.
- Source-specific browse screen with Popular, Latest, Search and source-defined filters. Only show tabs the source actually supports.
- Search results use source name, source icon, metadata and result state.
- Global search fans out to enabled sources with bounded concurrency, cancellation and per-source error reporting.
- Source-specific saved searches can be placed in Feed.

**Feed (Komikku-inspired)**
- User-created saved searches across one or more sources.
- Optional source latest/popular feeds.
- Reorder feeds, enable/disable, refresh individual/all feeds.
- Show result rows with source identity and comic cards.
- Long-press feed/result to edit/remove/add-to-library.
- Backup/restore feed configuration.
- Feed refresh should not block navigation; show a progress banner.

**Extensions / Repositories**
- Tabs/filters: Installed, Available, Updates, Repositories.
- Add repository by raw index URL or recognized `mihon://add-repo?url=...`/`tachiyomi://add-repo?url=...` URL form.
- Show repository URL, display name, signing key fingerprint, last check, count and trust status.
- New repository requires explicit trust confirmation of signing identity; never auto-trust all repositories.
- List extension package, version, API/extension-library version, language, content warning and source list.
- Install/update/uninstall/disable extension with progress and error reason.
- Separate unsupported API, signature mismatch, untrusted, incompatible, malformed, install failure and load failure states.
- Allow repository remove/disable without deleting locally owned comics or tracking data.

### 10.9 Downloads screen

- Queue, Active, Completed, Failed tabs.
- Per-issue and per-series batch progress.
- Pause/resume/cancel/retry.
- Destination and available storage indicator.
- Concurrency per source/host, with sensible defaults (e.g. 2 active downloads per host, configurable).
- Download only on Wi-Fi / charging preferences.
- User agent, referer and required source headers supplied by provider adapter; never hard-code site credentials.
- Retry with backoff for transient network errors; do not retry permanent 401/403/404 indefinitely.
- File checksum/size verification when source provides it.
- On completion, register file and match issue; do not duplicate records if already imported.
- Background downloads on Android require explicit foreground notification behavior for long-running tasks. WorkManager is for deferrable work, not a guarantee of exact scheduling.

### 10.10 Reading lists and events

Support two distinct list types:

- **Reading list:** ordered list of issues chosen by a provider or the user. Supports custom order and progress.
- **Story arc/event:** metadata entity describing a crossover/storyline with related issues, roles and order.

A list item should store a role such as `prologue`, `main`, `tie_in`, `epilogue`, `optional`, `one_shot`, `annual`, or `unknown`; use provider values where available and map unknown values safely.

User actions:
- Follow/save event.
- Add whole list to personal library.
- Add selected issues only.
- Reorder custom list.
- Read from beginning / first unread.
- Hide optional tie-ins or show all.
- Mark issue read without leaving event screen.
- Display overall completion and next unread issue.

### 10.11 Stats/profile screen

Personal statistics:
- Issues completed this week/month/year/all time.
- Series started/completed/on hold/dropped.
- Rereads and reread count.
- Estimated reading time only if measured; do not invent it from page counts.
- Favorite publishers/imprints.
- Most-read writers/artists/creators by issue credits.
- Ratings distribution and top-rated issues/series.
- Events/reading lists completed.
- Physical/digital issue ownership counts where tracked.
- Year-in-review summary as a later feature.

Profile is private by default. Public sharing/community profiles are out of scope for MVP and require a separate privacy design.

### 10.12 More screen

Use a clean Mihon-style list of sections:
- Downloads
- Reading lists
- Statistics
- Sources/extension settings shortcut
- Appearance
- Reader settings
- Library settings
- Tracking and integrations
- Backup and restore
- Cloud synchronization/account
- Data and storage
- Notifications/update schedule
- About, licenses, changelog and diagnostics

### 10.13 Settings pages

**Appearance**
- Follow system / Light / Dark / AMOLED.
- Accent/palette selector (multiple curated palettes).
- Optional cover-derived accent for detail/reader pages.
- Optional cover backdrop/panorama header.
- Bottom navigation label visibility.
- Animation reduction toggle.
- Dynamic type/text size support.

**Library**
- Default display mode.
- Column count auto/manual by orientation.
- Default category and category tab visibility.
- Badge visibility.
- Continue-reading action placement.
- Sort defaults per category.
- Search/filter behavior.

**Reader**
- Default reading mode: Page, Double-page spread, Continuous vertical.
- Default reading direction: Left-to-right (Western comics), Right-to-left, or per-series.
- Spread pairing and first-page offset.
- Split wide pages / rotate wide pages.
- Scale: Fit screen, Fit width, Fit height, Original, Smart fit.
- Zoom/pan and double-tap zoom.
- Background: Black, dark gray, gray, white, automatic.
- Crop borders/margins.
- Page turn animation.
- Tap zones and inverted tap zones.
- Volume-key navigation (optional, disabled by default).
- Page slider/thumbnail preview.
- Keep screen on.
- Fullscreen/edge-to-edge/cutout policy.
- Auto-scroll optional.
- Page preload and cache settings with safe bounds.
- Reader brightness/color filters/grayscale/inverted colors.
- Remember mode/fit/scale per series.

**Sources**
- Manage repositories.
- Installed/available extension behavior.
- Content warning display and filter preferences.
- Default language filters.
- Source timeout and concurrency.
- Source cache expiry.
- Per-source user agent, settings and authentication.
- Disable source without deleting source metadata.

**Backup/data**
- Manual backup/export.
- Restore/import with conflict preview.
- Automatic backup schedule.
- Cloud sync enable/disable and last sync.
- Cache clear actions separated from library deletion.
- Storage report.
- Export personal reading data as JSON/CSV where practical.

---

## 11. Visual design system

The application should be recognizable to Mihon/Komikku users while having its own comic identity.

### 11.1 General style

- Material 3 foundation with dark-first quality; do not force permanent dark mode.
- Low-chrome surfaces, restrained dividers, compact toolbar actions and artwork-led cards.
- Avoid excessive rounded cards around every control. Use grouped surfaces/sheets where information is related.
- Keep dense browsing information legible; use captions/secondary labels instead of oversized titles.
- Use consistent icon language (Material Symbols or another single icon family). Do not mix arbitrary icon packs.
- Use comic cover artwork as the primary visual anchor, not decorative background gradients everywhere.

### 11.2 Suggested layout tokens

All values are logical pixels/dp and should be tokens rather than scattered literals:

```text
space-1 = 4
space-2 = 8
space-3 = 12
space-4 = 16
space-5 = 20
space-6 = 24
space-8 = 32
space-10 = 40
space-12 = 48

compact-app-bar-height = 56
bottom-navigation-height = 80 (respect safe area)
minimum-touch-target = 48
cover-aspect-ratio = 2 / 3
small-cover-radius = 6–8
content-horizontal-padding = 12–16
max-reading-content-width = 1000–1200 (adapt to actual layout)
```

These are starting tokens, not permission to hard-code dimensions without considering device size or system insets.

### 11.3 Library grid behavior

Suggested automatic column policy (user override available):

- Width < 360: 2 columns.
- Width 360–599: 3 columns by default; allow 2–4.
- Width 600–839: 4–5 columns.
- Width >= 840: 5–7 columns, depending on max card width.

Use `SliverGridDelegateWithFixedCrossAxisCount` equivalent/adaptive delegate and `LayoutBuilder`. Determine actual columns from available width and preferred cover width; avoid fixed phone assumptions. Use lazy slivers and stable keys.

### 11.4 Typography

- Use Material 3 typography scale.
- App-bar title: titleLarge/titleMedium depending density.
- Cover title: labelMedium or titleSmall with contrast overlay.
- Secondary publisher/date: bodySmall/labelSmall.
- Progress and issue counts must use tabular figures if possible.
- Respect system font scaling and accessibility settings.

### 11.5 Motion

- Short UI transitions: roughly 150–220 ms.
- Reader page transitions independently configurable (none, slide, fade, subtle page turn).
- Do not animate expensive full-resolution page image transforms without profiling.
- Provide reduced motion preference and avoid parallax effects that cause nausea.

### 11.6 Accessibility

- Minimum 48x48 touch target for primary controls.
- Semantic descriptions for covers: series, issue and state.
- Don't communicate read/unread only by color.
- Ensure text contrast for cover overlays.
- Keyboard support for desktop/tablet physical keyboard if later enabled.
- TalkBack labels for reader controls, progress slider and page navigation.

---

# Part IV — Reader, files, sources and domain behavior

## 12. Reader engine: formats, import and page delivery

### 12.1 Supported formats and platform plan

The reader must use a common page-document abstraction. UI code must not know whether a page comes from ZIP, RAR, PDF, a folder, an HTTP endpoint or an OPDS acquisition link.

| Format | Reader strategy | Release priority | Notes |
|---|---|---:|---|
| CBZ | ZIP archive page provider | P0 | First fully supported format |
| ZIP image archive | Same provider as CBZ | P0 | Do not require `.cbz` extension |
| Image folder | Directory page provider | P0 | Local folder permission must persist |
| PDF | PDF renderer adapter | P1 | Preserve page index and progress |
| CBR | RAR archive provider | P1 | Validate RAR4/RAR5, passwords, split archives |
| CB7 / 7z | 7-Zip archive provider | P2 | Validate native/library license and memory use |
| Image-based EPUB | EPUB package adapter | P2 | Not a reflowable text-book reader requirement |
| Remote image pages | HTTP page provider | P1 | Source supplies URLs and per-request headers |
| Remote downloadable archive | Download-then-archive provider | P1 | Resume/cancel/verify download |

The app should be Android-first. Other Flutter platforms may follow, but archive and extension APIs must define capabilities rather than falsely promise identical support everywhere. Maintain a capability matrix for Android, iOS, Windows, macOS, Linux and web. Web is not a P0 target: large local archives, native APK extensions and browser persistence have materially different constraints.

### 12.2 Page document contract

Define a `ComicDocument` abstraction with at least:

- `documentId`, `sourceKind`, `displayName`, `pageCount` (may be unknown until enumeration completes), `format`, `metadata`, `capabilities`.
- `getPageDescriptor(index)` returning a stable page ID, page number, dimensions when known, image type, double-page marker and optional ComicInfo page role.
- `loadPage(index, targetDecodeSize)` returning a decoded image handle or a cache key/byte source; use explicit disposal/release semantics if native resources exist.
- `loadThumbnail(index, size)` at low resolution.
- `getPageBytes(index)` only when necessary for save/share/export; don't force every page into memory.
- `close()` to release archive handles, file streams and native renderer resources.

The reader screen must depend on `ComicDocumentRepository` / `ReaderSessionController`, never on a concrete CBZ or PDF implementation.

### 12.3 CBZ/ZIP import pipeline

Implement the following pipeline, with each stage independently testable:

1. Receive a picked file or directory URI. On Android use the Storage Access Framework and persist read access where available; do not assume every provider returns a stable absolute file path.
2. Inspect extension and file signature. Extension alone is not sufficient to determine format.
3. Validate file length and archive central directory before reading entries.
4. Reject path traversal (`../`, absolute paths, drive-letter paths), symbolic links, invalid names and unexpected nested extraction paths.
5. Ignore `__MACOSX/`, `.DS_Store`, `Thumbs.db`, hidden OS metadata, nested folders that contain no page images, and unrelated text files—except ComicInfo metadata.
6. Read ComicInfo.xml safely with external entities/DTD disabled and a bounded input size.
7. Select pages using ComicInfo page order if valid. Otherwise use deterministic natural numeric sorting (`1, 2, 10`, not lexical `1, 10, 2`) with case-insensitive tie-breaks.
8. Identify supported raster formats by bytes/MIME, not just suffix. P0: JPEG, PNG, WebP, GIF first frame and BMP if decoder support is proven. TIFF/AVIF can be later or capability-gated.
9. Build a page index containing entry path, compressed size, uncompressed size, CRC, dimensions if cheaply available, ComicInfo page role and a stable page key.
10. Produce a cover thumbnail and metadata preview, then ask the user to confirm a detected series/issue match when confidence is low.
11. Save the import record and source URI grant; never move or rename the user's file during import unless they explicitly request file organization.
12. On first open, load only the current page and adjacent preload pages. Do not extract the entire archive to disk by default.

Use Dart `archive` for ZIP/CBZ only after confirming its v4 API and streaming/lazy behavior. The package documents ZIP, TAR, compression codecs and lazy/file stream modes; it does not claim RAR support. See https://pub.dev/packages/archive. A stream-oriented archive index is preferred over decoding an entire 500 MB archive into one byte array.

For CBR/RAR, evaluate `rar` package and at least one native alternative. The current `rar` package page documents RAR4/RAR5, encrypted archives and platform-specific native implementations, but this is a candidate, not a guaranteed dependency. Verify current maintenance, license, ABI support, native build compatibility, archive edge cases and device memory before adopting it: https://pub.dev/packages/rar. The app must report an unsupported/corrupt/password-protected archive accurately instead of crashing.

### 12.4 ComicInfo.xml

ComicInfo.xml is an important interoperability format and should be parsed during local import. It is widely used by comic libraries and local archive managers. It describes series/title/issue metadata and per-page attributes. Use the current upstream schema/documentation at https://github.com/anansi-project/comicinfo as the source of truth; do not invent a private incompatible XML schema.

Map, where present:

- Series, Number, Volume, Title, AlternateSeries, AlternateNumber, AlternateCount.
- Summary, Notes, Year, Month, Day, Publisher, Imprint, Genre, Web, LanguageISO.
- Writer, Penciller, Inker, Colorist, Letterer, CoverArtist, Editor, Translator, Characters, Teams, Locations, StoryArc, SeriesGroup.
- AgeRating, Manga / reading direction, BlackAndWhite, Tags, ScanInformation.
- Page entries: Image index, Type, DoublePage, ImageSize, ImageWidth, ImageHeight, ImageResolution, ImageHash, Bookmark.

Rules:
- Parse unknown tags without failing the whole import; preserve them in an optional raw metadata field for forward compatibility.
- The ComicInfo page `Image` index should be validated against archive entry ordering; map carefully, do not blindly assume filenames are already sorted.
- Use `Type=FrontCover` (or the first usable image if absent) as preferred cover. Keep back cover, advertisement, story, deleted and other page types as metadata; do not hide story pages based on a role typo.
- Respect right-to-left/manga indication as a per-file hint, but Western-comic default remains LTR.
- If XML has invalid values, retain valid fields, report a metadata warning and never reject an otherwise readable comic.
- Do not automatically overwrite metadata a user has manually corrected. Track provenance and offer “refresh from file” / “use file metadata” actions.
- Exporting edited ComicInfo.xml is a future feature; never alter original archive bytes in-place. Create a new archive copy only after explicit user request.

### 12.5 Archive and media safety

Treat all archive files as untrusted input. Required defenses:

- Zip Slip/path traversal prevention.
- Maximum archive index entries, filename length and XML size.
- Maximum declared expanded size and per-entry expanded size; detect implausible compression ratios.
- Validate image dimensions before decode; enforce pixel-count and decoded-memory budgets.
- Decode on worker/isolate/native thread, not the UI isolate.
- Cancellation and progress for scanning/importing; no unbounded futures for thousands of files.
- No automatic execution of embedded files or scripts.
- Never trust a page filename's extension as proof of image type.
- Keep temporary extraction/cache paths app-private and clean them on failure/cancel.
- Do not allow a malformed archive to block the rest of a multi-file import batch.

### 12.6 Image caching and memory strategy

Use separate caches:

1. **Cover cache:** persistent thumbnails for library/catalogue cards.
2. **Page thumbnail cache:** small page previews for seekbar, page picker and page grid.
3. **Decoded page cache:** bounded in-memory LRU for current and neighboring pages.
4. **Raw page cache:** optional disk cache for remote pages; size-limited and clearable.
Rules:
- Decode to physical display resolution multiplied by device pixel ratio, with a safe upper cap; never decode a 6000×9000 scan to full size for a 400-pixel thumbnail.
- Preload the next 1–2 pages and previous 1 page by default; make this configurable only after profiling.
- Release evicted decoded images and PDF page handles.
- Avoid keeping the entire series' page data in Riverpod state.
- Do not store base64 image strings in SQLite.
- Cache remote pages with validators (ETag/Last-Modified) where available, but treat source content as mutable and apply sensible TTLs.
- Provide “clear cache” and “cache size” settings.
- Background thumbnail generation must be resumable and throttled.

### 12.7 Import and matching UX

A user may import one comic, many files, or an entire directory. The workflow:

- Pick files/folder.
- Show scan progress and discovered archive count.
- Group files by probable series using ComicInfo.xml first, filename second.
- Display suspicious duplicates and possible variants separately.
- Match each group to internal catalogue series/issues using title, publisher, issue number, volume/run year, barcode/ISBN, and metadata IDs.
- Show match confidence and alternatives; user confirms ambiguous matches.
- Allow “Keep as local unlinked comic” so an import never depends on online metadata availability.
- Detect duplicates by source URI + size/mtime, then stronger file hash when needed. Hash large archives in streaming mode and allow user to skip expensive hash on import.
- Keep local comic entries available when metadata APIs or sources are offline.

## 13. Reading experience and reader controls

### 13.1 Default reader behavior

- Dedicated full-screen immersive reader; system bars hidden according to safe-area/device behavior.
- Default page order: left-to-right for Western comics.
- Reader controls auto-hide after a configurable inactivity period and reappear on tap.
- Center tap toggles controls; left/right zones navigate page according to reading direction; long-press actions are configurable.
- Back returns to previous screen and persists progress before disposing the document.
- Show unobtrusive page indicator (`12 / 24`) and optional slim scrubber.
- Next/previous issue navigation should respect the user's selected series order or active reading list, not simply file alphabetic name.

### 13.2 Page layout modes

P0:
- Single page / paged mode.
- Continuous vertical mode.
- Fit screen, fit width, fit height, original size / smart fit.
- Landscape two-page spread mode.
- LTR/RTL direction setting.

P1:
- Automatic spread detection from actual image dimensions and ComicInfo `DoublePage` hints.
- Split double-page spreads into two pages; support both split direction and first/second half ordering.
- Crop margins, manual trim and optional auto-trim with preview.
- Rotation (0/90/180/270) per page or session.
- Per-series reader overrides.
- Adjacent issue transitions and quick chapter/issue selector.

P2:
- Guided panel view / smart panel detection.
- Magnifier.
- Advanced color filters (brightness, contrast, gamma, saturation, grayscale, invert) and reading filters.
- Upscaling/shader filters only after native performance tests.

### 13.3 Double-page logic

Do not blindly pair pages `(0,1), (2,3)` in every situation. The algorithm should account for:
- First page cover is usually shown alone, then pair pages 2–3, 4–5, etc. depending on selected convention.
- A page marked DoublePage may need to stand alone or be split into two logical display panels.
- A physically wide image should be treated as a spread based on aspect-ratio threshold and user override.
- Landscape pages may not be intended as spreads; expose a policy (Never / Always / Wide pages / ComicInfo only).
- Preserve stable original page index so bookmarks and reading progress remain valid after changing layout mode.
- RTL changes visual arrangement and navigation order, not underlying archive page index.
- Manual odd/even pairing override must be available if auto pairing is wrong.

### 13.4 Navigation and gestures

- Horizontal swipe/page turn, vertical scroll in continuous mode.
- Configurable tap zones: left/right, edge thirds, L-shaped or simple.
- Pinch-to-zoom and double-tap to zoom/reset.
- Pan while zoomed; when at image edge, gesture handoff must not accidentally change page.
- Scrubber slider with current/total page; drag preview thumbnail where available.
- Page picker grid with page numbers and bookmarks.
- Keyboard arrows, PageUp/PageDown, Space and Escape on desktop/tablet.
- Optional volume-button navigation on Android, off by default or clearly configurable.
- Optional auto-scroll with speed control; not a P0 requirement.
- Haptic feedback only for deliberate actions, with setting to disable.

### 13.5 Reader overlays and quick actions

Top bar:
- Back.
- Series / issue title (truncate gracefully).
- Bookmark page toggle.
- More actions: open source page when applicable, save/share current page, issue details.

Bottom bar:
- Page progress slider and page count.
- Previous/next issue controls when available.
- Reading mode, orientation and reader settings shortcuts.

Page context actions:
- Bookmark / remove bookmark.
- Copy/save page image (only if the user has access to the source content and platform permits it).
- Share page as image only on explicit user action; do not share hidden files or credentials.
- Add personal note (P1).

### 13.6 Reading progress rules

Store both:
- `currentPageIndex` (zero-based internally).
- `progressFraction` / last position (optional for continuous scroll).
- `isRead`/issue status and timestamps separately.

Progress update:
- Debounce page position writes (e.g. 300–800 ms) and flush on app pause, route exit and document close.
- Do not mark the issue Read merely because it was opened.
- Default auto-complete only after the user reaches the final page or crosses a configurable completion threshold; provide explicit “Mark as read” and “Mark unread”.
- When the user marks an issue read manually, store an event and set completion timestamp; a stale device's old page position must not revert completion.
- Rereading an already-read issue should create a new read session without removing its completed state unless the user explicitly resets it.
- “Skip already read” / “skip unavailable” is configurable and must not skip accidentally after a sync conflict.

### 13.7 Reader quality acceptance criteria

- Page navigation must never cause a blank screen while a valid cached/adjacent page is available.
- The first visible page should display before the full archive thumbnail scan finishes when the index permits this.
- Scanning and rendering must not freeze Flutter UI isolate.
- Reader progress survives app force-close after the latest durable write window.
- Landscape spread, cover-first mode, RTL, split-spread and fit modes have golden/integration tests.
- Test corrupt archive, missing page, encrypted archive, huge image, invalid image extension, source timeout and network disconnect.

## 14. Comic source system: Mihon-inspired but cross-platform-aware

### 14.1 What Mihon actually does

Do not describe Mihon extensions as simple endpoint JSON files. The inspected Mihon code establishes the following facts:

- `source-api` defines a `Source` interface with unique source ID/name/language, popular/latest/search operations, metadata/chapter update operations and page-list acquisition. `SourceFactory` allows one extension class to create multiple sources.
- Extension packages are Android APKs. `ExtensionLoader` inspects package metadata and the `tachiyomi.extension` required feature, extension library version, source-class metadata and factory metadata.
- Extension implementations are loaded into the app process with a class loader.
- Extension packages must be signed; signatures are compared with trusted extension-store signing keys. If an installed extension's signature is not trusted, Mihon can show an explicit trust flow.
- Mihon may install shared APK packages or privately store extension APKs in the app data directory. It manages available/installed/not-loaded states, update and uninstall flows.
- Loaded extension sources are registered with `AndroidSourceManager`, which exposes them as a changing source list. Stub-source records keep stable source identity when an extension disappears.
- The extension manager isolates failures per extension so a malformed plugin does not stop all others from loading.
- Extension API/library version compatibility is checked before source classes are used.

Reference code:
- https://github.com/mihonapp/mihon/tree/main/source-api/src/main/kotlin/eu/kanade/tachiyomi/source
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/ExtensionManager.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionInstaller.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/source/AndroidSourceManager.kt

Important security fact: a loaded extension runs in the host app's process and has access to privileges exposed to it. Signature verification authenticates who signed a package; it does not prove the code is benign. Do not claim APK extensions are sandboxed. Mihon's extension trust warning is an explicit product decision.

### 14.2 Source categories

Support these provider types behind one `ComicSource` domain interface:

1. **LocalSource** — files/folders selected by the user; always built in and available offline.
2. **OPDSSource** — OPDS 1.2 feed first; OPDS 2.0 and optional OPDS-PS capabilities later.
3. **DeclarativeHttpSource** — JSON manifest describes search/list/details/issue/content endpoints, headers, pagination, field mappings and auth flows. No arbitrary Dart bytecode.
4. **NativeAndroidExtensionSource** — Android-only APK extension runtime compatible with our published source ABI; optional compatibility adapter for Mihon-like source packages if technically/legal feasible.
5. **RemoteLibrarySource** — user-configured Komga/Kavita or other OPDS/API server.
6. **MetadataProvider** — catalogue APIs (GCD, Metron, Open Library). This is not necessarily a content provider.

Metadata providers and content providers are separate. A metadata source can describe an issue without having access to comic pages; a content source can provide a page/archive without trustworthy issue metadata.

### 14.3 Source capability contract

Each source advertises capabilities rather than having UI infer capabilities from source type:

- Search series.
- Popular/trending series.
- Latest additions/issues.
- Browse categories/genres/publishers.
- Fetch series details.
- Fetch issue list.
- Fetch issue metadata.
- Acquire/download archive.
- Provide per-page HTTP URLs.
- Resolve shared/direct URL.
- Authentication required.
- Source settings.
- Pagination style.
- Supports external cover URL.
- Supports issue update/release checks.
- Supports offline caching.

Suggested domain DTOs:

```dart
class SourceDescriptor {
  final String id;                 // Stable, namespaced ID
  final String name;
  final String version;
  final String languageTag;        // BCP 47, e.g. en, en-US, mul, und
  final Uri? baseUri;
  final Set<SourceCapability> capabilities;
  final SourceTrustLevel trustLevel;
  final String? repositoryId;
}

class SourceSeriesResult {
  final String sourceId;
  final String sourceSeriesId;
  final String title;
  final Uri? coverUri;
  final String? description;
  final String? publisher;
  final String? yearRange;
  final Map<String, Object?> attributes;
}

class SourceIssueResult {
  final String sourceId;
  final String sourceIssueId;
  final String? seriesSourceId;
  final String issueNumber;        // Preserve source's exact display value
  final String? title;
  final DateTime? coverDate;
  final Uri? acquisitionUri;
  final Map<String, Object?> attributes;
}

abstract interface class ComicSource {
  SourceDescriptor get descriptor;
  Future<SourcePage<SourceSeriesResult>> searchSeries(SourceQuery query);
  Future<SourceSeriesResult> getSeries(String sourceSeriesId);
  Future<SourcePage<SourceIssueResult>> getIssues(String sourceSeriesId, SourcePageRequest page);
  Future<SourceContentDescriptor> getIssueContent(String sourceIssueId);
  Future<SourceResolvedResource> resolve(Uri uri);
  Future<void> dispose();
}
```

The types above are illustrative contract shapes; refine them into immutable generated models and typed result/error classes before implementation. Do not let UI depend on raw `Map<String, dynamic>` payloads.

### 14.4 Android APK extension model

The user explicitly wants a Mihon-like third-party repository/source ecosystem. Do not design that away. The recommended implementation is Android-first native APK extensions connected to Flutter through a stable bridge.

Architecture:

```text
Flutter UI / Riverpod
       │ Pigeon or MethodChannel + EventChannel
       ▼
Native Android SourceBridge (Kotlin)
       │
       ├── ExtensionRepositoryManager
       ├── ExtensionIndexParser
       ├── APKDownloader / Installer
       ├── SignatureVerifier / TrustStore
       ├── ExtensionApiVersionValidator
       ├── ExtensionRuntime / ClassLoader
       ├── SourceRegistry
       └── NativeSourceAdapter
                │
                ▼
        ComicSource API (Kotlin)
```

Source APK contract should include:
- Stable package name and source ID(s).
- Extension name, version, API/library version, language tags, content-warning declaration.
- APK URL and SHA-256 hash in repository index; source APK signature must match repository signing key.
- Source implementation class or factory class metadata.
- Capability declaration and settings schema.
- Optional content/license metadata URL and provider home URL.

Trust/install requirements:
- Source repositories are explicitly added by the user (or shipped only after clear consent and review).
- Verify index integrity, APK signature and checksum before install/load.
- Display repository identity, signer fingerprint, extension developer, version, permissions/capabilities and content warning.
- Never silently trust an unknown signer. Provide an explicit fingerprint confirmation, revoke trust and uninstall controls.
- Preserve a quarantine/NotLoaded state with an understandable failure reason.
- Update only from a repository key that matches the installed signer; prevent downgrade unless a deliberate rollback is chosen.
- Install/update work must be cancellable and show progress.
- Run extension loading away from UI thread, serialize install operations and isolate load failures.
- Treat extension code as fully trusted code with host-process privileges; show a warning and offer “disable all third-party sources”.
- Never claim that package signing or static metadata makes a source sandbox safe.
- Do not ship undocumented third-party code without examining its license and source.

Android source compatibility:
- Prefer our own `ComicSource` API for a clean comic-specific extension contract.
- Consider a compatibility adapter for the Mihon/Tachiyomi `Source` API only if the dependency/API license, package expectations and method semantics are reviewed. Manga `Chapter` abstractions should not be forced into Western comic issue models without an explicit adapter.
- Do not claim Mihon extensions will work automatically. Compatibility must be a separately tested optional mode.
- A single extension can expose multiple publisher/source endpoints, so support a factory that returns a list of sources.

### 14.5 Portable source manifests

For OPDS and simple HTTP integrations, define a versioned declarative JSON manifest. It is not executable code. It may declare:
- Manifest schema version.
- Source ID, name, description, icon, base URL, language, homepage.
- Capabilities.
- Endpoint templates and HTTP methods.
- Query/path/body parameter mappings.
- Response JSONPath/field mappings with bounded transformations (not arbitrary eval).
- Pagination model (page, offset, cursor, next-link).
- Auth configuration (none, API token, basic only if safe/necessary, OAuth2 PKCE when supported).
- Rate limits, caching TTL and max page size.
- Allowed domains and redirect policy.
- Request headers that are static or sourced from the source's own auth store.
- Content resolution type (archive URL, page list, OPDS acquisition link).

Restrictions:
- Never expose app secrets or Supabase admin keys to a source.
- Do not support arbitrary JS or Dart evaluation in the initial manifest format.
- A source may only request domains listed in its manifest and explicitly confirmed by the user.
- HTTPS is required unless user manually configures a trusted local server (e.g. LAN Komga); show an insecure-connection warning.
- Reject local/private IP targets for remote repository manifests by default to mitigate SSRF; allow locally configured OPDS/Komga endpoints only in a separate user-approved local-server mode.
- Bound response body size, recursion, pagination, timeout, redirects and request count.
- Normalize errors: rate limited, authentication required, unavailable, content removed, unsupported format, invalid manifest, no results.

Example manifest (illustrative; exact schema must be formalized and validated with JSON Schema before implementation):

```json
{
  "schemaVersion": "1.0",
  "id": "org.example.public-domain",
  "name": "Example Public Domain Comics",
  "version": "1.0.0",
  "language": "en",
  "baseUrl": "https://catalog.example.org",
  "capabilities": ["search", "series", "issues", "acquireArchive"],
  "search": {
    "method": "GET",
    "path": "/api/search",
    "query": {"q": "${query}", "page": "${page}"},
    "response": {
      "items": "$.results[*]",
      "id": "$.id",
      "title": "$.title",
      "cover": "$.cover_url"
    }
  }
}
```

### 14.6 Source repository UX and lifecycle

The source area should expose:
- Repositories list (enabled, disabled, error, last updated).
- Add repository URL (validate and preview first).
- Repository detail with name, URL, maintainer, last update, signer fingerprint where applicable and available sources.
- Search/filter sources by name, publisher, language, content type and repository.
- Installed/enabled/disabled/available/update-required states.
- Source details, changelog, trust warning, content warnings, permissions/capabilities and settings.
- Check updates now, auto-update preference, disable, uninstall, clear source cache and report failure (local diagnostics only).
- “Open in browser” for source website where provider supplies a canonical URL.

Source settings must be scoped per source and stored separately from library data. Removing a source must not remove user library records or reading history. Keep orphaned source IDs so existing entries can still be resolved from local metadata/files.

### 14.7 Source behavior and quality

- Search must support debounce, cancellation, pagination, empty/error states and global source search with bounded concurrency.
- Per-source requests have a configurable timeout and rate limit; do not query 50 sites simultaneously by default.
- Source failures are isolated; cached local content/library is unaffected.
- Each provider returns stable source identifiers; don't rely on title as a unique key.
- Store canonical URLs, provider IDs and content acquisition URLs as provenance. Acquisition URLs may expire; refresh them when needed.
- Support referer/auth headers only when source adapter declares and uses them. Keep cookies isolated per source; never share across unrelated domains.
- Never bypass DRM, subscription authentication, paywalls, CAPTCHAs or access controls. A source must provide content access it is authorized to offer or the user must supply the file themselves.
- Don't hard-code GetComics as an official provider. It is a reference for publisher-oriented browsing and third-party download workflow. No stable public API/integration permission was established in this research; source inclusion requires separate terms/permission review. Keep the source framework independent so a user-configured/community adapter can be maintained outside core if appropriate.

### 14.8 Proposed source repository index

This app needs a published repository format. It is intentionally similar in purpose to Mihon's extension index, but it is a new schema and must not be advertised as binary-compatible with Mihon. Publish a JSON Schema and validator alongside the app. The exact field set can evolve before the first repository release, but once v1 ships it must be versioned.

Illustrative proposed index:

```json
{
  "schemaVersion": "1.0",
  "repository": {
    "id": "org.example.comic-sources",
    "name": "Example Community Sources",
    "homepage": "https://example.org",
    "maintainer": "Example Maintainers",
    "updatedAt": "2026-12-12T00:00:00Z",
    "signing": {
      "algorithm": "sha256-certificate-fingerprint",
      "fingerprint": "REPLACE_WITH_REAL_FINGERPRINT"
    }
  },
  "sources": [
    {
      "id": "org.example.publisher-source",
      "name": "Example Publisher Source",
      "description": "A source adapter maintained by the repository owner.",
      "package": "org.example.extension.publisher",
      "versionName": "1.0.0",
      "versionCode": 100,
      "sourceApiVersion": "1.0",
      "apk": "downloads/publisher-source-1.0.0.apk",
      "sha256": "REPLACE_WITH_REAL_APK_HASH",
      "signerFingerprint": "REPLACE_WITH_REAL_SIGNER_FINGERPRINT",
      "languages": ["en"],
      "platforms": ["android"],
      "capabilities": ["search", "series", "issues", "acquireArchive"],
      "contentWarning": "none",
      "license": "Apache-2.0",
      "sourceCode": "https://github.com/example/publisher-source",
      "homepage": "https://example.org/source",
      "changelog": "https://example.org/source/releases"
    }
  ]
}
```

Rules:
- `schemaVersion` belongs to the index format; `sourceApiVersion` belongs to the host/source ABI. They are separate compatibility axes.
- `sha256` is a byte-integrity check; the APK signing certificate fingerprint verifies signer identity. Both are required for executable packages.
- Never trust a checksum delivered only over an unauthenticated mutable mirror without verifying the signed package certificate against the user-trusted repository key.
- `apk` is a relative URL resolved against repository base URL; validate normalized path and final origin.
- The manifest is data only. It cannot execute arbitrary expressions.
- Repository updates must not silently rotate signer keys; display a trust-change warning and require an explicit decision.
- The app may cache the last-known-good index and use it offline, clearly marking it stale.
- Do not install source package until the user taps Install and acknowledges the source trust state.

### 14.9 Illustrative Kotlin source ABI

For Android native extensions, define an app-owned stable ABI. The following is illustrative, not a final compile-ready public API; the agent should write the exact public Kotlin interfaces and version policy in `android/comic_source_api` before building the runtime.

```kotlin
interface ComicSource {
    val descriptor: SourceDescriptor
    suspend fun search(query: SourceQuery): SourcePage<SeriesResult>
    suspend fun getSeries(seriesId: String): SeriesResult
    suspend fun getIssues(seriesId: String, page: PageRequest): SourcePage<IssueResult>
    suspend fun getIssueContent(issueId: String): IssueContent
    suspend fun resolve(uri: Uri): ResolvedResource?
}

interface ComicSourceFactory {
    fun createSources(context: SourceContext): List<ComicSource>
}

data class IssueContent(
    val title: String?,
    val archive: DownloadDescriptor?,
    val pages: List<RemotePageDescriptor>?,
)
```

The host should provide narrow `SourceContext` services (HTTP client scoped to source, secure preference access, logger, cancellation, cache interface). Do not expose the full Activity, raw database, file system root, or cloud admin client as a convenience API. The APK still executes in the host process; a narrow API reduces accidental access but is not a sandbox.

## 15. Catalogue providers, APIs and resource decisions

### 15.1 Provider matrix

| Provider/resource | Role | Recommended use | Constraints / decision |
|---|---|---|---|
| Grand Comics Database (GCD) | Open comics catalogue | Primary independent metadata candidate | CC BY-SA 4.0 database data; cover rights separate; respect attribution/share-alike; API schema may evolve |
| Metron | Comics database + personal collection/tracker | Optional rich metadata/tracker adapter | API requires user authentication; don't depend on a shared token or make it a required account |
| Open Library | Book/edition data | Trade paperback, hardcover, graphic novel, omnibus ISBN/edition enrichment | Supplement, not periodical issue source |
| ComicInfo.xml | Embedded file metadata | Core local import mapping | Most reliable local-file metadata when present; user values should not be overwritten silently |
| Comic Vine | Comics database | Research/reference only | API terms restrictive for a competing or commercial product; don't use as primary provider |
| Komga | Self-hosted comic server | Optional remote-library adapter via API/OPDS | Not required; support user-configured instance |
| Kavita | Self-hosted multi-format server | Optional remote-library adapter via API/OPDS | Not required; support user-configured instance |
| OPDS catalogs | Publication discovery/acquisition standard | First-class source type | OPDS 1.2 first; OPDS 2.0/PS later |

Primary links:
- GCD: https://www.comics.org/ and its project/API documentation.
- Metron: https://metron.cloud/ and https://github.com/Metron-Project/metron/blob/master/api/README.md.
- Open Library developer API: https://openlibrary.org/developers/api.
- ComicInfo schema: https://github.com/anansi-project/comicinfo.
- OPDS specifications: https://specs.opds.io/ and https://opds.io/.
- Komga: https://komga.org/ and its generated REST API documentation.
- Kavita: https://www.kavitareader.com/docs/api/.
- Comic Vine API: https://comicvine.gamespot.com/api/.

### 15.2 GCD strategy

GCD is a strong primary candidate because it focuses on comics and has broad historical/periodical coverage. Its public homepage showed (at the December 12, 2026 research snapshot) approximately 17,790 publishers, 115,771 creators, 231,889 series, 2,220,264 issues and 257,288 variant issues. These are live counts, not fixed guarantees. Use it as a metadata source only after confirming the exact data export/API endpoints, attribution format and version/last-update behavior.

Rules:
- Record provider name, data URL, retrieval timestamp and license identifier for every imported GCD record.
- Preserve enough provenance to satisfy CC BY-SA attribution and share-alike obligations for redistributed derived datasets.
- Do not assume cover thumbnails are included in the database license; rights are reserved separately. For catalogue cards, prefer a cover derived from the user's own imported archive or a separately licensed image.
- Implement field mapping behind `GcdMetadataAdapter`; schema changes must not leak into domain classes.
- Cache and throttle requests; comply with API/website policies.
- Keep API version and mapping version in metadata sync logs.

### 15.3 Metron strategy

Metron's model is unusually useful for Western comics: publishers, imprints, series, issues, issue variants, creators, characters, teams, universes, story arcs, collections, pull lists, wish lists and reading lists. Its documented API requires authentication for all endpoints; it provides read operations to authenticated users and write operations to users in its editor group/administrators. Its collection model includes ownership/format, grading/storage/purchase details, read status, multiple read dates/rereads, personal ratings, collection statistics and missing-issue queries. Do not assume the app can write arbitrary users' records; verify the precise permission model for each endpoint.

Use it optionally:
- User enters their own Metron credential/API token via secure storage.
- Explain exactly what permissions/token scope is needed, if the API supports scope differentiation.
- Use read-only mode initially; avoid writing to a user's Metron account until sync semantics and conflict rules are well tested.
- Store Metron external IDs on our own publisher/series/issue records.
- Don't treat Metron API access as permission to redistribute its full dataset or cover artwork; inspect its terms/license.
- If Metron is unreachable, local library and tracker remain fully functional.

### 15.4 Open Library strategy

Use for ISBN and edition enrichment, especially graphic novels and collected editions. Its Work/Edition model is useful, but a collected edition is not the same as a periodical issue. Model `Edition` separately and optionally link contained issues through `EditionIssue` when verified.

### 15.5 Comic Vine decision

Do not build a hard dependency on Comic Vine. The published API conditions are restrictive for commercial/replacement applications and limit requests. Keep its name in research notes; only revisit if terms change or permission is granted.

### 15.6 Artwork/cover handling

The cover is a key visual element, but do not make an image source the sole catalogue identity.

Order of preference:
1. Cover thumbnail generated from user's imported file.
2. Cover image returned with an authorized content-source item (follow provider's terms).
3. Public-domain/Creative Commons artwork with recorded attribution/license.
4. Metadata provider cover only where its cover-image terms permit display and caching.
5. Placeholder generated from publisher/series colors and title.

Store `artworkUrl`, `artworkSource`, `license`, `attribution`, `cachePolicy` and an optional local generated thumbnail. Do not redistribute copyrighted cover scans in app bundles, backups or metadata exports without rights.


# Part V — Domain model, persistence and synchronization

## 16. Canonical comic domain model

### 16.1 Identity rules

Do not model the comic universe as `Manga -> Chapter`. A Western comic collection needs distinct identities for:

- **Publisher** — e.g. DC Comics, Marvel, Dark Horse.
- **Imprint** — e.g. Vertigo, DC Black Label; an imprint belongs to a publisher but can have branding/periods of its own.
- **Series / run** — an ordered publication run, including publisher, volume, start/end years and numbering context. A reboot/renumbered run is a separate series even when the displayed title is identical.
- **Issue** — a periodical publication instance in a series. Number is a string, not an integer.
- **Variant** — an alternate cover/printing/version of an issue. Model variant as a separate issue/printing record linked to a logical base issue, not just a filename suffix.
- **Edition** — a trade paperback, hardcover, collected volume, omnibus, digital edition or other book edition with ISBN/barcode where available.
- **EditionIssue** — many-to-many mapping between an edition and the individual issues it reprints/collects.
- **Creator** and **IssueCredit** — separate person and role/link tables (writer, penciller, inker, colorist, letterer, cover artist, editor, translator, etc.).
- **Character / Team / Location** — entities linked through appearance tables, not comma-separated strings in the issue table.
- **StoryArc / Event** — story concept or crossover identity.
- **ReadingOrder** and **ReadingOrderEntry** — an ordered list of issues, including main story, prologue, tie-in, epilogue and optional entry semantics.
- **ExternalIdentifier** — one internal record may have GCD ID, Metron ID, ISBN, UPC, publisher ID and source-specific IDs.
- **Artwork** — cover image plus source/license/provenance, kept separate from issue metadata.

A title is not a unique identifier. An issue number is not a unique identifier. There may be many `#1` issues in the same series, legacy numbering, annuals, specials, zero issues, negative numbers, decimal numbers, and cover variants. Always preserve the source's display string (e.g. `1`, `1A`, `1:800`, `Annual 2`, `0`, `-1`, `1.5`) and optionally store a parsed sort value for UI order.

### 16.2 Required tables / entities

The following is the logical model. Choose normalized SQLDelight/Drift tables and foreign keys; don't necessarily create every optional table in the first milestone. The agent must keep the schema migration path open for them.

| Entity/table | Key fields / relationships | Purpose |
|---|---|---|
| `publisher` | `id`, `name`, `slug`, country, website | Publisher directory |
| `imprint` | `id`, `publisher_id`, name, dates | Publisher imprint/brand |
| `series` | `id`, title, sort_title, publisher_id, imprint_id, volume, start_year, end_year, series_type, status, description | A distinct run |
| `issue` | `id`, `series_id`, display_number, number_sort, title, cover_date, store_date, release_date, volume, barcode, description, page_count, status | An individual issue |
| `issue_variant` | `id`, base_issue_id, variant_issue_id or variant_code, cover_description, ratio, printing | Variant relationship |
| `edition` | `id`, title, publisher_id, ISBN, UPC, format, release_date, page_count, description | TPB, HC, omnibus, digital edition |
| `edition_issue` | `edition_id`, `issue_id`, sequence_number, notes | Collected edition contents |
| `creator` | `id`, display_name, sort_name, birth/death optional, biography optional | Creator/person directory |
| `issue_credit` | `issue_id`, `creator_id`, role, display_order | Credit relationships |
| `character` | `id`, name, universe_id, description | Character catalogue |
| `issue_character` | `issue_id`, `character_id`, role/context | Character appearances |
| `team` | `id`, name, description | Team catalogue |
| `issue_team` | `issue_id`, `team_id` | Team appearances |
| `location` | `id`, name, universe_id | Fictional location |
| `issue_location` | `issue_id`, `location_id` | Location appearances |
| `universe` | `id`, name, publisher_id, description | Fictional universe/multiverse model |
| `story_arc` | `id`, title, description, start/end dates, publisher_id | Arc/event catalogue |
| `story_arc_issue` | `story_arc_id`, `issue_id`, role, sequence | Links issues to an arc |
| `reading_order` | `id`, title, description, source, source_id, visibility | Curated chronological reading list |
| `reading_order_entry` | `id`, reading_order_id, issue_id, position, entry_role, is_optional, notes | Ordered issue sequence |
| `external_identifier` | `entity_type`, `entity_id`, `provider`, `external_id`, URL | GCD/Metron/ISBN/source IDs |
| `metadata_provenance` | entity, provider, retrieved_at, license, source_url, confidence, payload_hash | Track where each field came from |
| `artwork` | entity, URL/local file, provider, license, attribution, cache policy | Cover/banner artwork |
| `local_file` | `id`, URI/path key, format, size, mtime, hash, comicinfo data, import status | User's local comic file |
| `local_file_page` | `local_file_id`, page_index, entry_path, page_type, double_page, dimensions | Indexed pages; optional/materialized only when needed |
| `local_file_link` | `local_file_id`, target_type, target_id, match_confidence | Link archive to issue or edition |
| `source_repository` | `id`, URL, name, schema/version, enabled, last_checked, signer | Source repo catalogue |
| `installed_source` | `id`, repository_id, source_key, version, API version, enabled, trust status | Source installation record |
| `source_record` | source_id, record_type, source_record_id, internal_entity_id, canonical_url | Source-to-catalogue mapping |
| `user_category` | `id`, user_id nullable local-only, name, sort_order, hidden | User library categories |
| `library_series` | user_id/local_profile_id, series_id, category_id, added_at, sort_order, pinned | Series saved in library |
| `library_issue` | user/profile, issue_id, added_at, personal tags | Optional individual issue library entry |
| `user_series_state` | user/profile, series_id, reading_status, started_at, completed_at, rating, notes | Series-level tracking |
| `user_issue_state` | user/profile, issue_id, read_status, current_page, progress, read_at, rating, ownership_status, format | Issue-level tracking |
| `read_session` | id, user/profile, issue_id, started_at, ended_at, start_page, end_page, duration, device_id | Session and reread history |
| `bookmark` | id, user/profile, issue_id, page_index, note, created_at | Page bookmark |
| `personal_list` | id, user/profile, name, description, visibility, cover | User-created lists |
| `personal_list_entry` | list_id, target_type, target_id, position, notes | Series/issue/event list entries |
| `download_task` | id, source_id, resource_id, status, progress, path, checksum, error | Download manager |
| `sync_outbox` | id, device_id, event_id, table/entity, operation, payload, created_at, retry_count | Offline sync queue |
| `sync_checkpoint` | user_id, device_id, last_pulled_cursor, last_success_at | Incremental sync state |
| `app_settings` | profile/key/value | Persistent app settings |

### 16.3 User state is distinct from catalogue facts

Do not store the user's read status, rating, personal notes or ownership as fields on the shared `issue` record. These are personal user state and must be separate. Similarly, don't store file-system paths in public metadata records.

Two independent progress layers exist:

1. **Series-level reading status**: Planned, Reading, On Hold, Dropped, Completed.
2. **Issue-level reading status**: Unread, In Progress, Read.

Ownership is independent again:
- Not owned.
- Wanted / wishlisted.
- Owned.
- Borrowed.
- Sold / no longer owned (optional history).

For owned format, support physical single issue, digital file, trade paperback, hardcover, omnibus, signed copy and other/custom; keep physical collection facts (condition, grade, purchase price/store/date) optional and user-controlled. Never force users to fill ownership data just to track reading.

### 16.4 Issue matching algorithm

Implement matching as explainable scoring, not opaque title equality. Candidate features:

- Exact provider external ID (highest confidence).
- Barcode/ISBN (high confidence when applicable).
- Series title normalized and alias match.
- Publisher and imprint match.
- Series/run start year and volume.
- Exact issue display number (preserve suffix, decimal and annual).
- Issue title and cover date.
- Creator overlap.
- Local ComicInfo metadata confidence.

Return `MatchCandidate` with score, matched fields, mismatches and candidate source. Auto-link only above a conservative threshold and only when one candidate is clearly dominant. Otherwise show user a matching sheet. Never merge two issue records merely because both say `#1`.

### 16.5 Metadata field precedence and conflict handling

Recommended precedence depends on field:
- User-entered value wins over all providers.
- Local ComicInfo wins for local-file-only metadata when user has not edited it.
- Primary metadata provider (initially GCD candidate) supplies catalogue data.
- Optional secondary source fills missing fields but should not overwrite a populated field without provenance/quality comparison.
- Source-specific metadata remains available under provider details; normalized values are not destructive.

Store field provenance where feasible, not only a single entity-level source. On refresh, show changes and preserve user overrides.

### 16.6 Search and sort requirements

Global catalogue search:
- Title, alternate title, publisher, imprint, creator, character, team, story arc, issue number and barcode/ISBN.
- Search across metadata provider and source catalogue with explicit tabs/filters (All / Series / Issues / Creators / Characters / Events / Sources).
- Debounce, cancel previous requests, show local cache results immediately, then merge remote results.
- Group duplicate provider results via `external_identifier`/matching layer, but preserve distinct variants and different runs.

Library search syntax is a later enhancement inspired by YACReader's field query support. P0: simple query + filters. P2: advanced syntax such as `publisher:DC status:reading rating>=8`, with parser tests and help UI.

### 16.7 ERD sketch

```mermaid
erDiagram
  PUBLISHER ||--o{ IMPRINT : owns
  PUBLISHER ||--o{ SERIES : publishes
  IMPRINT ||--o{ SERIES : brands
  SERIES ||--o{ ISSUE : contains
  ISSUE ||--o{ ISSUE_VARIANT : has
  ISSUE ||--o{ ISSUE_CREDIT : credits
  CREATOR ||--o{ ISSUE_CREDIT : receives
  ISSUE ||--o{ ISSUE_CHARACTER : features
  CHARACTER ||--o{ ISSUE_CHARACTER : appears
  STORY_ARC ||--o{ STORY_ARC_ISSUE : includes
  ISSUE ||--o{ STORY_ARC_ISSUE : included_in
  EDITION ||--o{ EDITION_ISSUE : collects
  ISSUE ||--o{ EDITION_ISSUE : collected_as
  READING_ORDER ||--o{ READING_ORDER_ENTRY : orders
  ISSUE ||--o{ READING_ORDER_ENTRY : appears_in
  ISSUE ||--o{ USER_ISSUE_STATE : tracked_by
  USER_ISSUE_STATE ||--o{ READ_SESSION : records
  ISSUE ||--o{ BOOKMARK : bookmarked
  SERIES ||--o{ LIBRARY_SERIES : saved
  LOCAL_FILE ||--o{ LOCAL_FILE_LINK : matched
  SOURCE_REPOSITORY ||--o{ INSTALLED_SOURCE : provides
```

## 17. Flutter application architecture

### 17.1 Architectural style

Use feature-first, layered architecture. The project is a Flutter application, not a web app packed into a phone. Use native platform modules only where a native capability is genuinely needed (Android APK extension runtime, Android SAF integration gaps, native archive decoding if required).

Core rules:
- Presentation does not talk directly to SQLite, Supabase or source APIs.
- Widgets never perform network, file scanning or archive extraction in `build`.
- Repositories are the source of truth for persisted application data.
- Domain models do not depend on Flutter widgets, Dio or database-generated classes.
- Provider-specific DTOs are mapped at integration boundaries.
- A source plugin does not get a direct database handle or raw Supabase credentials.
- Use immutable typed models and sealed failure types.
- Keep the reader page cache separate from app-wide state and metadata records.

### 17.2 Proposed directory structure

```text
comic_reader/
├── AGENTS.md                         # This complete implementation contract
├── README.md
├── CHANGELOG.md
├── LICENSE
├── pubspec.yaml
├── analysis_options.yaml
├── build.yaml
├── .github/
│   └── workflows/
│       ├── flutter_analyze_test.yml
│       ├── android_debug.yml
│       └── android_release.yml
├── docs/
│   ├── architecture.md
│   ├── database.md
│   ├── source-api.md
│   ├── source-manifest.schema.json
│   ├── sync-protocol.md
│   ├── threat-model.md
│   └── decisions/                    # ADR-0001, ADR-0002 ...
├── assets/
│   ├── icons/
│   ├── illustrations/
│   ├── fonts/                        # only properly licensed font files
│   └── fixtures/
├── lib/
│   ├── main.dart
│   ├── app/
│   │   ├── app.dart
│   │   ├── bootstrap.dart
│   │   ├── router.dart
│   │   ├── app_providers.dart
│   │   └── lifecycle/
│   ├── core/
│   │   ├── database/
│   │   │   ├── app_database.dart
│   │   │   ├── tables/
│   │   │   ├── daos/
│   │   │   └── migrations/
│   │   ├── network/
│   │   │   ├── dio_factory.dart
│   │   │   ├── network_policy.dart
│   │   │   ├── host_rate_limiter.dart
│   │   │   └── failures.dart
│   │   ├── storage/
│   │   ├── cache/
│   │   ├── security/
│   │   ├── logging/
│   │   ├── sync/
│   │   ├── theme/
│   │   ├── widgets/
│   │   ├── utils/
│   │   └── platform/
│   ├── features/
│   │   ├── library/
│   │   │   ├── data/{datasources,models,repositories}/
│   │   │   ├── domain/{entities,repositories,usecases}/
│   │   │   └── presentation/{providers,screens,widgets}/
│   │   ├── reader/
│   │   ├── import/
│   │   ├── catalogue/
│   │   ├── tracking/
│   │   ├── reading_orders/
│   │   ├── sources/
│   │   ├── updates/
│   │   ├── history/
│   │   ├── downloads/
│   │   ├── statistics/
│   │   ├── settings/
│   │   ├── account/
│   │   └── backup/
│   └── l10n/
├── android/
│   ├── app/
│   ├── comic_source_api/              # Kotlin plugin ABI module (when introduced)
│   └── source_extension_runtime/      # Native package install/load/trust/runtime
├── test/
│   ├── fixtures/
│   ├── unit/
│   ├── integration/
│   └── golden/
├── integration_test/
└── tool/
    ├── generate_dev_fixtures.dart
    └── validate_source_manifest.dart
```

If the existing repository has a different structure, inspect before refactoring. Move only what is needed, preserve current user work and avoid a sweeping architecture rewrite.

### 17.3 Runtime dependency flow

The feature/data flow should be explicit and one-directional:

```mermaid
flowchart TB
  UI[Flutter UI / Riverpod] --> UC[Domain use cases]
  UC --> REPO[Repository interfaces]
  REPO --> LOCAL[Drift / SQLite]
  REPO --> SOURCES[Source adapters]
  REPO --> CATALOG[Metadata provider adapters]
  REPO --> FILES[File and archive services]
  REPO --> SYNC[Sync engine]
  SOURCES --> HTTP[Dio / OPDS / manifest runtime]
  SOURCES --> NATIVE[Android Kotlin extension bridge]
  CATALOG --> HTTP
  FILES --> ARCHIVE[CBZ / CBR / PDF / folder engines]
  SYNC --> CLOUD[Optional Supabase backend]
  NATIVE --> ABI[ComicSource Kotlin ABI]
```

Domain interfaces must remain independent from concrete providers, so source changes cannot require rewriting screens.

### 17.4 Dependency recommendations

Pin actual compatible versions in `pubspec.lock` after bootstrapping and CI. The following package list is a December 12, 2026 research snapshot, not a permanent upgrade instruction. Before adding each dependency, inspect its license, supported platforms, issues, maintenance and API. Run `flutter pub outdated` and test the chosen versions together.

| Area | Candidate | Reason / notes |
|---|---|---|
| State management | `flutter_riverpod` / Riverpod 3 | Typed async state, caching and testable providers; https://pub.dev/packages/flutter_riverpod |
| Navigation | `go_router` | Nested navigation, deep links, shell routes; https://pub.dev/packages/go_router |
| Local database | `drift` + `sqlite3` dependencies | Reactive SQLite, joins, migrations, transactions, isolate support; https://pub.dev/packages/drift |
| HTTP | `dio` | Interceptors, cancellation, streaming downloads and timeouts; https://pub.dev/packages/dio |
| JSON | `json_serializable`, `json_annotation`, `build_runner` | Typed provider DTOs and manifests |
| Archive | `archive` 4.x | ZIP/CBZ and related archive formats; not RAR |
| RAR | `rar` candidate or native binding | Must verify RAR4/RAR5, native library/license and platform support before adoption |
| PDF | `pdfx` | Renderer/viewer on Android/iOS/desktop/web; https://pub.dev/packages/pdfx |
| XML | `xml` | ComicInfo.xml parse; use safe parser configuration and disable external entity behavior |
| File selection | `file_picker` | File/folder selection; on Android directory selection may return SAF `content://` URI, not file path |
| Local paths | `path_provider` | App-private cache/backup directory; not user folder permission replacement |
| Secure credentials | `flutter_secure_storage` | Store OAuth/API tokens and sensitive source credentials |
| Network image | `cached_network_image` or custom image cache | Cover display only; page cache needs memory-aware reader implementation |
| Background work | `workmanager` | Android/iOS background jobs; execution windows are OS-controlled, not guaranteed precise schedule |
| Connectivity | `connectivity_plus` | Informational UI only; never assume reported network means internet works |
| Auth/backend | `supabase_flutter` (optional) | Auth, Postgres, storage, realtime; local-only use must work without it |
| IDs/hashes | `uuid`, `crypto` | Stable UUID and streaming hashes |
| Sharing/URLs | `share_plus`, `url_launcher` | Optional explicit share/open actions |

Some package pages verified in this snapshot:
- `go_router` 18.2.0: https://pub.dev/packages/go_router.
- `flutter_riverpod` 3.5.0: https://pub.dev/packages/flutter_riverpod (requires Dart 3.12 according to version listing; check Flutter/Dart SDK before selecting).
- `drift` 2.36.0: https://pub.dev/packages/drift.
- `archive` 4.7.1: https://pub.dev/packages/archive.
- `pdfx` 2.11.1: https://pub.dev/packages/pdfx.
- `rar` 0.3.0 candidate: https://pub.dev/packages/rar.
- `file_picker` 13.6.1: https://pub.dev/packages/file_picker.
- `path_provider` 2.1.6: https://pub.dev/packages/path_provider.
- `cached_network_image` 4.1.1: https://pub.dev/packages/cached_network_image.
- `workmanager` 0.10.10: https://pub.dev/packages/workmanager.
- `flutter_secure_storage` 11.2.0: https://pub.dev/packages/flutter_secure_storage.
- `json_serializable` 6.15.2: https://pub.dev/packages/json_serializable.
- `dio` 5.11.1: https://pub.dev/packages/dio.
- `xml` 7.2.0: https://pub.dev/packages/xml.

Important SDK compatibility: the latest package may require a newer Dart/Flutter release than the repository currently uses. Do not upgrade the Flutter SDK solely because a version exists. Select the latest compatible stable versions and document exceptions.

### 17.4 Layer responsibilities

**Presentation:** Screens, widgets, view models/notifiers, presentation state, UI formatting. No SQL, direct HTTP, file I/O or parsing.

**Domain:** Entities, value objects, repository interfaces, use cases, matching rules, reading status transitions, reading-order logic, sync merge rules.

**Data:** Drift DAOs, HTTP clients, data providers, provider DTOs, mappers, repository implementations, local file references.

**Integration:** Source APIs, OPDS parser, GCD/Metron adapters, native extension runtime, Komga/Kavita clients, Supabase implementation.

### 17.5 Riverpod patterns

- Use `Provider` for stateless services/repositories.
- Use `AsyncNotifier`/`Notifier` for screen feature state, mutations and refresh.
- Use `StreamProvider` for reactive Drift-backed queries.
- Use family parameters for series/issue details.
- Use `autoDispose` for transient search/detail state where appropriate, but not for durable long-running download/sync tasks.
- Keep selection and filters in view-level state unless user preferences require persistence.
- Never keep large page bytes in a Riverpod state provider.
- All provider side effects need cancellation/disposal and error handling.

### 17.6 Routing

Use a `StatefulShellRoute` or equivalent persistent nested navigation for the five main destinations so switching tabs preserves each tab's navigation stack and scroll position.

Suggested route map:

```text
/library
/library/series/:seriesId
/library/series/:seriesId/issues/:issueId
/library/categories/:categoryId
/updates
/history
/browse
/browse/search?q=...
/browse/publishers/:publisherId
/browse/series/:seriesId
/browse/sources
/browse/sources/:sourceId
/browse/repositories
/browse/repositories/add
/reader/:documentId?issueId=...
/tracking
/tracking/series/:seriesId
/tracking/events/:eventId
/lists
/lists/:listId
/downloads
/statistics
/settings
/settings/reader
/settings/sources
/settings/sync
/settings/backup
/settings/about
```

Deep links must use internal IDs or a resolvable external ID route. Do not expose raw file paths or auth tokens in URLs. Reader screen should restore the previous navigation route on exit.

## 18. Local persistence and migration strategy

### 18.1 Local-first requirement

The app must be fully useful without sign-in, cloud backend or network. Local database is authoritative for the device. Cloud account is an optional synchronization service.

Use Drift/SQLite and enable foreign keys. Use migrations from the first schema version. Prefer UUID primary IDs for user-owned entities and integer/UUID local primary keys for catalog entities as long as provider ID mappings remain stable. Do not use `AUTOINCREMENT` as a cross-device identifier.

### 18.2 Database rules

- Add schema migrations; never reset a user's database to accommodate a new feature.
- Migration tests must create a database at previous schema and upgrade to current schema.
- Keep provider source IDs in `external_identifier`, not primary-key strings.
- Index series titles/sort titles, issue series+number, external provider IDs, library membership, user states, session timestamps and reading-order positions.
- Use unique constraints only where logically valid. `series.title` is not globally unique; `issue.display_number` is not unique.
- Use transactions for operations that update both a read session and user issue state.
- Avoid loading full catalogs into Dart memory. Paginate queries and use SQL filters/sorts.
- Add database integrity/repair checks for missing file pointers and invalid external identifiers.

### 18.3 SQLite content data separation

Keep large file bytes out of SQLite. The database stores file references, metadata, page index and hashes; actual content stays in original storage or managed app-private download storage. The app's backup should not silently copy copyrighted comic bytes.

### 18.4 Local profile support

Initially, use a default local profile even when user is not signed in. The schema should allow a profile/user ID, so later cloud account linking can adopt local data without rewriting every record. Multiple local profiles are optional P2.

## 19. Cloud account and synchronization

### 19.1 Backend decision

Recommended optional backend: Supabase (PostgreSQL, Auth, Realtime, Storage, Edge Functions as needed). The Flutter client uses the public anon key and authenticated user JWT; never place the service-role key in the app.

Supabase provides Postgres, auth, storage, realtime and Flutter integration. Apply Row Level Security to every user-owned table. Official docs: https://supabase.com/docs/guides/getting-started/quickstarts/flutter and https://supabase.com/docs/guides/auth/architecture.

No mandatory account gate. The app must start into local library mode even if Supabase is not configured or unreachable.

### 19.2 What is synced

Sync:
- User library series/issues and categories.
- Series/issue reading statuses and progress.
- Reading sessions (user may disable session sync for privacy).
- Bookmarks and private notes.
- User ratings and lists.
- Reader settings and selected app settings.
- Source repository URLs and source enablement preference, excluding secrets by default.
- User metadata overrides and matching decisions.

Do not sync by default:
- Actual comic files/pages.
- Source API tokens, OAuth refresh tokens, cookies or passwords.
- Source APK binaries.
- Arbitrary downloaded files.
- Device-specific SAF grants or absolute paths.

Optional encrypted user backup of source settings may be considered later, but secrets should require an explicit opt-in and client-side encryption. Prefer re-authentication on another device.

### 19.3 Sync algorithm

Implement an outbox/cursor-based sync protocol:

1. User action is written to Drift in one local transaction.
2. The same transaction creates an outbox event with UUID, entity type/ID, operation, timestamp, device ID and schema version.
3. A sync worker takes bounded batches, uploads idempotently and records server acknowledgement.
4. Client pulls changes after a server cursor/revision.
5. Changes are mapped into local tables in a transaction and cursor updates atomically.
6. Failed requests retry with exponential backoff + jitter; user can manually retry.
7. Duplicate event IDs must be idempotent.
8. Sync can be paused, resumed or disabled without affecting local use.

Don't trust client wall-clock alone to order critical state. Use server revision/sequence where possible and include logical version/device ID.

### 19.4 Conflict rules

Define merge policy per data type; don't apply one generic last-write-wins to every record.

- **Library membership:** add/remove operations merge by event order; deleting a series from library should not delete catalogue metadata or read history.
- **Category assignment:** latest explicit user change wins; preserve stable category IDs across devices.
- **Issue read status:** manual state transitions outrank automatically inferred progress. Explicit Mark Read is sticky against stale page-position events. Explicit Mark Unread is a newer manual event and can reverse Read.
- **Current page:** latest valid reading-session position wins based on event timestamp/server ordering; if two devices have distinct later sessions, choose latest and preserve both sessions.
- **Ratings/notes:** field-level version; conflicting concurrent notes may preserve a conflict copy rather than silently overwrite.
- **User lists:** stable entry IDs and explicit position; reorder operation uses list-level revision; resolve simultaneous reorder deterministically and surface if needed.
- **Settings:** per-setting latest update, not entire settings blob replacement.
- **Metadata overrides:** field-level merge; preserve local and remote candidate in conflict UI.

### 19.5 Account linking and restore

When local user signs in for the first time, offer:
- Upload local library and merge with cloud.
- Download cloud library to device.
- Keep separate local profile (cancel).

Never silently replace local data. Provide a preview of counts and conflict summary. Logout must not delete local data unless user explicitly chooses “remove local synced data”.

### 19.6 Background sync expectations
Use WorkManager/background tasks as best effort. OS background execution is not exact and may be deferred. All critical sync should also occur at app start/resume and when connectivity returns; user can tap Sync Now. Workmanager package supports Android/iOS scheduling but explicitly relies on OS scheduling constraints: https://pub.dev/packages/workmanager.

## 20. Backup and restore

Backup is different from sync.

### 20.1 File format

Use `.comicvault` (ZIP container) with a versioned manifest:

```json
{
  "format": "comicvault-backup",
  "formatVersion": 1,
  "createdAt": "2026-12-12T00:00:00Z",
  "appVersion": "x.y.z",
  "databaseSchemaVersion": 1,
  "includes": ["library", "tracking", "bookmarks", "lists", "settings", "sourceRepositories"],
  "excludes": ["comicFiles", "sourceCredentials", "oauthTokens"]
}
```

Archive layout:

```text
backup.comicvault
├── manifest.json
├── data/
│   ├── publishers.json
│   ├── series.json
│   ├── issues.json
│   ├── user_library.json
│   ├── tracking.json
│   ├── read_sessions.json
│   ├── bookmarks.json
│   ├── lists.json
│   └── settings.json
└── artwork/
    └── user_custom_covers/        # optional, user supplied/generated only
```

### 20.2 Backup behavior

- Manual export and restore are P1.
- Automatic cloud backup is P2 and separate from real-time sync.
- Provide backup status, last backup time, file size and selected scope.
- Exclude comic bytes, OAuth tokens, source passwords and cookies by default.
- Validate backup format version and contents before modifying the database.
- Restore preview includes counts, duplicates and target action (merge or replace).
- Restore must be transactional or safely staged with rollback.
- Never silently replace a populated library.
- Offer scheduled local backup to a user-selected directory only where OS supports persistent permission.


# Part VI — UI implementation contract and feature requirements

## 21. Main navigation and screen-by-screen behavior

### 21.1 Navigation shell

Build five persistent top-level destinations, inspired by Mihon's `HomeScreen.kt` and Komikku's `HomeScreen.kt`:

1. Library
2. Updates
3. History
4. Browse
5. More

Phone layout: Material 3 bottom navigation. Larger/tablet layout: navigation rail or adaptive sidebar. Each destination owns a persistent nested stack; switching tabs must not destroy the user's current scroll position/detail route. Use badges for available source updates and new issue updates only when the count is meaningful. Provide a setting for labels if compact navigation is required.

The original Mihon currently uses Compose Navigation Suite/NavigationRail/NavigationBar with a selected animated icon, while Komikku uses explicit NavigationRail/NavigationBar and supports configurable always-visible labels. Reproduce behavior, not their Kotlin UI classes.

### 21.2 Library screen

Default landing destination after first-run onboarding.

Toolbar:
- Title changes to selected category name when a category is active.
- Search action expands into inline search.
- Filter action opens a settings/filter sheet and visibly indicates active filters.
- Sort action offers sort options (may share a combined Filter/Sort/Display sheet like Mihon).
- Refresh/update action can update source metadata/issues; must not scan all sources on every page open.
- More actions: random series, import, select, edit categories, library settings.

Category strip:
- Horizontal scrollable tabs with category name and optional item count.
- Swipe between categories.
- Save selected tab per device/profile.
- Built-in categories should include Reading, Planned, Completed, On Hold and Dropped; user can create custom categories. If categories overlap with series tracker states, explain whether category is a manual grouping or a computed view. Prefer computed system views for tracker states and user categories for manual organization.

Library display modes:
- Compact grid: cover with title overlay at bottom, small top badges and optional continue button.
- Comfortable grid: cover and title below cover.
- Cover-only grid: no title text except accessibility label; keep badges.
- List: cover thumbnail, title, publisher/run/date, reading progress and quick action.
- Responsive columns with orientation-specific preferences and user override.

Cover card behavior:
- Tap opens series detail.
- Long-press enters multi-selection.
- While selecting, tap toggles selection; support range-selection/drag selection where platform permits.
- Optional Continue Reading overlay on cards that have progress.
- Badges show issue count/read count, unread count, in-progress state, download availability, source badge, local-file badge and update marker. Avoid stacking too many badges; settings select which are shown.
- Selected card uses visible overlay/checkbox and accessible state, not only opacity.

Bulk selection actions:
- Add/remove category.
- Mark all issues read/unread.
- Change series status.
- Add/remove from list.
- Download selected issues when source supports it.
- Remove from library (confirm separately from deleting local file).
- Match metadata / move to another series (with preview).

Filters:
- Series status.
- Unread/in-progress/read issue counts.
- Has local files/downloaded issues.
- Has source/available content.
- Has bookmarks.
- Publisher/imprint.
- Creator/character/event.
- Ownership wanted/owned/borrowed.
- New issues available.
- Rating range.
- Categories/tags.
- Advanced filters are saved per category optionally.

Sorts:
- Title A–Z/Z–A.
- Date added.
- Last read.
- Last updated / latest issue release.
- Unread issue count.
- Series start year.
- User rating.
- Publisher.
- Random.

Empty states must distinguish: no comics imported, no item in category, active filter has no match, search no results, offline source unavailable. Offer a relevant action (import, clear filters, add category, retry).

### 21.3 Updates screen

The Mihon Updates screen lists recently discovered chapters; for Western comics adapt it to new issues/releases/content changes.

Requirements:
- Group new issue records by series; optionally collapse/expand groups.
- Display issue cover, issue number/title, store/cover/release date and source/provider.
- Filter by publisher, source, category, only library series, unread status and date range.
- Sort newest first and by series.
- Swipe or menu actions: mark read, open issue, add to reading list, download/import when available, dismiss update.
- Pull-to-refresh performs a throttled update of configured sources/metadata providers; expose last checked time.
- Source failure row should provide a retry and not clear prior updates.
- Avoid pretending to know a new issue exists if no provider/update subscription is enabled. Distinguish official release-calendar data from source-catalog changes.
- Respect publisher release date vs store date vs cover date; show date type where ambiguous.

### 21.4 History screen

- Group by date/day or show a flat chronological list.
- Each row shows cover, series, issue, last page/progress, last session timestamp and completion state.
- Continue from exact saved position.
- Filter by publisher, series, date range and completed/reread.
- Clear history with confirmation; clearing session history must not silently reset issue read status.
- Include “recently opened” if no session was recorded.

### 21.5 Browse screen

Mihon/Komikku's Browse area is nested/tabbed and includes sources/extensions/feed/migration. Adapt it to comics while keeping the same discoverability:

Nested tabs (user-configurable order, default):
- Discover (global catalogue search and curated browse categories).
- Sources (installed/available sources and user-configured catalogs).
- Feed (saved searches and source feeds).
- Repositories (source repository list and add/update controls).
- Optional Reading Orders/Events shortcut.

Discover:
- Global search across catalogue providers and enabled source providers.
- Browse publisher → imprint → series → issue.
- Browse creators, characters, teams and events.
- Popular/latest categories only when provider supports them.
- Source badges and provider metadata where appropriate.
- Merge duplicate results only when matching confidence is high; allow opening provider-specific source details.

Sources:
- Group by repository/provider, enabled/disabled, language, source type and supported capabilities.
- Source icon, name, language, repository, update status and short description.
- Search sources.
- Tap source opens browse interface with popular/latest/search/filter tabs based on capabilities.
- Source-specific filters should be rendered from a typed schema; no arbitrary widget construction by plugin.

Feed:
- User can save a source query (e.g. publisher/character/keyword/filter) and see results from several sources.
- Each saved feed has title, source, query, sort and update schedule.
- Allow reorder/hide and add/remove feed entries.
- Feed can show latest issue entries with issue number, cover, date and source badge.
- Failed feed cards stay visible with error state and retry.
- Support selection/bulk favorite/list actions in result carousels.

Repositories:
- Add repository URL → validate JSON/manifest → show preview → user confirms.
- Show available source count, last updated and signer/trust info.
- Update repository index manually and optionally on startup/background.
- Enable/disable/delete repo; deleting a repo does not delete library or metadata records.
- Do not install an APK merely because repository is added. Installation is an explicit step.

### 21.6 Series detail screen

This screen is adapted from Mihon's `MangaScreen` and Komikku's enhanced manga detail view. It must give comic users clear context and quick reading actions.

Header:
- Large cover with optional cover-derived blurred backdrop and gradient fade to the page background.
- Display title, publisher, imprint, run years, volume/run label and issue count.
- On phones, cover alongside text or a compact banner arrangement; on tablet, use a larger hero layout and optional two-pane issue list.
- Cover tap opens a cover viewer; long-press offers set custom cover / choose from files / restore metadata cover.
- Show source/provider attribution for source-only entries.
- Optionally use dynamic color from cover, controlled by appearance setting; never sacrifice text contrast.

Action row:
- Add/remove from library.
- Series status / tracking.
- Continue reading / next unread issue.
- Download all/selected when source supports it.
- Open source page/browser when provider supplies URL.
- Related series / recommended titles.
- Add to reading order/list.
- Edit metadata / notes / source settings where applicable.

Information sections:
- Description (expand/collapse, render only safe subset of Markdown/HTML).
- Publisher/imprint, format, start/end years, status.
- Credits with role grouping.
- Characters, teams, locations and story arcs as chips; tapping a chip searches catalogue.
- Related series and reading order links.
- Personal rating, notes and reading statistics.

Issue list:
- Show issue number, title, cover/date if available, read state, current page/progress, ownership, local file/download state and variant marker.
- Filters: All, unread, in-progress, read, owned, available locally, variants, annuals/specials.
- Sort by issue sort key, release date, cover date, store date or custom.
- Bulk selection and mark read/unread/download/add to list.
- Continue-reading button opens next eligible issue.
- Show gap/numbering irregularities as metadata, not fabricated missing issues. Only show missing counts when catalogue data is sufficiently complete.
- If a series contains multiple formats/editions, show an explicit Edition selector rather than intermixing all collected books and periodicals.

### 21.7 Issue detail screen / sheet

For each issue, support:
- Cover and issue display number/title.
- Series, publisher, imprint, release/cover/store date.
- Creators and role-based credits.
- Description, characters, teams, locations, story arc/event.
- Variant/printing details.
- File status: local, downloaded, remote source available or not available.
- Reading status and progress.
- Ownership/format/purchase notes.
- Personal rating, notes and bookmarks.
- Actions: Read/Continue, Mark Read/Unread, Add to Library, Download/Acquire, Add to List, Show Reading Orders, Open Source Page.

### 21.8 Reading order/event screen

- Event/arc title, publisher, description, release period and source attribution.
- Overall progress based on required entries; optional tie-ins can be excluded from completion denominator.
- Entry list ordered by curated order, with role chip: Prologue / Main / Tie-in / Epilogue / Optional / One-shot.
- Each entry displays its series and issue, cover, read state and availability.
- Filters: Main story only, unread only, publisher, character.
- “Start reading” opens first unread required issue.
- “Continue” opens next unread entry.
- User can reorder or customize personal copy; do not mutate shared provider order.
- A reading order item can point to a missing/unavailable issue and retain it as an order placeholder.

### 21.9 Downloads screen

- Queued / downloading / completed / failed tabs.
- Show issue, source, file size, progress, speed if meaningful and destination.
- Pause/resume/cancel/retry/remove downloaded file.
- Batch queue and concurrency setting.
- Verify downloaded archive signature/content type and file size; don't assume HTTP 200 is a valid comic archive.
- If a source provides per-page image URLs rather than an archive, allow caching page data only if source terms allow it and user explicitly chooses download/offline mode.
- Downloaded content must be available offline; remove download must not delete the library issue or tracking state.

### 21.10 More / profile screen

Contains:
- Statistics.
- Reading lists.
- Downloads (shortcut).
- Tracking integrations.
- Backup/restore.
- Sync/account.
- Settings.
- About, licenses and open-source acknowledgements.
- Diagnostics/export logs.

### 21.11 Settings screen groups

**General:** theme, AMOLED, dynamic color, language, startup route, confirm destructive actions, haptics, animations, reduced motion.

**Library:** display mode, preferred cover size, columns by orientation, show title, show badges, category tabs, counts, continue button, pull-to-refresh behavior, default sort, advanced filters.

**Reader:** default direction (LTR), page mode, fit mode, spread behavior, cover-first, split spreads, tap zones, gesture sensitivity, auto-hide controls, progress threshold, brightness, crop, page preload, cache budget, orientation, keep screen awake, volume buttons, page turn animation, reader background.

**Sources:** repositories, install policy, source auto-update, per-source preferences, network concurrency, timeouts, content warnings, external browser behavior, clear per-source cache.

**Downloads:** path/destination, Wi-Fi only, concurrency, auto-download rules, keep completed, delete after read policy (off by default).

**Tracking:** default series/issue state, ownership defaults, read completion policy, session history privacy, reread behavior, connected integrations.

**Sync:** sign-in, devices, sync now, last sync, paused state, merge rules help, per-data-category sync options.

**Backup:** manual export, automatic schedule (where possible), restore, last backup, include settings/list preferences.

**Privacy/security:** telemetry off by default, clear sensitive tokens, trusted source list, app lock (later), source warning policy.

**About:** version, build variant, changelog, licenses, repository/source credits, report issue diagnostics.

## 22. Appearance and design system

### 22.1 Visual direction

The application should look unmistakably Mihon/Komikku-inspired: restrained surfaces, cover-first visual hierarchy, compact but not cramped toolbars, category tabs, contextual menus, unobtrusive badges, selection overlays, adaptive navigation and an immersive reader. It must be our own product identity and use our own assets; do not copy logos, illustrations or proprietary brand assets.

### 22.2 Themes

P0:
- Follow system.
- Light.
- Dark.
- Pure AMOLED black.

P1:
- Accent seed color and predefined palettes.
- Material You/dynamic system color where supported.
- Optional cover-derived accent for series details and reader UI (Komikku reference); it must be subtle and not recolor cover art or reduce contrast.

P2:
- User-customized complete color palettes, preset theme gallery and per-series theme setting.

### 22.3 Layout tokens

Create a centralized token file (spacing, radius, card ratio, icon sizes, navigation heights, typography aliases, badge styles). Use Material 3 color roles and shape system. Avoid page-specific hard-coded color constants. Provide light/dark token previews and golden tests.

### 22.4 Cover components

Create reusable Flutter components:
- `ComicCover` (series/issue/edition artwork, placeholder, loading/error, semantic label).
- `LibraryCoverCard` (compact, comfortable, cover-only variants).
- `CoverBackdrop` (blur + gradient, only on detail screen; disable expensive blur when reduced motion/low-memory).
- `CoverBadgeGroup` (read/unread/progress/source/download/variant).
- `ContinueReadingButton`.
- `SelectedCoverOverlay`.

Cover ratios may vary by comic artwork and collected editions. Store natural dimensions and allow crop/fit policy. Default to cover crop with centered focal point but allow “show full cover” and panorama cover modes.

### 22.5 Reusable interaction components

- Search toolbar and search delegate.
- Category tab strip.
- Filter/Sort/Display bottom sheet with sections.
- Overflow menu patterns.
- Multi-select action bar.
- Empty/loading/error/retry states.
- Progress indicator and download badge.
- Metadata chip and clickable tag.
- Issue list tile and event entry tile.
- Reader top/bottom overlay.
- Source/repository row and trust-status panel.
- Confirm/danger dialog.

Do not build an over-generalized design system before real screens exist. Extract shared components after repeated patterns are established.

## 23. Source and catalogue network API contracts

### 23.1 Error model

All source/catalogue adapters must map failures into a typed model:
- `networkUnavailable`
- `timeout`
- `rateLimited(retryAfter)`
- `authenticationRequired`
- `authenticationFailed`
- `permissionDenied`
- `notFoundOrRemoved`
- `unsupportedCapability`
- `invalidResponse`
- `invalidManifest`
- `contentUnavailable`
- `unsupportedFormat`
- `archiveCorrupt`
- `archivePasswordRequired`
- `signatureUntrusted`
- `apiVersionUnsupported`
- `unknown` (with redacted diagnostic)

Keep a user-friendly message and a redacted developer diagnostic. Never expose authorization headers, cookie values, OAuth access/refresh tokens or signed download URL query secrets.

### 23.2 HTTP client requirements

- Separate Dio clients by trust boundary (catalogue, content source, backend) or use explicit interceptor scopes.
- Timeouts: connection, response and send separately; configurable per-source caps.
- Request cancellation tokens per search/source page/download.
- Limit response bytes for metadata APIs; use streaming to disk for large comic downloads.
- Per-host token bucket/concurrency cap; default one or two simultaneous requests per source until provider behavior is understood.
- Retry only idempotent GET requests on suitable network errors/5xx/429; never blindly retry POST/side effect requests.
- Honor `Retry-After`, `ETag` and `Last-Modified` where possible.
- Redact sensitive query strings and headers in logs.
- Validate redirect host and TLS; don't accept an untrusted cross-origin redirect silently for authenticated downloads.

### 23.3 OPDS behavior

Implement OPDS 1.2 support first:
- Parse Atom XML feeds.
- Parse acquisition links and content types.
- Parse navigation feeds and pagination links.
- Preserve link relation and MIME type.
- Handle feed self/next/first/last links and stable IDs.
- Identify comic acquisition formats from media type and filename/signature.
- Basic-auth/OAuth only if the user-configured server supports it; keep credentials per server.
- Show OPDS navigation catalog as a nested source browser.

OPDS 2.0 JSON support can follow. OPDS does not inherently mean a source is legal or safe; it is a distribution protocol. Source trust/terms remain a separate concern.

### 23.4 Komga/Kavita optional connectors

Treat Komga and Kavita as convenient optional remote servers, not required dependencies. The app should connect using user-provided base URL and account credentials/token, verify connectivity and available API capabilities, then map their series/books/read progress into the internal model. The user must never have to self-host one to use the app.

Connector acceptance:
- Browse remote libraries/collections/series/books.
- Search and open a book.
- Stream/download book where API permits.
- Read progress sync if API exposes compatible state.
- Handle server version differences.
- Keep server data identifiable and don't duplicate local records without external ID mapping.

## 24. Backend data model and API boundary

### 24.1 Supabase tables

The server stores user data, not the complete public comic catalogue in V1. Shared catalog data can remain provider-backed/cached locally until licensing and scale strategy are settled.

Candidate server tables:
- `profiles` (auth user id, profile settings, created_at).
- `devices` (device id, user id, label, platform, last_seen_at, sync cursor).
- `user_library_series` (user id, internal series UUID/external IDs, category, sort order).
- `user_issue_states` (user id, issue identity/external IDs, status, current page, progress, rating, ownership).
- `read_sessions` (user id, issue identity, start/end/duration/pages/device).
- `bookmarks` (user id, issue identity, page, note).
- `user_lists` / `user_list_entries`.
- `user_metadata_overrides` (entity type/id, field, value, version).
- `sync_events` (user id, device id, event id, entity type/id, operation, payload, server revision, created_at).
- `user_backups` (user id, object path, format version, size, checksum, created_at) if storing backups in Supabase Storage.

All rows with user data must include authenticated `user_id` and RLS. RLS policy pattern must restrict selects/inserts/updates/deletes to `auth.uid() = user_id`. Use least-privilege policies and test them with multiple users. Never trust the Flutter client to choose another user's `user_id`.

### 24.2 Edge functions

Use Edge Functions only for logic that must remain server-side (e.g. safe backup metadata processing, scheduled cleanup, rate-limited integration proxy if truly required). Do not proxy third-party comic downloads through Supabase without a concrete reason and authorization.

### 24.3 Catalogue API boundary

Use adapter interfaces so public catalogue provider selection can evolve. Avoid a private server-side “universal comic metadata API” until usage/licensing/operating cost are understood.

Potential future architecture: optional metadata cache service with provider attribution, rate limiting, deduplication and API key protection. This is not required for the first local release.

### 24.4 API keys and deployment

- Supabase anon key is public configuration protected by RLS; service role remains server-side only.
- Metron API tokens belong to the user; store only on device initially.
- GCD API rate/courtesy policy must be respected.
- Never embed personal provider tokens in the app binary, repository, issue screenshot or crash report.
- Provide a `.env.example` with placeholder names only; real secrets in ignored `.env`/CI secrets.

## 25. Security and privacy threat model

### 25.1 Sensitive assets

- User's comic archive/files and SAF URI grants.
- Source API tokens, cookies and authenticated download URLs.
- Native source APK code and signing identity.
- Supabase user data and sync events.
- User reading history/notes and personal collection data.
- Backups.

### 25.2 Threats and mitigations

| Threat | Required mitigation |
|---|---|
| Malicious source APK | Explicit trust step, signature verification, content-warning display, disable/uninstall, process privilege warning, no silent install |
| Compromised source repository | Pinned signer fingerprint, verify APK signature + checksum, signed index where feasible, update signer-change warning |
| Arbitrary source manifest | Schema validation, no eval, domain allowlist, bounded transforms/requests/timeouts |
| SSRF/internal network scan | Reject localhost/private IP for public remote sources by default; only allow user-entered local server in explicit LAN connector flow |
| Malicious archive | Zip Slip checks, file count/size/pixel limits, path normalization, no extraction outside app cache |
| XML entity expansion | Disable external entity/DTD resolution; bound XML size/depth |
| Decompression bomb | Expanded-size budget, compression ratio checks, cancel and isolate per file |
| Credential leakage | Secure storage, log redaction, backup exclusion, per-source cookie jar |
| Sync data leakage | Supabase RLS for every user-data table, least privilege and automated RLS tests |
| Account/device theft | Token revocation, device list, optional biometric app lock later |
| Corrupt backup | Manifest/schema validation, checksum, staged restore and rollback |
| Copyright artwork leakage | Store provenance/licenses; never bundle or redistribute cover images without a license |
| Telemetry privacy | Off by default, opt-in, never collect comic titles/reading activity by default |

### 25.3 Privacy principles

- No account required for local reading.
- No tracking/reading activity sent to an analytics provider by default.
- If telemetry is introduced, ask opt-in and send diagnostics without comic title, source URL, page content or tokens.
- Source requests may expose the user's IP to that provider; explain this in source settings.
- Keep reading history local unless sync is enabled.
- Provide export and deletion of cloud account data.
- Source repositories are user-controlled; the app does not guarantee content legality or safety of a third-party provider.

## 26. Performance, reliability and offline requirements

### 26.1 Performance targets (provisional, benchmark and adjust)

- Cold-start to interactive library: target under 2 seconds on a current mid-range Android device with an existing local database; measure actual devices.
- Cached page navigation: target visually immediate, no persistent blank frame; aim for smooth 60 fps scrolling on supported midrange hardware.
- Uncached page decode: show loading affordance and keep previous frame/placeholder visible; avoid UI isolate stalls.
- Library with 5,000–10,000 series: lazy rendering, SQL-backed query/pagination, no full-list widget construction.
- Import of a batch of 500 CBZ files: background scan with progress/cancel and partial failure recovery.
- Reader memory budget: profile decoded images and enforce cache cap based on screen resolution/device class.
- Source search: parallel request cap and cancelable debounce; never lock entire Browse screen while one source responds.

Targets are goals, not claims. Agent must benchmark and report measured results, device/model, build type, archive size, page dimensions and cache warm/cold state.

### 26.2 Offline behavior

Must work offline:
- Open local library and local files.
- Continue reading at saved page.
- Update reading status, ratings, notes, bookmarks and lists.
- Browse cached catalogue/series metadata.
- View downloaded issues.
- Queue sync operations and source updates.

Must degrade gracefully offline:
- Global catalogue search shows local/cached results and an offline indicator.
- Remote source tabs show source unavailable with retry; local source is unaffected.
- Sync queue remains pending and must not discard changes.
- Downloads show paused/waiting state.

### 26.3 Logging and diagnostics

- Structured logs with event type, feature, elapsed time and error category.
- No access tokens, cookies, full signed URLs, full archive paths or page bytes.
- Provide a user-generated diagnostic bundle with app version, platform, device, database schema version, source plugin versions, redacted failures and recent operations.
- User must preview diagnostics before sharing them.


# Part VII — Coding-agent operating instructions

## 27. Mandatory agent workflow

This document is the product contract. Before every task:

1. Read this file, relevant architecture/decision records and applicable code.
2. Inspect the repository tree, `pubspec.yaml`, Flutter/Dart version, platform setup, current branch, `git status` and `git diff`.
3. Identify current implementation state. Do not assume a blank repository, even if the task sounds like a new feature.
4. Check existing code and tests before adding dependencies or abstractions.
5. Write a short implementation plan for multi-file work. Identify affected features, data migrations, platform channels and tests.
6. Implement one vertical slice at a time. Do not generate the entire application in one enormous commit.
7. Run formatting, static analysis, unit/widget/integration tests relevant to the change and platform build checks.
8. Review the final diff for unintended changes, secrets, generated files, unfinished TODOs and broken localization.
9. Report what changed, decisions made, tests run and what could not be tested.

If any requirement is ambiguous, use the product decisions in this file. If the ambiguity changes user-visible behavior or database semantics, add an ADR under `docs/decisions/` and document the assumption in the implementation summary. Do not block on nonessential clarification; make a reversible, conservative choice.

## 28. Coding principles

### 28.1 General

- Use the latest compatible stable Flutter/Dart toolchain already supported by the repository. Avoid large SDK/dependency upgrades unrelated to the task.
- Follow Dart style, `dart format`, project lints and existing naming conventions.
- Prefer `final`, immutable domain objects and explicit return types on public APIs.
- Use descriptive names. Avoid abbreviations unless the domain convention is established (`CBZ`, `OPDS`, `ISBN`, `SAF`).
- Keep functions focused; split complex workflows into named steps.
- Comments explain why, not restate what the code does.
- No placeholder implementations that appear complete. Mark unimplemented capabilities clearly in UI and code.
- No dead code, fake networking, hard-coded test credentials or sample production content.
- Avoid broad `dynamic` usage outside untrusted JSON/XML parsing boundaries. Validate and map external values immediately.
- Prefer typed failures; never swallow exceptions silently.
- Keep UI strings localizable. Do not hard-code user-facing text in widgets.
- Use semantic labels and accessibility behavior for controls.

### 28.2 Feature architecture

- Presentation depends on domain abstractions, not Drift DAOs or Dio.
- Domain layer remains pure Dart where possible.
- Data layer implements repositories and provider adapters.
- Platform-specific code is isolated behind interfaces and platform adapters.
- `ComicSource` is a domain/API contract; a provider adapter may not modify the library/tracker database directly.
- Metadata mapping and issue matching are pure functions with unit tests.
- File import and archive parsing are services/use cases; no filesystem scan in a screen widget.
- Do not let a screen coordinate sync transactions or parse ComicInfo XML itself.

### 28.3 State management

- Riverpod providers expose repositories and services; Notifiers coordinate screen state.
- Use reactive Drift streams for library counts/list data.
- Use `AsyncValue` or typed sealed states for loading/error/data.
- Separate persistent state (DB/preferences) from transient view state (selection, dialog, text field).
- Avoid storing large archive bytes/pages in provider state.
- Use cancellation/disposal for network search and reader sessions.
- Don't create a global mutable singleton for user-specific data without an explicit reason.

### 28.4 Database coding

- Add a migration for every schema change; update DAOs/mappers and migration tests.
- Avoid destructive schema reset in production builds.
- Foreign keys on; transaction boundaries explicit.
- Test queries with duplicate series titles, duplicate issue numbers across runs and multiple variants.
- Keep local file path/URI references separate from catalogue records.
- Keep state transitions in domain services with tests (manual Mark Read vs progress update conflict).
- For large queries use SQL-side filtering/sorting and paginated streams.

### 28.5 Network/source coding

- All requests must go through an injected provider-specific client or network service.
- Apply timeout, response limit, cancellation and rate-limit rules.
- No network request from `build` or widget constructors.
- Parse JSON/XML to DTOs, validate fields, then map to domain models.
- Keep provider-specific quirks inside that provider adapter.
- Redact all sensitive values from logs and errors.
- Test pagination end-of-feed, duplicate results, empty responses, 401/403/404/429/5xx, malformed payload and cancellation.
- Do not add source/provider URL to the core app without an explicit task and terms review.

### 28.6 Reader coding

- Reader UI remains format-agnostic.
- Archive page indexing and image decoding must not run on the UI isolate.
- Always close archive/PDF/native resources on navigation, error and cancellation.
- Use bounded caches and explicit eviction.
- Persist progress independently from the render widget lifecycle.
- Keep bookmarks stable across layout mode changes by storing original page index.
- Double-page display must not alter underlying page numbering.
- Add tests for `cover first`, split spread, wide page, RTL and page seek.

### 28.7 Platform channel coding

- Use Pigeon for a typed bridge if available and appropriate; otherwise define a versioned MethodChannel/EventChannel protocol.
- Bridge DTOs must be plain serializable values. Never pass Kotlin implementation classes to Flutter.
- No synchronous heavy work on Android main thread.
- Use cancellation IDs for source browse/download calls.
- Handle native extension runtime unavailable on iOS/desktop with clear `unsupportedPlatform` capability state, not a crash.
- Keep channel method names, DTO versions and API compatibility documented in `docs/source-api.md`.

### 28.8 UI coding

- Every screen has loading, error, empty and content states where relevant.
- Keep the Mihon/Komikku information hierarchy and interactions; don't use random card-style Material templates that break consistency.
- No giant monolithic screen files. Extract feature-local widgets and providers.
- Use slivers/lazy lists for libraries, source listings and issue lists.
- Preserve scroll position across tab switches.
- Use platform adaptivity for phone/tablet; no fixed-width layout assumptions.
- Ensure buttons perform real actions; do not add decorative inert controls.
- Avoid inventing sample counts, progress or release dates in production UI.

### 28.9 Dependency management

Before adding/upgrading a package:
1. Check current pub.dev/docs and exact version.
2. Review license and platform compatibility.
3. Check maintenance/recent releases and open issues.
4. Check transitive native dependencies and package size.
5. Run `flutter pub get`, `flutter analyze`, relevant tests and Android build.
6. Update architecture/resource documentation if the package affects core decisions.

Do not add a RAR/native archive dependency until its library license is acceptable for the intended GitHub distribution and the test corpus passes on Android. Do not claim support for a platform not tested.

## 29. Repository rules and Git workflow

- Preserve the user's existing changes. Never reset, checkout-over or clean files you didn't create.
- Work on a feature branch when implementing a multi-commit task; do not commit directly to `main` unless explicitly requested.
- Do not push or create a PR unless the user explicitly requests it.
- Keep commits small and concern-specific when commits are requested.
- Commit messages are imperative and describe one behavior/change.
- Never add secrets, user comic archives, source credentials, signing keys, keystores or generated local database files to Git.
- Keep generated code only if the project convention requires it; don't hand-edit generated code.
- Add `CHANGELOG.md` entries for user-visible releases when release workflow is established.
- Respect upstream licenses on any adapted code. Do not copy Mihon/Komikku source code wholesale into the Flutter project. Behavioral inspiration and new implementation are preferred. If any source code is actually adapted, preserve required copyright/license notices and document exact origin.

## 30. Required verification commands

At minimum, run the equivalents that exist in the repository:

```bash
flutter --version
 dart --version
flutter pub get
 dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```

When native Android Kotlin source runtime changes:

```bash
cd android
./gradlew test
./gradlew assembleDebug
```

Use PowerShell equivalents on Windows. If a command cannot run due to missing Android SDK/device, report the exact limitation; do not claim the build passed. Do not disable lints/tests just to get green CI. Add widget/golden/integration tests for meaningful UI behavior and archive/DB tests for domain behavior.

## 31. Definition of done

A task is not complete merely because it compiles. It is complete when:

- Requested behavior is implemented and reachable in UI.
- Empty/loading/error/offline paths are handled.
- Existing user data is preserved.
- Database migrations are safe and tested.
- Source/file/auth errors are mapped to user-friendly states.
- Relevant tests pass.
- Android build passes for Android work.
- Performance impact is reviewed for reader/library/archive work.
- Accessibility labels and localization are included.
- No secrets or copyrighted comic content are committed.
- Documentation and changelog updated where applicable.
- Final message reports exact files/features changed, commands executed and any unverified behavior.

# Part VIII — Testing strategy and acceptance gates

## 32. Test pyramid

### 32.1 Unit tests

Domain rules:
- Series/issue/edition/variant identity and matching.
- Issue-number parsing/sorting (`-1`, `0`, `1`, `1A`, `1.5`, `Annual 1`, `#1000` and nonnumeric specials).
- Read-state transitions, completion threshold and reread sessions.
- Ownership state independent from read state.
- Event/reading-order completion with optional tie-ins.
- Metadata precedence and user override preservation.
- Sync merge rules and stale progress events.
- Source manifest schema validation and field mapping.
- OPDS feed parsing and next-link pagination.
- Natural page sorting and ComicInfo page mapping.
- Double-page pairing algorithm and cover-first logic.

### 32.2 Database tests

- Fresh schema creation.
- Every migration from prior version.
- Referential integrity and duplicate external IDs.
- Query ordering with large issue counts.
- Search and filter combinations.
- User state separate from catalogue record.
- Multi-transaction updates for read session + issue state.
- Backup export/import round-trip.

### 32.3 File/archive tests

Create a fixtures corpus with licensed/self-created sample data:
- CBZ with numbered filenames `1, 2, 10`.
- CBZ with ComicInfo.xml and explicit page list.
- CBZ with cover page role and double-page spread flag.
- Archive with nested folders and mixed casing.
- ZIP with hidden/macOS files and thumbnails.
- Corrupt central directory.
- Invalid image bytes with `.jpg` extension.
- Very large image dimensions.
- ZIP Slip path entry.
- Decompression bomb-like metadata/ratio fixture.
- Password-protected RAR and unsupported archive (if package supports).
- RAR4, RAR5 and multi-volume files when CBR becomes supported.
- PDF with mixed page dimensions, rotation and invalid PDF.
- Folder URI whose Android `content://` stream does not expose absolute path.

Never use commercial copyrighted comics as checked-in test fixtures. Create test page images or use verified public-domain material with explicit license/attribution.

### 32.4 Source/API tests

- Test fake source implementations through the same `ComicSource` interface.
- Mock network responses; no tests should depend on a live third-party source.
- Validate HTTPS and allowed host behavior.
- Test redirects, cookies, token redaction and per-source isolation.
- Rate-limit/timeout/cancel behavior.
- APK signature verification and trust changes in Android native tests using generated test keys only.
- Extension load failure does not disable other source integrations.
- Source API version mismatch shown as NotLoaded/incompatible.

### 32.5 Widget and golden tests

- Library compact/comfortable/cover-only/list on light/dark.
- Adaptive nav bottom/rail.
- Library category strip and selection action toolbar.
- Series detail phone/tablet layouts.
- Issue list states (unread/in-progress/read/owned/variant/downloaded).
- Source browser/repository management states.
- Reader overlays and page slider.
- Empty/error/offline state for main screens.
- Accessibility semantics for covers, badges and reader controls.

Golden tests must use local fixture data and deterministic font/image rendering. Do not rely on external images or network.

### 32.6 Integration / device tests

At least on Android:
- First launch and onboarding.
- Import a CBZ from Android file picker and SAF directory.
- Kill/restart app while in reader and resume at saved page.
- Revoke folder permission and ensure graceful reauthorization.
- Read issue offline and update status.
- Search/browse a fake test source.
- Install a signed test source APK from a test repository and reject wrong signer.
- Disable/uninstall source while preserving library entries.
- Add/remove issue from event reading order.
- Sign in/out and verify local data remains.
- Sync between two test devices or emulator instances.
- Restore a `.comicvault` backup with merge/replace preview.

## 33. Provisional acceptance criteria

The project is not “MVP complete” until at minimum:

### Local reader MVP
- User can import a valid CBZ and see it in Library.
- Import extracts ComicInfo metadata without corrupting the source archive.
- User can open and read all pages in correct order.
- User can change page mode/direction and return to the same logical page.
- Page progress persists across app close/reopen.
- User can mark read/unread manually.
- User can create and restore a backup of library/tracking metadata.
- Corrupt/malformed archives show an error and don't crash the app.

### Catalogue/tracker
- User can find/create a series and issue record even if no file exists.
- Multiple series runs with same title and identical issue numbers remain distinct.
- User can track series status and issue read status separately.
- User can track ownership independent of reading.
- User can create a custom reading list and complete an event order.
- External metadata IDs and provenance are retained.

### Third-party source capability
- User can add a repository, validate it, browse sources and enable/disable one.
- Browse and search work through a test source.
- Source failures do not break local reading/library.
- APK source trust and signer verification is explicit and tested before any APK extension is considered release-ready.
- OPDS source can browse and acquire a sample legal test publication.

### Cloud
- User can use app without account.
- When signed in, supported user state syncs across two clients.
- Outbox events are idempotent.
- Stale page progress cannot undo a manual Mark Read action.
- Source secrets and comic files are not uploaded as part of default sync/backup.

# Part IX — Milestone roadmap

## 34. Development sequence

Implement vertical slices. Avoid parallel development of multiple unfinished subsystems that cannot be integrated into a usable app.

### Milestone 0 — Repository foundation

Deliverables:
- Flutter project setup and selected compatible SDK.
- Feature-first skeleton, Riverpod, go_router, Drift and Material 3 theme tokens.
- Five-tab adaptive navigation with placeholder screens.
- GitHub Actions for format/analyze/test/debug build.
- CI test fixture setup and code-quality baseline.
- Root `AGENTS.md` (this file) and architecture ADRs.

Exit criteria: app launches on Android and navigates among five destinations; no feature placeholder is represented as complete.

### Milestone 1 — Local CBZ library and reader

Deliverables:
- Local file/folder import using appropriate Android SAF/file-picker adapter.
- CBZ/ZIP file identification and safe archive index.
- ComicInfo.xml parser and local metadata preview.
- Cover thumbnail generation and local file linking.
- Library compact grid, comfortable grid, cover-only grid and list views.
- Series detail with issue/file status.
- Paged single-page reader, LTR navigation, fit modes and simple page slider.
- Save/resume progress and explicit read/unread state.
- Local database migration, archive tests and reader integration tests.

Exit criteria: offline user can import and read a CBZ collection with correct ordering and persistent progress. No cloud account or metadata provider required.

### Milestone 2 — Reader polish and file interoperability

Deliverables:
- Continuous vertical mode.
- Landscape double-page mode and cover-first pairing.
- Double-page split, rotation, bookmarks, page picker.
- Crop/margin options and reader settings.
- Page cache, bounded preload and performance metrics.
- PDF support via validated `pdfx` adapter.
- CBR investigation and native/package proof-of-concept; only ship once tested with RAR4/RAR5/license review.

Exit criteria: reader feels responsive, configurable and stable on representative Android devices; unsupported archives fail gracefully.

### Milestone 3 — Comic catalogue and issue tracking

Deliverables:
- Publisher/imprint/series/issue/variant/edition domain model.
- Manual series/issue creation and matching UI.
- Import metadata matching and confidence explanation.
- GCD metadata adapter proof-of-concept after license/provenance validation.
- Issue states, series statuses, ownership, ratings, notes and read sessions.
- Series-level stats and next-unread logic.
- Creator/story arc navigation.

Exit criteria: user can track issues even without corresponding local files; different runs and variants are represented correctly.

### Milestone 4 — Reading orders, events and personal lists

Deliverables:
- ReadingOrder and entry roles.
- Event progress and required/optional tie-ins.
- Metron optional connector research/implementation if access terms and API allow.
- User-created reading lists with reorder and completion tracking.
- Issue detail and event screens.

Exit criteria: user can track a multi-series crossover with correct ordering and optional tie-ins.

### Milestone 5 — Browse and source engine

Deliverables:
- Browse tabs for Discover, Sources, Feed, Repositories.
- `ComicSource` Dart interface and fake/test provider.
- OPDS 1.2 support.
- Declarative source-manifest schema + validation.
- Repository add/refresh/remove UX.
- Android Kotlin source API module and Flutter bridge design/contract.
- Signed test APK extension installation/trust prototype.
- Source settings, rate limiting, global search and error isolation.

Exit criteria: user can add a test repository, browse source catalogs, open a series/issue and read an acquired legal test archive or remote page. Native source trust controls are test-verified before production release.

### Milestone 6 — External catalogue and remote libraries

Deliverables:
- GCD integration hardened, attribution and share-alike compliance.
- Metron optional user-token integration if permitted.
- Open Library edition/ISBN enrichment.
- Optional Komga/Kavita connectors.
- Artwork source/provenance UI.

Exit criteria: metadata comes from multiple adapters without provider IDs leaking into UI/domain logic.

### Milestone 7 — Sync, accounts and backup

Deliverables:
- Supabase auth optional sign-in.
- PostgreSQL schema and RLS.
- Local outbox/incremental sync and conflict resolution.
- Two-device sync tests.
- `.comicvault` manual export/import.
- Optional automatic cloud backup.

Exit criteria: local-only still works; sync handles offline edits and conflict cases without losing manual read-state changes.

### Milestone 8 — Advanced features and polish

Possible deliverables:
- Reading statistics and year-in-review.
- Barcode scanning and ownership inventory.
- Guided panel view / auto panel detection.
- Advanced search syntax, smart lists and filters.
- New release calendar/pull-list behavior where supported by legal/available metadata sources.
- User-created theme palettes.
- Desktop/tablet polish and other Flutter targets.
- Community lists/profile only if core reader is stable.

Exit criteria: feature should have user evidence and clear maintenance cost; don't add social/community features ahead of reader/source reliability.

## 35. Recommended first implementation task for an agent

When pointed at a new or existing repo, do not start by implementing all of Milestone 1. First inspect the repository and return a short implementation plan with:

1. Existing app structure and current implementation status.
2. Flutter/Dart and Android toolchain versions.
3. Existing dependencies and conflicts with this spec.
4. Gaps vs Milestone 0 and the first vertical slice.
5. Relevant platform/build blockers.

Then implement only the missing Milestone 0 foundation, or if the repository already has that, implement the smallest testable local CBZ vertical slice. Do not build cloud sync, remote sources or social screens before the local reader is working.

# Part X — Research references, unresolved decisions and glossary

## 36. Authoritative links to keep close

### Mihon / Komikku
- Mihon repository: https://github.com/mihonapp/mihon
- Mihon agent guide: https://github.com/mihonapp/mihon/blob/main/AGENTS.md
- Mihon library screen: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/library/LibraryTab.kt
- Mihon library components: https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/presentation/library/components
- Mihon reader viewer: https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/viewer
- Mihon reader loaders: https://github.com/mihonapp/mihon/tree/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/loader
- Mihon source API: https://github.com/mihonapp/mihon/tree/main/source-api/src/main/kotlin/eu/kanade/tachiyomi/source
- Mihon extension loader: https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt
- Komikku repository: https://github.com/komikku-app/komikku
- Komikku agent guide: https://github.com/komikku-app/komikku/blob/master/AGENTS.md
- Komikku change log: https://github.com/komikku-app/komikku/blob/master/CHANGELOG.md

### Reader/library products- Panels: https://www.panels.app/
- YACReader feature overview: https://www.yacreader.com/features
- YACReader release notes: https://github.com/YACReader/yacreader/releases
- ComicScreen: https://play.google.com/store/apps/details?id=com.viewer.comicscreen
- Perfect Viewer: https://play.google.com/store/apps/details?id=com.rookiestudio.perfectviewer
- ComicRack docs: https://www.comicrack.app/docs/
- League of Comic Geeks: https://leagueofcomicgeeks.com/
- CLZ Comics: https://clz.com/comics/mobile
- Komga: https://komga.org/
- Kavita: https://www.kavitareader.com/

### Catalogue and protocols
- GCD: https://www.comics.org/
- Metron: https://metron.cloud/
- Metron API: https://github.com/Metron-Project/metron/blob/master/api/README.md
- Open Library API: https://openlibrary.org/developers/api
- ComicInfo specification: https://github.com/anansi-project/comicinfo
- OPDS home: https://opds.io/
- OPDS specifications: https://specs.opds.io/

### Flutter / backend
- Flutter architecture guidance: https://docs.flutter.dev/app-architecture
- Flutter performance guidance: https://docs.flutter.dev/perf
- Riverpod: https://riverpod.dev/
- go_router: https://pub.dev/packages/go_router
- Drift: https://pub.dev/packages/drift
- archive: https://pub.dev/packages/archive
- pdfx: https://pub.dev/packages/pdfx
- RAR candidate: https://pub.dev/packages/rar
- file_picker: https://pub.dev/packages/file_picker
- Supabase Flutter quickstart: https://supabase.com/docs/guides/getting-started/quickstarts/flutter
- Supabase Auth architecture: https://supabase.com/docs/guides/auth/architecture

## 37. Unresolved decisions (must be investigated, not guessed)

These are genuine open decisions, not blockers to the local reader:

1. **Brand/name/logo:** product name and visual identity are not selected. Use neutral `Comic Reader` internal package name until user decides.
2. **Source extension compatibility:** decide whether to support Mihon-compatible APK ABI, a new ComicSource APK ABI, or both. Build a Kotlin proof-of-concept before promising ecosystem compatibility.
3. **APK install strategy:** Android private install vs OS package install has UX/security implications; prototype both only if needed. A user-facing trust model is mandatory.
4. **Source repository schema:** no universal repository index for a Western comic app exists. Define a versioned schema and publish JSON Schema + sample repo.
5. **GetComics adapter:** no stable public API/integration license established. Do not implement an official bundled adapter until terms/permission and technical reliability are reviewed. Community/user-provided adapters are still a separate source governance question.
6. **GCD API and reuse:** verify current API availability, rate limits and CC BY-SA obligations. Check cover license separately.
7. **Metron data reuse:** verify its terms/license for catalog caching and redistribution. Personal token integration is optional; do not hardwire it as global anonymous metadata service.
8. **RAR/CB7 native libraries:** validate license, platform support, memory use and format test corpus before committing.
9. **Supabase cost/retention:** define quota and backup retention once expected user base/usage is known. Local-only mode remains default.
10. **Non-Android extension support:** iOS cannot execute arbitrary third-party code under normal app-store constraints. Keep OPDS/manifest sources as portable solution; don't promise APK extension parity on iOS.
11. **Issue identity matching:** variants, printings and collected editions can be complex; validate against real GCD/Metron records before finalizing unique constraints.
12. **Cloud storage provider choice:** start with user-provided files/OPDS and optional server connectors. Add Google Drive/Dropbox/OneDrive native OAuth integrations only when user need justifies maintenance and provider OAuth verification.

## 38. Glossary

- **Series/run:** A distinct comic-book publication run; not necessarily unique by title.
- **Issue:** A single periodical issue within a series.
- **Variant:** Alternate cover/printing edition of an issue.
- **Annual/special/one-shot:** Special publication that may be associated with a series but should not be forced into regular numbering.
- **Edition:** A book/collection such as TPB, HC, omnibus or digital edition.
- **Story arc/event:** A narrative that may cross multiple series.
- **Reading order:** A curated sequence of issues/chapters across one or more series.
- **OPDS:** Open Publication Distribution System; a catalog/acquisition protocol for digital publications.
- **ComicInfo.xml:** Embedded metadata format commonly found in comic archives.
- **SAF:** Android Storage Access Framework; user-granted URI access to files/folders.
- **CBZ:** ZIP-compressed comic archive.
- **CBR:** RAR-compressed comic archive.
- **CB7:** 7-Zip comic archive.
- **Outbox sync:** Local event queue uploaded to cloud when network is available.
- **Metadata provenance:** Record of which provider/user/file supplied a field and under what license/source.

---

## 39. Final instruction to the coding agent

Build the local comic reader and library first. The main app must be excellent without a cloud account, metadata API, source repository or remote server. Then add the catalogue/tracker, followed by OPDS/HTTP sources and the Android APK extension bridge. Preserve the Mihon/Komikku interaction model while designing the underlying entities, reader controls and tracker around Western comics. Keep provider integrations replaceable, preserve user data, verify licenses and signatures, and never claim an integration works until the real feature has been built and tested.

**When in doubt, preserve local reading and tracking, preserve user data, and keep the provider/source dependency optional.**

# Part XI — GitHub distribution, source governance and release engineering

## 40. Distribution model

The intended primary distribution channel is GitHub Releases with direct Android APK downloads. Do not design product requirements around Google Play or Apple's App Store review process. The source repository may be public and the app may be installed manually by users.

This does not remove platform security constraints. Android still enforces package signing and user-controlled installation settings. iOS has no equivalent for arbitrary third-party APK-style source code; keep source support there limited to portable protocols and approved integrations.

### 40.1 Android build variants

Use at least:
- `debug`: application ID suffix for development, debug signing, test source repo fixtures allowed.
- `release`: production app ID, release signing, no mock providers or development menus.

Optional `profile` or `preview` only if there is a real distribution need. Do not create many product flavors prematurely.

Release package ID should be selected by the user/project owner before public beta. Until then, use a clearly marked placeholder application ID in project config and never publish a release with an accidental placeholder ID.

### 40.2 Release assets

Each GitHub release should include:
- Signed APK (universal or ABI split; choose after plugin/native library compatibility tests).
- SHA-256 checksum file.
- Release notes/changelog.
- Version/build number and minimum Android version.
- Source-code tag and Git commit SHA.
- License/attribution updates where relevant.

Do not store the Android signing keystore or passwords in the repository. Use GitHub Actions encrypted secrets or an external signing service. Back up signing key and recovery material securely; losing the key can prevent users from updating over an installed release.

### 40.3 GitHub Actions workflow

Required CI workflow on pull request/push:
1. Checkout repository.
2. Install pinned Flutter stable and Java/Android SDK toolchain.
3. `flutter pub get` with lockfile enforced.
4. Format check.
5. `flutter analyze`.
6. Unit/widget tests.
7. Android debug build.
8. Optional native Kotlin tests/build if extension runtime changed.
9. Upload test APK/build logs as CI artifact for debugging, not as public release.

Release workflow on version tag (`vX.Y.Z`):
1. Verify tag and clean commit.
2. Run all CI checks.
3. Build signed release APK.
4. Generate SHA-256 sums.
5. Generate software bill of materials/dependency license report if tooling allows.
6. Attach artifacts to GitHub Release.
7. Publish release notes.

Avoid exposing signing secrets to pull-request workflows from forks. Do not run untrusted PR code in a privileged signing job.

### 40.4 In-app update checks

An in-app GitHub Release checker is optional P2. If implemented:
- Check only the official repository configured by the project, with a user-visible update setting.
- Show version, changelog and release asset details.
- Verify APK signature matches the installed app before presenting/installing an update.
- Prefer Android package installer confirmation; do not silently replace the app.
- Handle GitHub API rate limits and network unavailability.
- Permit manual download from GitHub Releases.
- Never fetch executable updates from source repositories or third-party source addon feeds.

## 41. Source repository governance

A Mihon-like source ecosystem becomes a product and community project, not merely an HTTP client. Define governance before accepting public source repositories.

### 41.1 Repository listing policy

A source repository index should contain maintainer identity, repository homepage, contact/report URL, schema version and source entries. Each source entry should declare:
- source ID and version;
- supported app/source API version;
- language and publisher/category labels;
- platform support;
- capabilities;
- source website/homepage;
- code license and repository URL for native extensions;
- content warning;
- signature/checksum information where executable;
- optional terms/privacy notice.

No repository should be described as “officially verified” unless the project has a clear review procedure and meaning for that label. Use labels such as “user-added”, “community listed”, “project maintained” and “signer trusted” with precise meanings.

### 41.2 Source moderation and safety

- Provide report/remove/block controls.
- Maintain a denylist mechanism for known malicious or compromised repository signatures, with transparent reason/versioning.
- Keep a local quarantine state for failed signature, invalid manifest or suspicious permission declarations.
- Do not conflate content rating/age warnings with malware trust.
- Preserve source manifest and APK version in diagnostics to reproduce bugs.
- Community source repo addition is user-controlled; adding a repository does not automatically grant its code trust.

### 41.3 Terms and content provenance

The application should not host comic pages by default. However, “we host no content” or a disclaimer does not automatically resolve rights or liability. The project should:
- Document that users configure third-party content sources at their discretion.
- Avoid bundling copyrighted comics or cover art without rights.
- Avoid bypassing DRM, account restrictions, subscription paywalls or access controls.
- Follow source provider terms, rate limits and robots/API policies where applicable.
- Remove/disable a project-maintained adapter if the provider objects or terms prohibit integration.
- Keep local-file reading independent from source catalog availability.
- Provide an issue/reporting channel for rights-holder notices and security reports.

The application source code license is a separate decision from comic metadata/artwork/content licenses. The agent must not select a license on behalf of the project owner without explicit direction. Add a `LICENSE` once decided; until then, don't claim the repository is open source under a particular license.

## 42. Build and release acceptance criteria

A GitHub release is ready only when:
- Release APK installs on a clean supported Android device.
- Release APK can update an earlier build signed with the same key.
- No debug menus, fake data or test source repos are enabled by default.
- Source/API secrets and signing material are absent from app binary and Git history.
- File import and local reading do not require Google Play services.
- Release notes describe known limitations and breaking migrations.
- SHA-256 checksum can be verified.
- License/notice screen contains required third-party licenses.
- Source APK runtime is disabled or clearly marked experimental until signer/trust tests pass.

# Part XII — Architecture decision records

Use `docs/decisions/ADR-NNNN-title.md` for major changes. The following baseline decisions should be recorded when project bootstrap occurs.

## ADR-0001: Flutter Android-first, native source bridge

**Status:** Proposed baseline.

**Decision:** Build Flutter UI and shared Dart domain/data layers. Keep Android extension APK loading in a Kotlin module behind typed Flutter platform channels. Portable OPDS and declarative HTTP sources remain cross-platform.

**Reason:** Mihon extensions are Android APKs loaded through Android package/classloader mechanisms; Flutter AOT does not provide a cross-platform arbitrary Dart plugin mechanism.

**Trade-off:** There are two implementation languages and platform-specific source features. This is preferable to pretending APK-style extensions can run unchanged on iOS/desktop.

## ADR-0002: Local-first storage

**Status:** Proposed baseline.

**Decision:** Drift/SQLite is required and must be the authoritative local store. Backend is optional.

**Reason:** Reader must work offline and without accounts.

**Trade-off:** Sync needs an explicit event/outbox architecture, not just remote CRUD calls.

## ADR-0003: Separate catalogue, content and tracker

**Status:** Proposed baseline.

**Decision:** Metadata providers, content sources and tracker backend are separate domain interfaces.

**Reason:** GCD/Metron do not necessarily distribute page content; source archives may lack rich catalogue data; the tracker should survive provider changes.

## ADR-0004: Western comic issue identity

**Status:** Proposed baseline.

**Decision:** Series/run, issue, variant/printing and collected edition are different concepts. Preserve display issue number as text.

**Reason:** Reboots, annuals, variants and numbering overlap make manga-style title+chapter number identity unsafe.

## ADR-0005: No arbitrary downloaded Dart execution in initial app

**Status:** Proposed baseline.

**Decision:** Portable source plugins are declarative HTTP/OPDS manifests. Android APK extensions are separate native runtime. No downloaded Dart bytecode/eval.

**Reason:** Flutter AOT and platform security constraints; downloaded code needs a clear trust model.

## ADR-0006: Metadata provenance and artwork licensing

**Status:** Proposed baseline.

**Decision:** Every third-party metadata/artwork record retains provider/source/license provenance; artwork is handled separately from metadata.

**Reason:** GCD data license and cover-image rights differ; provider API availability does not equal redistribution permission.

---

## 43. Final scope guardrails

Prioritize in this order:

1. Local comic reading must be reliable.
2. Library management must feel close to Mihon/Komikku.
3. Series/issue tracking must correctly model Western comics.
4. Sources and third-party repositories must be flexible and isolated.
5. Metadata enrichment and events make the tracker valuable.
6. Cloud sync/backups make the personal library portable.
7. Community features and advanced automation come later.

Do not let:
- a single content website dictate the architecture;
- a single metadata provider dictate the database IDs;
- source APK failures affect local content;
- cloud account requirements block local use;
- publisher or edition assumptions flatten issue variants;
- beautiful library UI conceal a slow/unreliable reader;
- a large set of settings delay a working first vertical slice.

The goal is a coherent ecosystem. Every feature must strengthen the core loop:

**Discover or import a comic → identify its series and issue → add it to a personal library → read it → track progress/ownership → continue through a run or event → sync/backup the personal collection.**
---

# PART XIII — UPSTREAM IMPLEMENTATION RESEARCH ADDENDUM

> Research snapshot: 14 December 2026. This records repository-grounded findings and product adaptations. It is not a claim that every line of every upstream repository has been exhaustively audited. These are large, active codebases; inspect current production code, tests, history and issue discussion for the exact subsystem before depending on it.

## 44. Scope, evidence and research method

Repositories inspected:
- Mihon: https://github.com/mihonapp/mihon
- Komikku: https://github.com/komikku-app/komikku
- Mihon website/docs: https://github.com/mihonapp/website
- Keiyoushi repository index: https://github.com/keiyoushi/extensions
- Keiyoushi extension source: https://github.com/keiyoushi/extensions-source
- Yūzōnō extension source fork: https://github.com/yuzono/tachiyomi-extensions

Comic product references:
- Panels: https://www.panels.app/
- YACReader: https://www.yacreader.com/
- Komga: https://komga.org/
- Kavita: https://www.kavitareader.com/
- CLZ Comics: https://clz.com/comics/mobile
- League of Comic Geeks: https://leagueofcomicgeeks.com/
- Grand Comics Database: https://www.comics.org/
- Metron: https://metron.cloud/

Evidence priority: current source and tests; repository agent/contributor docs; PR diffs/reviews/linked issues/commits; official README/docs; secondary community material. A README feature list is not implementation proof. A merged PR is not proof of physical-device testing. Always distinguish shipped behavior, intended behavior, roadmap and inference.

## 45. Mihon architecture and module boundaries

Current Mihon Gradle settings expose a modular Android/Kotlin application. Main modules include:
- app: Android composition, screens, view models, navigation, workers, extension lifecycle and application wiring;
- domain: domain models, use cases/interactors and repository contracts;
- data: concrete persistence/repository implementations;
- core:common: networking, security, storage and shared utilities;
- core:archive: archive reading/writing primitives;
- core:metro: dependency injection/runtime wiring;
- core:navigation: navigation integration;
- core-metadata: metadata parsing;
- source-api and source-local: extension-facing source contract and built-in local source;
- presentation-core and presentation-widget: reusable presentation and launcher widget;
- i18n and icon modules: localized strings and shared icon assets;
- telemetry: optional telemetry;
- baseline-profile: startup/runtime performance support.

The exact module list changes; settings.gradle.kts and dependency declarations are authoritative.

Architecture lessons:
- UI must not own SQL or source-network implementation.
- Domain use cases express behavior through repository interfaces.
- Data implementations own persistence and mapping.
- Source DTOs are compatibility-boundary types, not the entire app domain.
- Reuse presentation components only where behavior is genuinely shared.
- Keep app composition separate from feature implementation.

ComicShelf must preserve Flutter presentation/domain/data/platform boundaries. Drift/SQLite is the local source of truth. Kotlin is reserved for Android-specific capabilities such as SAF and package/classloader operations. Never leak extension objects or source DTOs into catalogue/tracker persistence.

References:
- https://github.com/mihonapp/mihon/blob/main/settings.gradle.kts
- https://github.com/mihonapp/mihon/blob/main/AGENTS.md
- https://github.com/komikku-app/komikku/blob/master/AGENTS.md

## 46. Mihon source API and lifecycle

The current source-api Source contract exposes stable unique ID, name, language, latest-update capability, source-specific filters, paginated popular/latest/search, update retrieval with independent detail/chapter flags, and ordered page-list retrieval. Newer core operations are suspend functions. Deprecated RxJava methods remain for compatibility. CatalogueSource is deprecated in favor of Source directly. Update models can contain metadata and related-title information, so the host must apply returned fields intentionally.

ComicShelf adaptation:
- Define comic-native source capabilities for series search/listing, series details, issue listings/details, issue page stream or archive download, related series and source health.
- Support cursor pagination as well as numeric pages.
- Keep source ID and provider-native IDs separate from catalogue IDs.
- Use typed failures: unsupported capability, authentication, rate limit, timeout, parse failure, provider unavailable, removed source and content unavailable.
- Do not render Latest when a source does not support it.
- Cancellation and timeout behavior must be consistent in browse, refresh and reader.
- Source metadata must not overwrite user edits without field-level provenance and explicit policy.

Reference: https://github.com/mihonapp/mihon/blob/main/source-api/src/main/kotlin/eu/kanade/tachiyomi/source/Source.kt

## 47. Extension manager, loader and trust model

Mihon's extension manager is a lifecycle system, not a download list. The manager/loader:
- discovers installed extension packages using Android package feature/metadata;
- distinguishes system-installed/shared APKs from app-private extension APKs;
- reads package, version, extension library/API version, source class/factory, name and content warning;
- rejects unsupported extension API/library versions;
- inspects signing certificates and compares them with trusted repository signing identities;
- prompts before loading an unknown signer;
- creates a delegate-last class loader and instantiates source implementations;
- retains valid unchanged loaded instances across reloads;
- reconciles installed, available and not-loaded states;
- merges listings from multiple repositories while respecting package and signer identity;
- serializes full reloads with install events so a reload cannot discard a concurrent install;
- re-evaluates load decisions when trust/content-warning preferences change;
- records individual extension failures without making the whole app unusable.

It supports shared Android package installs and private APK files in app storage. Private replacement uses a staged file and rename, checks version downgrade and signing continuity, then notifies the manager.

Security requirements:
- APK signature trust identifies a signer; it does not prove code is safe.
- An extension runs with host-app privileges and is not sandboxed.
- A package name alone is not identity; include signer fingerprint and repository origin.
- Adding a repository must not silently trust a new signing key.
- Validate API compatibility, package identity, warning and capabilities before loading.
- Keep extension crashes isolated from local library and reader.
- Provide uninstall, disable, update, quarantine and revoke-trust controls.
- Include repository, manifest, package/version and signer in diagnostics.
- Portable OPDS/declarative HTTP providers remain distinct from executable APK extensions.

References:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/ExtensionManager.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt
- https://mihon.app/docs/faq/browse/extensions

## 48. Keiyoushi and Yūzōnō extension ecosystem

### 48.1 Published repository index

Keiyoushi separates its published index/site from the extension-source monorepo. Its repository branch publishes index.pb, index.json, minified JSON and repository metadata. repo.json identifies the v2 index URL and signing-key fingerprint. The JSON index includes repository identity/contact, signing key, extension package, APK/JAR/icon URLs, extension library compatibility version, extension version code/name, content warning and one or more source records with stable source IDs, names, language and homepage.

The protobuf index is the compact native artifact; JSON is useful for inspection/tooling. Do not assume generated JSON is the canonical schema.

References:
- https://github.com/keiyoushi/extensions
- https://github.com/keiyoushi/extensions/blob/repo/repo.json
- https://github.com/keiyoushi/extensions/blob/repo/index.json

### 48.2 Source monorepo structure

The Keiyoushi extension source repository includes:
- src/<language>/<extension>: individual source implementations;
- lib-multisrc: shared implementations for families of similar websites;
- lib: reusable libraries/helpers;
- core: extension runtime/framework support;
- common: shared build/source utilities;
- compiler: metadata/extension compilation support;
- stub: compile/test stubs;
- lint-rules: project lint rules;
- template: extension templates;
- gradle: convention plugins/version catalogs/build logic;
- .github/workflows and .github/scripts: CI, signing, release and index publication.

Gradle dynamically includes extension modules and shared libraries. Contributors can select modules for local builds. The contributor guide recommends blobless sparse clones because the monorepo is large.

### 48.3 Current authoring rules are version-sensitive

The current Keiyoushi AGENTS.md and CONTRIBUTING.md warn against stale Tachiyomi patterns:
- source classes extend KeiSource, not HttpSource directly;
- source identity/name/language/base URL are generated from Gradle source DSL via KSP;
- old SourceFactory patterns are obsolete; multiple source blocks declare multiple sources;
- mirror/custom base URL preferences are generated, not handwritten SharedPreferences;
- deeplinks use the Gradle DSL;
- serializable DTOs use regular classes where required by bytecode rules;
- use shared keiyoushi.utils for requests, JSON/protobuf, dates, GraphQL and WebView work;
- inspect lib and lib-multisrc before duplicating helpers;
- use ext-bootstrap.py to scaffold modules;
- lint each touched Android module, including shared modules.

These exact rules are not copied into ComicShelf. The lesson is to version our own source API, supply scaffolding/templates/shared helpers and enforce compatibility with tests.

References:
- https://github.com/keiyoushi/extensions-source/blob/main/AGENTS.md
- https://github.com/keiyoushi/extensions-source/blob/main/CONTRIBUTING.md
- https://github.com/keiyoushi/extensions-source/blob/main/settings.gradle.kts

### 48.4 Build and publication workflow

The extension source pipeline builds APK/JAR artifacts, signs them, generates the repository index and publishes index artifacts to the separate repository branch. Publication purges jsDelivr caches. Signing material is CI secret material and is removed during cleanup. Yūzōnō describes periodic automated merges from Keiyoushi plus fork-specific changes.

ComicShelf requirements:
- Separate source implementation from published index hosting.
- Generate indexes from build metadata; never hand-edit generated indexes.
- Build, validate and sign artifacts before publishing the index.
- Ensure every index URL points to an existing compatible artifact/icon.
- Publish schema/API compatibility and migration policy.
- Use immutable versioned artifacts and checksums.
- Preserve the last known-good index if refresh fails.
- Show refresh time, failure reason and retry.
- CI validates duplicate IDs/package names, missing assets, malformed URLs, API compatibility, signature and warning metadata.

References:
- https://github.com/keiyoushi/extensions-source/blob/main/.github/workflows/build_push.yml
- https://github.com/keiyoushi/extensions-source/blob/main/.github/scripts/publish-repo.py
- https://github.com/keiyoushi/extensions/blob/repo/repo.json
- https://github.com/yuzono/tachiyomi-extensions

## 49. Komikku fork discipline and feature lessons

Komikku identifies itself as based on Mihon and TachiyomiSY. Its AGENTS.md marks code ownership: unmarked code is Mihon/base; SY blocks use SY markers; Komikku additions use KMK markers. Localization is separated into upstream, SY and Komikku modules. This makes upstream synchronization and ownership reviewable. ComicShelf does not need origin markers everywhere, but borrowed subsystems require provenance and license records.

Komikku-specific features worth studying:
- source recommendations/suggestions;
- hidden categories;
- cover-derived theme colors and custom palettes;
- bulk library actions and source/language badges;
- multi-source feeds and saved searches;
- grouped update entries and update notifications;
- two-way tracker progress sync;
- fast browsing for large libraries;
- advanced library search, exclusions and quoted terms;
- click tag for local search / long-click for global search;
- merging duplicate entries across sources;
- drag-and-drop sorting;
- range selection for migration;
- source search and content-warning filters;
- visible update-error queue and migration away from failing sources;
- explicit list of entries about to be updated;
- feed backup/restore/reorder;
- progress banners and reader control docking.

Do not blindly reproduce adult-content-specific features. Model content warnings and age controls explicitly.

Komikku engineering rules also emphasize feature branches, formatting plus full build gates, physical device testing for UI behavior, translation ownership, changelog entries, explicit upstream provenance and avoiding speculative abstractions.

References:
- https://github.com/komikku-app/komikku/blob/master/README.md
- https://github.com/komikku-app/komikku/blob/master/AGENTS.md

## 50. Reader performance and recovery

Mihon's reader history shows that reader quality depends on parallel page loading, preloading next pages/chapters, Wi-Fi-aware load-ahead, image caching, archive parsing, moving blocking work off the main thread and recoverable page-level errors.

ComicShelf rules:
- Reader routes use stable content/session identity, never a transient list index.
- Separate page discovery, byte loading, decoding and rendering.
- Bound network and decode concurrency; never launch unbounded work for every page.
- Prioritize current page, adjacent pages, then configurable lookahead.
- Cancel stale work when issue/session changes.
- A failed page shows page-level error and retry; it must not blank the reader or silently advance progress.
- Retry must re-enter the normal loader/decode path and discard stale failed cache state.
- Cache keys include stable content identity and transform/size parameters.
- Keep cover thumbnails separate from reader-resolution cache.
- Bound archive extraction and memory use.
- Preload based on memory, page dimensions, network, settings and battery.
- Persist page/spread/scroll position at checkpoints, on exit and lifecycle pause; not every animation frame.
- Handle corrupt archive, unsupported format, zero pages, missing image, decode failure, revoked permission, insufficient space and cache failure distinctly.
- Never mark read until the state transition commits.
- Test on a physical low/mid-range Android device.

References:
- https://github.com/mihonapp/mihon/blob/main/CHANGELOG.md
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/ui/reader/viewer/webgpu/WebGpuViewer.kt

## 51. Background jobs, concurrency and progress

Mihon uses WorkManager for long-running library updates and backup/restore. The restore worker validates input URI/options, runs foreground with progress notification, performs blocking work on IO, distinguishes cancellation from failure, logs exceptions, reports errors, returns a worker result and clears progress notification in finally. Unique work names/policies prevent duplicate work. The restore coordinator computes total work, uses atomic progress, collects per-item errors thread-safely, writes an error log, invalidates affected caches and coordinates category/settings/source/library restorers. Library update workers avoid competing manual/scheduled work and use retry/failure results.

Komikku adds progress banners and update-error management. Its PR history includes fixes for restore progress races, duplicate notifications, batching/concurrency and worker lifecycle.

ComicShelf requirements:
- Every long-running operation has job ID, state machine, cancellation, progress and typed terminal result.
- Define duplicate-tap behavior: reject, queue, deduplicate or replace.
- UI observes one source of truth; no separate optimistic status that drifts from worker state.
- Distinguish retryable network/rate-limit failures from permanent parse/schema/permission failures.
- Backoff with jitter only for retryable background network work; never silently replay destructive actions.
- Progress counters are concurrency-safe and bounded by total.
- Cancellation cleans temp files and closes SAF streams/HTTP responses.
- Clear progress UI in finally/terminal state.
- Store bounded diagnostics with operation ID, item/provider, stage, exception type, safe message and timestamp.
- Never log credentials, cookies, tokens, signed URLs, private paths or comic bytes.
- A bad item can be skipped only when consistency contract permits; atomic operations roll back.
- Test duplicate start, cancellation, retry, process death, concurrency, partial failure and cleanup.

References:
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/data/backup/restore/BackupRestoreWorker.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/data/backup/restore/BackupRestorer.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/data/library/LibraryUpdateWorker.kt
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/data/backup/create/BackupCreateWorker.kt

## 52. Error handling, logging and diagnostics

Upstream patterns include log priorities, exception logging at worker boundaries, user-facing notifications, per-extension not-loaded states, page-level retry UI and restore error logs. Separate the technical diagnostic from the user-facing message.

ComicShelf rules:
- Use a central error taxonomy, not ad hoc string matching.
- Domain errors are typed and actionable; UI maps them to localized messages.
- Catch exceptions only at boundaries where recovery is possible; add context and preserve cause/stack.
- Never blanket-catch and silently return empty success.
- A mutation has an explicit commit point; UI reflects committed database state.
- If a transaction fails, roll back. If it commits but a later cache/UI refresh fails, report refresh failure separately and reload committed state; do not falsely claim the write failed.
- Include operation, entity, stage and correlation ID in logs.
- Prefer IDs over personal collection titles in diagnostics.
- Keep diagnostic retention bounded and provide user-controlled export/clear.
- Telemetry is optional/disclosed; local reading cannot depend on it.
- Retry only idempotent operations; destructive replay needs confirmation.
- Test error UI/logging, not just successful return values.

### 52.1 Category creation failure reported during device testing

The owner reports category creation shows a Flutter red error screen, but the category exists after restarting. This could indicate a database write commits before a later UI/state refresh or navigation step throws; the observation does not establish the root cause.

Before changing code:
1. Reproduce and capture full Flutter exception/stack plus Android logcat around the action.
2. Trace dialog/form -> use case/repository -> Drift DAO -> state provider/notifier.
3. Determine whether insert transaction commits before exception.
4. Inspect ID generation, unique constraints, default category rules, position/order calculation and reactive query emissions.
5. Check stale/null assumptions and list mutation during iteration.
6. Add regression test proving immediate UI state without restart.
7. If write committed but refresh failed, reload from DB and report refresh separately.
8. Verify create, rename, reorder, hide/show, delete, assignment and restart.

Do not suppress the red screen with broad catch. Persisted data proves a write succeeded, not that the whole interaction succeeded.

## 53. Backup, restore and integrity

Mihon's restore separates decoding, coordination and specialized restorers. It supports selective restoration of categories, preferences, extension stores, source preferences and library entries; tracks source names for missing extensions; reports progress; collects failures; writes an error log; and invalidates relevant caches after success.

Komikku's PR history demonstrates backup/restore is a concurrency-sensitive migration workflow, not simple serialization: progress races, notification duplication, batching, hidden-content preferences and cloud/WebDAV integrations have required ongoing changes.

ComicShelf PR #20 implements metadata-only export:
- versioned .comicvault ZIP with manifest and JSON datasets;
- one SQLite read transaction for consistent snapshot;
- per-dataset SHA-256 checksums;
- row/archive bounds;
- local-file associations keyed by content SHA-256 without exporting SAF URI or absolute path;
- excludes comic/page bytes, credentials, OAuth tokens and sync transport state;
- strips source URL user-info/query/fragment;
- Android SAF ACTION_CREATE_DOCUMENT output;
- restore is explicitly unavailable in that slice.

PR #20 is merged. GitHub review/comment endpoints returned no comments or review submissions. Its checklist marked Flutter format, analyze, tests and Android debug build complete; physical Android SAF export verification was unchecked. Do not claim physical picker verification based on CI.

Restore must:
- inspect ZIP directory and reject traversal, duplicate paths, unexpected entries, excessive entries, compression bombs and oversized data;
- validate manifest schema/version, datasets, checksums, counts and references;
- stage and validate before writes;
- show preview, duplicate/conflict counts and impact;
- require explicit Merge or Replace; never silently wipe;
- use transaction/staged swap with rollback;
- define ID remapping and duplicate matching per entity;
- relink missing local files by content hash;
- never restore SAF grants, absolute paths, credentials, tokens, cookies or page bytes;
- selectively restore settings, protecting device-specific choices;
- report imported, skipped, merged, conflicting and failed records;
- test corrupt archive, checksum/version errors, duplicate records, missing references, cancellation and rollback.

References:
- https://github.com/WickedWhisperer/ComicShelf/pull/20
- https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/data/backup/restore/BackupRestorer.kt

## 54. Issues, pull requests and review practices

Examples inspected:
- Komikku issue #980 reports search failure for titles containing apostrophes. It compares another client using the same source, and records exact app version, Android version, device and expected/actual behavior. This is a good bug-report pattern: isolate app behavior from provider behavior and include an exact reproduction.
- Komikku PR #2031 documents preserved preference keys/defaults, upstream-pick provenance, affected callers, API compatibility, overlapping PRs, migration impact and exact validation commands. It reports build/format/unit tests and explicitly says device testing was not done.
- Komikku PR #2022 is a draft coordination thread marked do-not-merge; not every PR-shaped artifact is a code change.
- Komikku's tracker/OAuth and repository PR history shows authentication, source trust, backup, download concurrency and lifecycle changes often cross subsystem boundaries.

ComicShelf PR descriptions and bug reports must include exact app build/commit, Android/device version, steps, expected/actual, sanitized logs, schema/API impact, tests run, tests not run and known limitations. Inspect overlapping PRs before editing shared files. Never claim device verification if only tests/build ran.

References:
- https://github.com/komikku-app/komikku/issues/980
- https://github.com/komikku-app/komikku/pull/2031
- https://github.com/komikku-app/komikku/pull/2022

## 55. Mihon website/docs repository

Mihon website is a separate VitePress documentation/site repository, not an Android app module. Its root includes website content and site/deployment configuration. Keep ComicShelf docs similarly separated:
- README: purpose, current status, install/build quick start;
- AGENTS.md: authoritative architecture invariants, implementation rules and acceptance criteria;
- docs/research: evidence-based research and links;
- docs/decisions: ADRs;
- docs/features: user journeys and behavior contracts;
- docs/troubleshooting: reproducible diagnostics;
- changelog: user-visible changes.

Keep docs synchronized with shipped behavior. Mark roadmap as planned; never describe placeholders as implemented.

Reference: https://github.com/mihonapp/website

## 56. Western-comic apps: capabilities manga readers do not fully model

Panels is a reading-first visual/reader reference for Apple platforms. Study reader ergonomics, page handling, collection browsing and polish; do not treat it as an Android source architecture.

YACReader, Komga and Kavita are useful references for server-backed libraries, folder scanning, metadata matching, per-user reading progress, collections/reading lists, OPDS/client integration and desktop/server/mobile separation. They are optional interoperability references, not a requirement to make ComicShelf a self-hosted server.

CLZ Comics reveals collector workflows often missing from reader apps:
- barcode identification, including barcode extensions distinguishing variants;
- cover recognition as alternate cataloging workflow;
- variant, creator, plot, character and key-issue information;
- personal fields: storage box, purchase price/store/date, grade, grading company, slab certification, signatures and notes;
- separate collections (physical/digital, different owners, sold/for-sale);
- custom fields, wish list, pull list/NCBD and missing-issue discovery;
- sorting/grouping by series, issue, storage, grade, creator and value;
- cloud backup/sync and collection sharing.

Do not require paid price data. Leave schema room for user-owned collection data, acquisition history, condition/grade, storage, barcode, variant/printing identity, key issue notes and custom fields. Separate read state from ownership: a user can own unread comics, read borrowed comics, own multiple copies, or have physical and digital copies.

League of Comic Geeks and comic release-tracking services are useful references for series/issue tracking, pull lists, weekly new-comic releases, reading lists, variants, publisher solicitations and event/crossover order. A release calendar should distinguish on-sale, cover and publication dates; model delayed/cancelled solicitations, variants, #1 issues, pull-list membership and wish/owned state. Never infer chronology solely from issue number.

References:
- https://clz.com/comics/mobile
- https://clz.com/comics/mobile/whatsnew/2024/07/03/v9-4-pull-list-feature-has-been-completed-revamped-and-is-now-called-ncbd
- https://clz.com/comics/mobile/whatsnew/2025/11/20/v10-5-one-by-one-mode-for-adding-comics-by-barcode
- https://leagueofcomicgeeks.com/

## 57. Product decisions derived from this research

1. Keep five Mihon-style top-level destinations; nested Browse separates discovery, sources, feed and repository/extension management.
2. Library is an interaction system: category paging, search, filter/sort, display modes, bulk selection, badges, empty/loading/error states and large-library performance.
3. Build source health/error management: retry, disable or migrate away without losing catalogue/tracking records.
4. Model source capabilities explicitly. Local, OPDS, declarative HTTP and APK extension sources do not provide identical operations.
5. Treat reader as a performance-critical subsystem with independent loader/cache/preload/retry/session tests.
6. Separate library membership, reading progress, ownership, physical/digital copies, wish list and pull list.
7. Add collector fields incrementally; do not block the reader/library foundation.
8. Reading orders are first-class: ordered issues across series, placement notes, event membership, alternate/user-customized orders.
9. Add release-calendar/NCBD features after core reader/library.
10. OPDS and declarative HTTP are first-class portable adapters, not placeholders for Android APKs.
11. Do not promise Mihon APK ABI compatibility without a proof-of-concept and license/technical review.
12. Provider failure must not delete local files, catalogue records, tracker state or reading history.

## 58. Current ComicShelf status and priorities

PR #20 implements metadata-only export, not restore. Physical SAF export verification was not checked in its validation record. Owner device testing reports:
- app opens directly into Library; no initial theme-selection screen;
- no Mihon-style backup-folder setup (acceptable for now);
- category creation displays Flutter red error screen, but category exists after restart;
- most other destinations/features are placeholders;
- Mihon/Komikku visual direction is working well.

Theme/onboarding and backup-folder differences are deferred UX decisions, not regressions unless requested. Category creation is a high-priority reliability defect because UI reports failure after a persistent side effect. Follow Section 52.1.

Priorities:
1. Reproduce and fix category creation exception with immediate-state regression tests.
2. Inventory placeholders and label them accurately in roadmap/UI.
3. Finish local reader vertical slice and physical-device performance/recovery checks.
4. Complete library management behavior before expanding Browse.
5. Verify SAF export physically; implement restore only with preview, validation, explicit merge/replace and rollback.
6. Implement OPDS/declarative HTTP foundations before APK extension runtime.
7. Add comic-native issue tracking and reading orders.
8. Add collector/release-calendar enhancements after core reader/library.

## 59. Research maintenance

For future upstream-dependent tasks:
- inspect exact current source, tests and migrations;
- inspect recent commits and relevant issue/PR discussions;
- record upstream commit/date when a compatibility decision depends on it;
- distinguish Mihon base, TachiyomiSY inheritance and Komikku-specific code;
- check extension API/library and repository schema versions;
- distinguish implementation from roadmap/marketing;
- cite exact upstream sources when adapting behavior;
- respect license/attribution and do not copy substantial code without review;
- update this addendum when upstream changes materially affect decisions.

This guide is not a substitute for reading the code being changed.


### 48.5 Detailed CI publication pattern observed in Keiyoushi

The current extensions-source build_push workflow uses a prepare/build/publish pipeline rather than one monolithic Gradle command:
- triggers on main changes (with documentation-only paths excluded) and supports a manual full-rebuild input;
- finds the last successful CI base commit so incremental builds only rebuild changed modules;
- generates build matrices and deletion lists, splitting large workloads into bounded chunks;
- builds and lints shared core/library modules and runs unit tests where applicable to warm/validate shared dependencies;
- builds extension chunks in parallel with pinned GitHub Actions, Java and Gradle actions;
- injects signing material only in the build job, uploads short-retention APK/JAR/source-info artifacts, and removes the signing keystore in an always-run cleanup step;
- mirrors source after build completion;
- publishes only when there are changed artifacts or deletions and the build has not failed/cancelled;
- checks out main and the separate repo branch, runs the publisher, commits generated index/assets, pushes the repo branch and purges CDN caches.

ComicShelf adaptation: do not copy this pipeline's complexity before there are enough providers to justify it. Do copy the separation of prepare/build/validate/publish, bounded parallelism, incremental builds, pinned actions, secret isolation, cleanup, generated-index validation and publishing the index only after artifacts are ready.

Workflow reference: https://github.com/keiyoushi/extensions-source/blob/main/.github/workflows/build_push.yml

### 48.6 Yūzōnō fork automation

Yūzōnō's extension source fork publishes a repository index independently from its source branch, uses a build workflow and an automated cherry-pick/merge workflow, and documents periodic synchronization from Keiyoushi (every six hours in its README). Some extensions add Komikku Suggestions compatibility. Its published index is hosted from a separate manga-repo repository branch and uses a different index URL from Keiyoushi.

ComicShelf adaptation: if maintaining a downstream/community source fork, document its upstream sync cadence, conflict policy, fork-only patches, provenance and repository signing identity. Do not imply a fork's index is interchangeable with the upstream index without verifying schema, signer and compatibility.

References:
- https://github.com/yuzono/tachiyomi-extensions
- https://github.com/yuzono/tachiyomi-extensions/blob/main/AGENTS.md


# Part XIV — Mihon source-code audit and Komikku-only additions

## 60. Audit scope, revisions and evidence rules

This section records a source-oriented audit of Mihon and a provenance-filtered audit of Komikku. It guides ComicShelf implementation decisions; it does not make ComicShelf a Kotlin/Android fork.

Audited snapshots:
- Mihon: mihonapp/mihon, branch main, tree commit 2cf5477dd03632af1ba30b5a1a5da0dfaedb8637 (2,144 tracked tree entries; tree not truncated).
- Komikku: komikku-app/komikku, branch master, tree commit d8119342ea88d3f6fc3269d6e90460c4c40f1dfc (3,124 tracked tree entries).
- ComicShelf target: WickedWhisperer/ComicShelf, branch main.

The full repository trees were enumerated. Architecture-critical source, schema, reader, provider/source, extension, backup, worker, workflow, test, contributor and fork-provenance files were inspected. This is a broad subsystem audit, not a claim that every source file, historical commit, pull request or issue was read line by line. No upstream build, test suite, emulator session or physical-device run was executed as part of this inspection. Findings distinguish observed implementation from ComicShelf recommendations.

Before implementing against upstream behavior, reopen the exact source at the then-current revision. Branch heads, source APIs and build tooling change. A path alone does not prove that behavior remains current.

Pinned references:
- Mihon tree: https://github.com/mihonapp/mihon/tree/2cf5477dd03632af1ba30b5a1a5da0dfaedb8637
- Mihon contributor instructions: https://github.com/mihonapp/mihon/blob/2cf5477dd03632af1ba30b5a1a5da0dfaedb8637/AGENTS.md
- Komikku tree: https://github.com/komikku-app/komikku/tree/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc
- Komikku contributor instructions: https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/AGENTS.md
- Komikku known-issues ledger: https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/ISSUES.md

## 61. Mihon architecture: preserve boundaries, not Android implementation details

Mihon is a mature Android/Kotlin application with Jetpack Compose UI and a deliberately separated multi-module Gradle build. Its current module map is:

| Module | Responsibility observed in source | ComicShelf interpretation |
|---|---|---|
| app | Android composition, navigation, UI, lifecycle, worker entry points, extension install and platform integrations | Flutter app shell, routes/screens, platform adapters and background-task orchestration |
| domain | App-owned models, repository contracts, interactors/use cases and business rules | Pure Dart domain models, repository interfaces and use cases |
| data | SQLDelight repositories, row mapping and database adapters | SQLite/Drift data sources, repositories, migrations and mappings |
| source-api | Source interfaces and source-facing models | Provider contracts and normalized provider DTOs |
| source-local | Local filesystem source | Local CBZ/CBR/CB7/ZIP/PDF/EPUB and folder adapter |
| core:archive | Archive and EPUB primitives | Isolated archive/document readers |
| core:common | Shared networking, cache, storage and utilities | Shared HTTP, cache, file and concurrency utilities |
| core:metro | Dependency graph/injection | Explicit Flutter composition root; do not copy Metro |
| core:navigation | Navigation abstractions and Navigation 3 | Flutter navigation policy and route ownership |
| presentation-core, presentation-widget | Shared UI components/widgets | Reusable widgets/design system |
| core-metadata | ComicInfo and other metadata parsing | ComicInfo parser and metadata adapters |
| i18n | Localized strings | App localization |
| telemetry | Optional telemetry | Optional privacy-reviewed diagnostics |
| baseline-profile | Android performance profile | Platform-specific startup work only if needed |

Mihon uses an included Gradle build for convention plugins and a version catalog. Current Mihon uses Metro dependency injection and Navigation 3; Komikku's older Injekt/Voyager arrangement is not the current Mihon architecture.

**ComicShelf rule:** translate the boundaries to Dart/Flutter; do not transplant Mihon's Kotlin packages, Compose, Metro, Gradle conventions, Android Activity lifecycle or WorkManager classes. Widgets must not own SQL queries or source networking. UI state controllers coordinate use cases; use cases depend on repository interfaces; repository implementations own storage/network adapters. Provider code must not import Flutter widgets.

Avoid both extremes: do not put the whole app in one service/controller, and do not create interfaces for trivial functions. Introduce abstractions around real boundaries: local storage, remote provider, reader document, HTTP client, database repository, background work, backup format and tracker.

Reference: Mihon settings.gradle.kts, app/domain/data/source-api/source-local, core:metro and gradle/build-logic/src/main/kotlin.

## 62. Domain, repository and UI-state flow

Observed Mihon pattern:
1. A screen collects state and sends user intent to a ViewModel/screen model.
2. The ViewModel invokes a domain use case.
3. The use case applies business rules and calls a repository contract.
4. A data repository uses SQLDelight queries, maps rows to domain models and exposes one-shot or reactive results.
5. A successful write is reflected through the query stream used by the UI; the screen does not guess database state.

Mihon's library ViewModel combines categories, favorite manga, tracker/filter preferences, selection state and other inputs. Search is debounced; expensive grouping/filter/sort transformations are moved away from the UI thread; final state is exposed as a reactive stream. UI collection is lifecycle-aware.

**ComicShelf rules:**
- Use app-owned immutable domain models for comic, issue/chapter, series, category, collection, reading history, bookmark, source/provider and download.
- Keep provider response DTOs separate from persisted domain objects; convert at the provider boundary.
- Keep use cases narrow and named by user action/business operation: create category, reorder category, mark issue read, resolve next issue, fetch pages, enqueue download, export backup, restore backup.
- A screen controller exposes coherent loading/empty/content/error/operation state. It must not mix optimistic local mutations with persisted state in a way that leaves the screen inconsistent.
- Prefer repository streams for DB-backed screens. A successful write is reflected through the query stream used for initial rendering.
- Keep side effects explicit and testable. A widget must not call raw SQL, write files, issue HTTP requests or mutate another screen's controller.
- Model expected failures as typed results or domain errors. Log original exceptions with context. Never return fake success to hide an exception.
- Preserve cancellation semantics: a cancelled screen/request stops work; an expected provider failure becomes an error state, not cancellation of an unrelated parent task.
- Move expensive grouping/sorting off the UI isolate when measured necessary; do not spawn an unbounded isolate per item.

The ComicShelf category red-screen issue must still be diagnosed from its Flutter exception and stack trace. Mihon's category code is a tracing reference, not proof of ComicShelf's root cause. Persistence followed by a red screen shows a later stage failed; it does not identify which stage.

Relevant Mihon files: ui/library/LibraryViewModel.kt, ui/library/LibraryTab.kt, CreateCategoryWithName.kt and CategoryRepositoryImpl.kt.

## 63. SQLite schema, invariants, migrations and ordering

Mihon's SQLDelight schema is query-centric. Schema definitions are under data/src/main/sqldelight/tachiyomi/data/; versioned migrations are under data/src/main/sqldelight/tachiyomi/migrations/.

Observed behavior:
- A system category has a reserved stable ID and database rules prevent its deletion.
- Category order is unique. Insert computes the next order in SQL, rather than trusting a UI-calculated index.
- Reordering is transactional. Current order values are first moved to a temporary negative range, then final contiguous positions are written. This avoids collisions with a unique order constraint during reorder.
- Manga identity is unique by source plus remote URL. Chapter identity is unique by manga plus remote URL. Foreign keys cascade where child rows should not survive their parent.
- Chapter insertion treats duplicate (manga_id, remote_url) as a non-fatal conflict instead of failing a whole batch.
- Manga/chapter columns separate remote/source-provided information, user-owned values and locally computed state. Source refresh must not erase reading progress.
- Category membership is many-to-many, not a comma-separated field.
- DB configuration enables foreign keys, a busy timeout and WAL with a multiple-reader/single-writer model. Reader connection count is adjusted for low-RAM devices.
- Migrations can rebuild tables and dependent views while preserving IDs and user state.

**ComicShelf rules:**
- Define unique identity constraints in SQLite, not only Dart validation. UI validation improves feedback but cannot prevent concurrent duplicate inserts.
- Use foreign keys and deliberate ON DELETE behavior. Test cascades for categories, issues, pages, downloads, trackers and history.
- Make category ordering writes atomic. Use a transaction and temporary/offset order range if order is unique. Do not update rows sequentially to final positions if intermediate positions can collide.
- Generate IDs/next order in persistence, not in two concurrent UI requests using MAX(order)+1.
- Distinguish provider metadata from user metadata and local state. Refresh may update title/description/cover/status/issues, but must not silently overwrite notes, reading progress, collection state or manual overrides.
- Treat migrations as production data transformations. Test from every supported schema version with populated fixtures; verify row counts, IDs, foreign keys, custom metadata, categories, history and bookmarks.
- Rebuilt/renamed tables require handling dependent indexes, triggers, views and foreign keys.

References: Mihon category.sq, manga.sq, chapter.sq, manga_category.sq, DatabaseBindings.kt, DatabaseAdapter.kt, CategoryRepositoryImpl.kt, migration 22.sqm and CI task verifySqlDelightMigration.

## 64. Source/provider contract and the local library source

Mihon's source abstraction separates app source contracts from network implementation. The contract exposes stable source identity, language/capabilities and suspend operations for popular/latest listing, search, manga detail/update and chapter page-list retrieval. Paginated results contain manga plus explicit hasNextPage. Source-facing models are mapped into app domain models at the boundary.

HttpSource offers HTTP-oriented shared machinery, but the source code itself warns that a base class should not limit every provider. Legacy Rx methods remain for compatibility; current APIs use suspend functions. ComicShelf should define/version its own provider contract instead of accidentally attempting binary compatibility with Tachiyomi extensions.

Mihon's local source is more than a folder picker. It uses a filesystem abstraction over selected storage locations; handles directory-backed series, supported archives and EPUB; filters hidden/non-content entries; supports browse/search and latest-by-modification; manages local covers; and reads ComicInfo XML plus legacy metadata, including issue fields and scanlator/translator data. Its file format is an explicit Directory/Archive/Epub sum type with unknown-format errors.

**ComicShelf rules:**
- A provider contract contains stable ID, name, language/region, capabilities, pagination, identity, detail/update, chapter/page resolution and cancellation.
- Missing capabilities must not crash catalogue UI. Use explicit availability/fallback behavior.
- Preserve a lightweight provider identity/stub for library records whose provider is unavailable. Missing provider must not make saved records, covers or reading history inaccessible.
- Normalize URLs/IDs at the boundary. Persist stable provider ID plus remote series/issue identity; title is not identity.
- Treat provider HTML/JSON as untrusted and unstable. Isolate a failure to that provider/item.
- Local storage must use platform document access abstractions. Persist durable document identity/URI and metadata, not transient absolute paths.
- ComicInfo parsing must tolerate absent/unknown fields and malformed XML, execute in bounded IO work and never block Flutter UI.
- Keep local archive readers independent from network readers; both may implement a shared ComicDocument contract.

References: source-api Source.kt and HttpSource.kt; source-local LocalSource.kt, Format.kt and LocalSourceFileSystem.kt; core-metadata ComicInfo.kt.

## 65. Extension discovery, installation and trust boundaries

Mihon's extension system has distinct stages:
1. Fetch/decode a repository/index.
2. Normalize available package metadata.
3. Discover installed packages from Android package metadata/private extension files.
4. Inspect extension metadata and API compatibility.
5. Evaluate trust against package, version and signing identity.
6. Load/reload extension sources.
7. Register sources and persist stub metadata so library items remain identifiable if the extension disappears.

The store service supports protobuf, JSON, gzip and legacy index formats, including index indirection. Metadata includes repository signing key/contact, package name, APK URL, icon, version/API version, content warning and source IDs/names/languages/home URLs/mirrors. The manager exposes installed/available/loaded/not-loaded states, waits for initial source loading, serializes reloads and observes trust/store changes. The installer stages the APK, checks signing identity against repository metadata and delegates final install to Android package installation/user confirmation.

**Security boundary:** signature verification establishes publisher identity according to the trusted key. It does not prove code is safe and does not sandbox it. Executable extensions run within the host app.

**ComicShelf rules:**
- Do not implement arbitrary executable Flutter/Dart plugin APKs as an early source feature.
- Build declarative HTTP/JSON/HTML provider definitions first, with constrained capabilities, request/parse limits, timeouts and per-provider error isolation.
- An executable plugin proposal requires a separate threat model, explicit user trust UX, key rotation/revocation, API compatibility policy, permissions, auditability and uninstall lifecycle. Explain signing is not sandboxing.
- Keep provider catalogs distinct from artifacts. Index records should define package/provider identity, version, compatibility, source identities, warnings, artifact hashes/signatures and publisher contact.
- Stage downloads to temporary files; validate size/hash/signature/metadata before atomic promotion. Never activate partial files or trust only HTTP 200.
- Rebuild active-provider map atomically after install/removal. Do not leave stale IDs in memory.
- Keep source stubs/library records after provider removal. Missing provider means online refresh unavailable, not delete the user's collection.

References: ExtensionManager.kt, ExtensionLoader.kt, ExtensionInstaller.kt, Installer.kt, PackageInstallerInstaller.kt, TrustExtension.kt, ExtensionStoreService.kt, NetworkExtensionStore.kt and AndroidSourceManager.kt.

## 66. Reader architecture: chapter/document loading is not the viewer

Mihon separates reader state coordination, chapter loading, page loading and viewer/rendering.

Observed flow:
- ReaderViewModel receives manga/chapter IDs, saves current chapter/page through saved state, loads manga/source/chapter data and exposes reader state/events.
- It builds a filtered/sorted chapter sequence and keeps references to current, previous and next chapters.
- ChapterLoader selects a concrete loader: downloaded, local directory, archive, EPUB, HTTP source or explicit missing/unsupported-source error.
- PageLoader owns page-list acquisition, page loading, retry, selection notification and resource recycling.
- Viewer implementations consume pages and handle presentation/navigation; pager and webtoon do not own source or archive logic.
- Reader state restores chapter/page after process death. Progress writes are serialized and delayed while the user rapidly turns pages; chapter completion is saved immediately.
- Next-chapter preload starts after current online pages reach Ready/Error, so it does not steal bandwidth from visible chapter.
- Incognito mode suppresses reading history/progress persistence.
- Download-ahead, duplicate handling, remove-after-read and downloaded-only behavior are session policies, not image-widget responsibilities.

HttpPageLoader owns an IO supervisor scope and a map of in-flight jobs by page index. It prioritizes the selected page, then nearby pages, and gradually expands rolling chunks. With load-ahead disabled it uses a small window; with it enabled it can continue farther. Page jobs are claimed atomically to prevent duplicate downloads. A retry waits for the prior attempt so stale status cannot overwrite the new attempt. Cache eviction and failed pages return to queue. Page-turn cancellation resets the page to queued rather than permanent error. Loader disposal cancels its scope and caches page-list information. Archive loader verifies image entries, sorts naturally and closes the archive reader on recycle.

**ComicShelf rules:**
- Keep ComicDocument as a source-neutral contract; keep local archive, downloaded and remote implementations separate behind it.
- Keep ReaderSessionController responsible for session/chapter/page state and progress. The widget renders page states and reports navigation; it does not resolve sources or write progress.
- Model page states explicitly: queued, resolving, downloading, decoding, ready, failed, cancelled/evicted.
- Prioritize visible page then a small bounded neighbor window. Expand prefetch after visible content is safe.
- Use bounded workers and bounded caches. Do not launch an unrestricted task per page.
- Every job has an owner/session identity and cancellation token. An old chapter callback must not mutate a new session.
- A retry must not race the previous request. Join/cancel safely or reject stale results with attempt tokens.
- Cancellation returns the page to a retry-eligible state and is not shown as a network failure.
- If a cache entry is evicted, the reader knows it must fetch/decode again.
- Save progress at settled-page, completion, chapter-transition and session-exit boundaries. Serialize writes so delayed older saves cannot overwrite newer progress.
- Respect Wi-Fi/data-saver prefetch preferences; offline reading remains first-class.
- Clean up archive handles, streams, calls, decoder resources and subscriptions on close.
- Restore chapter/page after process restart, validating the target still exists.
- Test RTL/LTR pager, continuous vertical/webtoon, dual page, long images, corrupt archives, missing chapter, offline cache, retry, rapid flinging, transitions, process death, rotation and memory pressure.

Do not implement every Mihon reader option before ComicShelf is stable. First deliver page loading, navigation, progress persistence, cancellation, cache eviction and cleanup; add gestures, dual-page logic, filters and alternate renderers later.

References: ReaderViewModel.kt, ChapterLoader.kt, PageLoader.kt, HttpPageLoader.kt, ArchivePageLoader.kt, Viewer.kt, ReaderActivity.kt and ReaderPreferences.kt.

## 67. Downloads and library updates: concurrency is a product policy

Mihon's library update worker separates periodic/manual jobs, uses unique work names/tags, prevents duplicate manual runs and applies network/Wi-Fi/charging/battery constraints. It filters by category include/exclude, completion/unread state, fetch window and update strategy. It groups work by source, limits concurrent source groups (five permits in the inspected snapshot), and processes manga sequentially within a source. This controls pressure on each provider while allowing concurrency across providers.

It rechecks library membership before updating. Individual failures are recorded while other items continue. Progress is surfaced via notifications; failures are grouped by source/message into a report. Newly found chapters are queued, but downloads begin after the library update pass; source comments say simultaneous update and download requests can make sites more likely to block the user.

The downloader is a singleton queue service with observable queue state, a mutex around start/stop/edit, restored persistent queue, cancellation-aware lifecycle and free-disk checks. A separate WorkManager worker supervises network/Wi-Fi eligibility and worker cancellation. Queue manager and worker have distinct responsibilities.

**ComicShelf rules:**
- One download queue owner, not independent download loops in list items/screens.
- Persist queue state so downloads can resume after process termination.
- Serialize queue mutations and guard simultaneous start/stop/cancel.
- Enforce per-host/provider and global concurrency limits, disk/cache limits and backoff.
- Distinguish queued, active, paused, waiting for network, failed/retryable, completed, cancelled and removed.
- Mark complete only after bytes are written, closed and validated. Prefer unique temp paths and atomic rename.
- Recheck library membership/user intent before committing asynchronous results.
- Continue past a single item/provider failure; provide useful error summaries.
- Avoid starting mass downloads during a large refresh unless provider policy permits.
- Make Wi-Fi-only, charging, battery and manual/scheduled policies explicit.
- Put WorkManager/Android scheduling behind a platform adapter; a Dart timer is not a reliable background scheduler.

References: LibraryUpdateWorker.kt, DownloadWorker.kt, Downloader.kt and DownloadManager.kt.

## 68. Backup, restore and migration integrity

Mihon's backup is an application-level interchange format, not a raw SQLite copy. The creator streams compressed protobuf entries; metadata is written afterward. The reader can scan metadata/count, skip unused fields or decode entries one at a time, avoiding a single giant in-memory library object. The decoder distinguishes gzip/protobuf from unsupported JSON input and wraps malformed/truncated reads as invalid-backup errors. A validator checks missing source and tracker identities.

Backup/restore use worker lifecycle and foreground progress. Restore counts work, records individual errors, writes a diagnostic error log, uses explicit restorers and invalidates derived download cache after library restore.

**ComicShelf rules:**
- Keep .comicvault or future backup format versioned with manifest, explicit schema version, checksums, stable IDs and validation.
- Stream large exports/imports. Do not create huge JSON objects or duplicate media bytes in RAM.
- Include durable user data: series/issues, categories, collections, reading progress, bookmarks, notes, trackers, provider IDs and selected preferences. State exclusions explicitly.
- Never include auth secrets, OAuth tokens, passwords, temporary cache, ephemeral SAF paths or comic bytes unless a separate explicit media-backup feature exists.
- Restore requires preview/options, file type/version/checksum/limit validation, provider-ID mapping, duplicate detection and per-record result reporting.
- Use transactional chunks or staged restore with rollback/recovery. Do not leave a half-restored library silently.
- Remove unsynced fields from incoming records before applying them. Do not overwrite local fields that the user excluded from sync/restore.
- Rebuild derived caches only after the data transaction succeeds.
- Keep an error report with item identity and cause.

Important: ComicShelf PR #20 implements metadata-only .comicvault export. It is not Mihon's .tachibk format. Restore is separate and not implemented in that PR slice. Do not claim restore is complete until preview, validation, staged writes/rollback and tests exist. Physical Android SAF behavior must be checked on a device.

References: Mihon BackupCreator.kt, BackupStream.kt, BackupDecoder.kt, BackupFileValidator.kt, BackupCreateWorker.kt, BackupRestoreWorker.kt and BackupRestorer.kt.

## 69. Mihon CI, tests and release workflow

The inspected Mihon .github/workflows/build.yml runs on pull requests and pushes to main. It uses pinned action SHAs, dependency review for PRs, the JDK from .github/.java-version, Gradle setup/cache, spotlessCheck, testDebugUnitTest, verifySqlDelightMigration and assembleRelease -Pdist=ci. It uploads the arm64 release APK and obfuscation mapping.

The inspected .github/workflows/release.yml runs on v* tags and only on the canonical Mihon repository. It builds signed universal and ABI-specific APKs plus a FOSS APK, then creates a draft GitHub release from those artifacts.

Mihon's contributor instructions ask contributors to run ./gradlew check, not disable checks, and test behavior/UI on a device or emulator through affected paths and edge cases. That instruction belongs to Mihon, not a command to run against ComicShelf. Mihon's test tree contains focused tests for backup streaming, download provider, migrations, cache behavior, chapter recognition, missing chapters, library flags, fetch intervals and release lookup. These targeted tests do not replace end-to-end device testing.

**ComicShelf rules:**
- CI must cover Dart formatting, static analysis, unit/widget tests, DB migrations and Android debug/release builds.
- Add integration coverage for local file/SAF, archive parsing and reader lifecycle where plugin mocks cannot validate the real platform.
- Keep a migration fixture for each released schema. Upgrade a populated database, not only an empty one.
- Test repository contracts/use cases including duplicate/conflict and DB failure paths.
- Test providers with saved fixtures: malformed responses, missing fields, pagination boundaries, HTML changes and timeouts.
- Test page cache eviction, cancellation, retry, stale completion and bounded prefetch.
- Upload test reports, APKs and symbol/mapping artifacts.
- Pin GitHub Actions by immutable SHA; minimize permissions; separate build and signing; keep secrets from untrusted fork PRs.
- Build the artifact users will install. A debug build is not release validation.
- Report which checks ran and which device checks did not. Compilation alone is not tested.

References:
- https://github.com/mihonapp/mihon/blob/2cf5477dd03632af1ba30b5a1a5da0dfaedb8637/.github/workflows/build.yml
- https://github.com/mihonapp/mihon/blob/2cf5477dd03632af1ba30b5a1a5da0dfaedb8637/.github/workflows/release.yml
- Mihon AGENTS.md Verification section.

## 70. Komikku provenance: only KMK-marked behavior is a Komikku addition

Komikku is a fork containing Mihon plus substantial inherited TachiyomiSY/EXH code. Its own AGENTS.md defines markers:
- Mihon base code generally has no fork marker.
- SY arrow markers identify TachiyomiSY-derived blocks.
- Older EXH markers also identify inherited EXH/TachiyomiSY lineage.
- KMK arrow markers identify Komikku-authored additions.
- Komikku translations belong in i18n-kmk/KMR. Do not casually edit upstream MR or inherited SYMR resources.

A path existing in Komikku but not at the same path in Mihon is not proof of a Komikku-authored feature. Layouts/framework generations differ, and fork-only paths include inherited SY/EXH systems. This audit treats page previews, recommendation/batch search systems, MangaDex/EXH behavior, metadata tooling and several source/category/tag/security tools as inherited unless a specific behavior is explicitly KMK-marked.

Komikku retains older Injekt/Voyager patterns while audited Mihon main has moved to Metro/Navigation 3. Use Komikku to understand explicit Komikku additions and maintenance, not as preferred source for current Mihon architecture.

When borrowing an idea:
1. Find its exact implementation and KMK markers.
2. Check associated model, schema, use case, preferences, migration, backup and UI.
3. Inspect tests and ISSUES.md.
4. Check dependency on inherited SY/EXH behavior and third-party source APIs.
5. Re-design for ComicShelf's Dart architecture; do not mechanically port Kotlin classes.
6. Record provenance/licence before copying. Prefer an independent implementation of the design idea.

Reference: https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/AGENTS.md

## 71. Verified Komikku-only additions: feed behavior and management

The basic feed/saved-search foundation is inherited. These additions are explicitly marked KMK in the inspected files:
- Feed ordering via ReorderFeed: serializes reorder with a mutex, obtains global/source feed list, moves the selected feed, writes order values and returns unchanged/success/internal-error.
- Long-press feed action dialog.
- Searchable source selector for adding feeds, matching source name or ID.
- Long-press manga selection and bulk favorite behavior in feed cards.
- Popular fallback when a source does not support latest updates.
- Dedicated preference to hide already-favorited/library manga from feed results.
- Shared Dispatchers.IO.limitedParallelism(1) for feed source requests in the inspected implementation. The source comment ties this trade-off to an upstream Mihon performance issue; it does not mean every ComicShelf request must be globally serial.
- Feed fetch catches Throwable to protect against extension-thrown Error, logs an Error stack and makes the affected feed empty. ComicShelf must not copy broad catching as a universal pattern; catch provider failures at the provider boundary and preserve cancellation/fatal-error semantics.

The feed table already has ordering fields; Komikku adds ordered queries/partial updates and the use case. Apply the same transactional/order invariants if ComicShelf adds reorderable feeds, using ComicShelf's own data layer.

Potential later ComicShelf use: optional discovery feed, latest/popular/saved-search entries, user ordering, searchable provider picker, bulk card actions and hide-in-library. This is a discovery enhancement, not a prerequisite for the core reader.

Relevant Komikku files: ui/browse/feed/FeedScreenModel.kt, presentation/browse/FeedScreen.kt, domain/source/interactor/ReorderFeed.kt, data/sqldelight/.../feed_saved_search.sq.

## 72. Verified Komikku-only additions: WebDAV and synchronization correctness

Komikku adds WebDAV as a sync transport (SyncService.WEB_DAV) alongside inherited SyncYomi/Google Drive. Its WebDavSyncService uses configurable URL/folder, Basic HTTP authentication and 30-second timeouts. Conditional requests:
- GET uses If-None-Match with stored ETag; HTTP 304 means remote data has not changed.
- PUT uses If-Match with fetched ETag to avoid blindly overwriting a changed remote file.
- HTTP 412 is surfaced as a sync conflict.
- A new ETag is stored after successful update.

Limitation: the inspected implementation stores WebDAV username/password in app preferences and does not establish that those preferences are encrypted. ComicShelf must use platform-secure credential storage, never log credentials and require HTTPS by default. ETags reduce lost updates; they do not solve every multi-device merge conflict.

Explicit KMK sync additions:
- Add feed configuration to backup/sync as BackupFeed, protobuf field number 610, leaving existing wire numbers intact.
- Restore feed definitions with deduplication; reuse equivalent saved searches or create them, then associate feed rows.
- Include feed data in outgoing/incoming sync.
- Apply remote non-favorite/removal state when library-entry sync is enabled.
- Strip chapters/tracking/history/custom metadata from incoming records when the receiving device has those sync categories disabled.
- Strip private app/source preferences when private-settings sync is disabled.
- Compare favorite state even when normal record version is unchanged.
- Preserve remote favorite-modified timestamp when applying synchronized library state.
- Track sync activity and stop it in a finally path; automatic scheduling checks whether sync is enabled.

**ComicShelf rules:**
- Sync is an opt-in protocol, not upload-the-database. Give category-level controls.
- Define create/update/delete conflict semantics. Deletions need tombstones or equivalent; omission alone cannot mean deleted.
- Strip unsynced fields from incoming records before applying them.
- Store/compare modification timestamps or version vectors consistently. A coarse record version is insufficient when independent user fields change.
- Use ETag/conditional writes or compare-and-swap. Surface conflicts and offer retry/merge instead of silent last-writer-wins.
- Secure credentials and require HTTPS except explicit advanced/local-network opt-in.
- Make sync state observable and clear it in finally, including failure/cancellation.
- Test two-device simultaneous edits, deletions, offline rejoin, category rename, read-progress conflict, disabled fields, private preferences, duplicate feeds, stale ETag and missing remote file.
- Do not implement cloud sync before local persistence and backup restore are stable.

Relevant Komikku files: data/sync/SyncManager.kt, data/sync/service/WebDavSyncService.kt, domain/sync/SyncPreferences.kt, data/backup/models/Backup.kt, data/backup/create/BackupCreator.kt, data/backup/restore/BackupRestorer.kt and data/backup/restore/restorers/FeedRestorer.kt.

## 73. Komikku CI/release workflow additions and lessons

Komikku's CI is more elaborate than Mihon's compact build because it maintains preview builds, fork-safe PR builds, multi-ABI outputs and external preview distribution.

Observed pattern:
- PR CI uses dependency review and Gradle wrapper validation, JDK from .github/.java-version, formatting, unit tests, SQLDelight migration verification, preview APK build, test report and APK/mapping artifacts.
- External fork PRs do not receive signing secrets or telemetry/updater build flags; same-repository PRs can use them. This is a key security boundary.
- Actions are pinned by immutable SHAs; ordinary validation has read-only contents permission.
- Push CI builds maintained branch, validates format/tests/migrations, signs artifact and uploads APK/mapping.
- Preview workflow stages metadata/changelog preparation, build, draft/prerelease output and artifact cleanup.
- Separate dispatch workflow triggers a companion preview repository.
- Stable release is tag-triggered (v*) and emits architecture-specific APKs and release metadata.
- Benchmark, Codeberg mirror, PR labeling and website-update workflows also exist; not all were deeply inspected.

**ComicShelf application:** keep PR validation unprivileged and secret-free; separate signing/release jobs; generate preview APKs for testers without polluting stable channels; retain mapping/symbol artifacts; cancel stale workflow runs; review generated changelogs; do not create a multi-repository preview pipeline until needed.

References:
- https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/.github/workflows/build_pull_request.yml
- https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/.github/workflows/build_push.yml
- https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/.github/workflows/build_preview.yml
- https://github.com/komikku-app/komikku/blob/d8119342ea88d3f6fc3269d6e90460c4c40f1dfc/.github/workflows/build_release.yml

## 74. Komikku issue ledger: failure modes worth testing against

Komikku's ISSUES.md ledger records severity, exact location, reproducible scenario, root-cause explanation, proposed fix and upstream status. It is a useful maintenance practice, not proof that every listed bug remains or is fixed.

Inspected examples illustrate:
- WebViews/popups not disposed when parent screen closes.
- Per-host lock/cache maps that grow without pruning.
- Search/feed aggregation causing excessive sorting/recomposition.
- Filter changes cancelling search and dropping buffered results.
- Provider-thrown cancellation/timeouts mistaken for parent cancellation, silently aborting a larger task.
- A replaced download continuing to write to a shared output file and corrupting a newer download.
- A resumed request appending a full HTTP 200 body when a server ignored Range rather than requiring valid HTTP 206.
- Source IDs calculated in more than one place and drifting.
- Removed provider/delegated-source IDs remaining in a registry until restart.
- Async "What's new" result delivered to an obsolete Activity/navigation owner after recreation.
- Concurrent maintenance scripts overwriting one another's cherry-pick log updates.

ComicShelf translation:
- Every screen-scoped resource needs deterministic disposal.
- Every cache/registry/map needs bounded growth or a rebuild/eviction policy.
- Batch list updates; measure sorting and UI rebuild frequency.
- Preserve completed results across filters when still valid; do not drop buffered responses without retry policy.
- Distinguish cancellation of current task from provider timeout/cancellation errors by checking the owning token/session state.
- Download into unique temporary paths, validate status/content length/range, then atomically promote.
- Centralize source-ID derivation or persist an explicit stable ID.
- Rebuild active-provider maps atomically after install/removal.
- Async callbacks carry an owner/generation token and verify it is still current.
- Maintenance scripts use lock or optimistic concurrency protection.

Use this defect template: severity, reproducible steps, expected/actual, logs/stack, exact file/method, suspected mechanism, data-loss/security risk, regression test and upstream analogue. Do not report a hypothesis as confirmed without reproduction.

## 75. Practical architecture decisions for ComicShelf

These are recommendations derived from the observed Mihon architecture and selected Komikku additions, adapted to ComicShelf's Flutter/GitHub APK context:
1. Keep the local-first core. Library, categories, series/issues, progress, bookmarks, metadata, local files, history and downloads must work without account creation or remote sync.
2. Make the reader the main technical vertical slice. Stabilize document contract, archive/file readers, page states/cache, cancellation/retry, session restore and progress writes before expanding catalogue.
3. Treat providers as a plug-in boundary, not an app-core dependency. Start with local files and constrained HTTP/OPDS/declarative providers before executable extensions.
4. Persist stable identities. Provider ID plus remote series/issue identity/URL identifies records; title/cover are display attributes. Missing providers must not destroy the library.
5. Make DB invariants authoritative. Unique constraints, foreign keys, transactions, migration fixtures and category ordering precede advanced UX.
6. Own all asynchronous work. Reader sessions, downloads, sync and update jobs need explicit state, bounded concurrency, owner identity, cancellation, retry and cleanup.
7. Do not adopt all Mihon features. Advanced reader modes, trackers and executable extensions evolved over years; implement only features justified by ComicShelf requirements and testing capacity.
8. Consider Komikku feed ideas after provider contracts work. Reorderable feeds, searchable provider picker, bulk actions and hide-in-library are later improvements; WebDAV/multi-device sync later still.
9. Do not conflate manga-reader architecture with western-comic collection management. Retain comic-native series/volume/issue/variant/reading-order/ownership metadata. Mihon's manga/chapter model is an architectural reference, not a complete collector schema.
10. Keep extension security explicit: signing verifies publisher identity, not safety or isolation.
11. Prefer tested vertical slices over placeholder screens. A route/widget is not complete without persistence, failure/empty/loading states, retry, tests and a real-device path.
12. Document provenance/licence for adapted ideas; do not copy large Kotlin components into Dart or silently import inherited fork code.

## 76. Recommended implementation order from this audit

**A. Reliability and data correctness**
- Reproduce/fix category-creation red screen using Flutter stack trace.
- Add use-case/repository tests for create/rename/delete/reorder, duplicate and invalid names.
- Confirm DB uniqueness, foreign keys and reserved/system category behavior.
- Test migrations with populated fixtures.
- Standardize result/error-state conventions.

**B. Local library and document model**
- Complete series/issue/collection/category persistence.
- Complete local import/scan and stable document identity.
- Verify ComicInfo parsing and cover generation.
- Keep missing/unavailable file/provider state visible.

**C. Reader vertical slice**
- Finish archive document reading, bounded cache and page states.
- Add visible-page prioritization, cancellation, retry and stale-session protection.
- Persist progress safely.
- Verify real-device performance, memory pressure and process/session restoration.

**D. Downloads and background updates**
- One queue manager, per-provider concurrency, durable state, temp-file/atomic rename.
- Retry/backoff, network constraints, cancellation and progress/error reporting.
- Refresh remote metadata without overwriting user state.

**E. Provider/catalogue system**
- Versioned provider contract, local stubs, HTTP/OPDS/declarative providers.
- Fixture tests, pagination, detail/chapter resolution, timeout and failure isolation.
- Index validation and trust UX.

**F. Backup/restore**
- Finish and physically verify export.
- Design restore preview, version/checksum validation, duplicate handling, staged transaction and rollback.
- Test migration between app versions/devices.

**G. Optional ecosystem**
- Tracking, feeds/saved searches, provider migration, advanced filters, bulk operations and collection-management enhancements.
- Multi-device sync only after conflict semantics and backup restore are correct.
- Executable extensions only after a separate security review.

## 77. Audit limitations and follow-up obligations

- The Mihon and Komikku full trees were enumerated, and architecture-critical files/workflows listed above were read. This was not a literal line-by-line review of all 2,144 Mihon paths or 3,124 Komikku paths.
- Only behavior explicitly attributed through Komikku's KMK markers is treated as Komikku-authored. Some inherited files contain small KMK-specific safety fixes; only inspected examples are documented. Do not infer ownership from path differences.
- This pass reviewed current source/workflow definitions, not complete historical commit/PR discussion for every feature. Use Git history and issue/PR threads for high-risk adaptations.
- No Gradle commands, upstream tests, APK builds, emulator tests or physical-device tests were run.
- No claim is made that current ComicShelf code already follows every recommendation. Apply incrementally and verify.
- Before modifying ComicShelf, inspect the current implementation; this guide can become stale. Record test output and device coverage in PR/commit summaries.
- Before relying on extension compatibility, re-check source API version, index schema, signing/trust behavior and platform install requirements at current revisions.
- Keep this section updated when upstream changes materially, maintaining distinction between observed code, fork provenance and ComicShelf decisions.


# Part XV — Audit of ComicShelf's actual implementation against the Mihon foundation

## 78. Audit snapshot and evidence standard

This audit evaluates the implementation present on main, not the aspirational architecture or unmerged feature branches.

- Repository: WickedWhisperer/ComicShelf
- Audited branch: main
- Audited commit/tree: 6c5fd44f99b447f28d6536c9d882a9f505301bdc
- Tree enumeration: 200 tracked file blobs; GitHub reported truncated=false.
- Main implementation inspected: library/category/database, Android SAF bridge, CBZ import/indexing and ComicInfo parsing, reader/document/cache/progress/bookmarks, catalogue models and GCD mapper, tests, ADRs, roadmap, README and CI workflow.
- Key source files: lib/features/library/data/comic_shelf_database.dart (1,925 lines), library_screen.dart (1,211), reader_screen.dart (989), cbz_archive_indexer.dart (467), comic_import_service.dart, MainActivity.kt (361), plus their domain/provider/test files.

The GitHub Actions history showed the latest main run for the audited commit succeeded (Flutter CI run 49299250101). This proves the configured formatter/analyzer/test/Android debug-build job completed successfully for that commit; it does not prove physical Android SAF, lifecycle, storage-provider or performance behavior.

This is a code-review audit, not a local execution or device reproduction. Findings below are classified as:
- Observed: directly visible in the audited source or tests.
- Risk / likely defect: a concrete consequence of the observed code that needs a regression test or runtime reproduction.
- Not established: the available source does not prove the user's reported failure's root cause.

Do not convert a risk into a confirmed bug without a failing test, captured exception or reproduction. Re-fetch the current main files before implementation because this audit is pinned to the commit above.

## 79. Actual implementation status: what exists and what does not

The current main contains meaningful vertical slices, not just a UI mock:
- Persistent local CBZ/ZIP import and indexing through Android SAF.
- ComicInfo parsing and app-private cover thumbnail generation.
- Drift/SQLite local comic/page persistence.
- Local library querying, category CRUD, display preferences and metadata overrides.
- A local CBZ reader with page grouping, single/continuous/double-page modes, LTR/RTL, fit options, bookmarks and page progress.
- A local catalogue/tracker schema and manual catalogue editing/inspection tools.
- A pure GCD JSON-to-domain mapper with attribution/provenance metadata.

The following remain absent from the audited main implementation:
- A real remote content-source/provider engine.
- OPDS parsing or HTTP/declarative provider execution.
- Provider registry, repository/index management, provider credentials or source-scoped network policy.
- A remote GCD client; GcdMetadataAdapter only maps a supplied JSON map and explicitly makes no network request.
- Remote page loading, source-backed chapter/issue resolution and downloads.
- A full reader page-loader pipeline with in-flight request ownership, cancellation, retry queue and prioritized prefetch.
- Reader-session history on main; PR #25 is a draft on a separate stacked branch.
- Complete Updates, History, Downloads and More workflows. Several top-level destinations remain explanatory placeholder screens.
- PDF, RAR/CBR, 7z/CB7, raw image-folder documents and remote ComicDocument adapters.

The source architecture described in AGENTS.md, docs/architecture.md and ADRs is therefore a target contract, not an implemented provider engine. Never tell the user or another agent that OPDS, source extensions, remote catalogue browsing or remote reading are already available.

## 80. Database and category-flow audit

### 80.1 Current database shape

ComicShelfDatabase is one large GeneratedDatabase subclass using Drift's low-level custom SQL API. It owns schema creation/migrations and methods for local comics, pages, categories, preferences, reader progress/bookmarks, catalogue records, metadata provenance/candidates, local-file links, library membership and tracking state.

Observed:
- Schema version is 6.
- open() creates comic_shelf.sqlite under the application-support directory using NativeDatabase.createInBackground.
- beforeOpen enables PRAGMA foreign_keys = ON and WAL.
- Comic plus page-index insertion is wrapped in a transaction.
- Category assignment replacement and bulk add/remove are transactional.
- Foreign keys cascade local page/category-assignment/bookmark deletion where declared.
- local_comics.source_uri is unique; page index is unique per comic/page index; category names have a unique lower(name) index; assignment pairs are unique.
- Migrations are explicit onUpgrade branches from versions 1–5 to v6. Tests exercise historical v1/v2/v3/v4 fixtures and verify important local data survives.
- Comic bytes are not stored in SQLite. Local archive URI, SHA-256, page descriptors, ComicInfo fields and cover path are stored.

Architecture concern:
- allTables and allSchemaEntities both return empty lists. The schema is therefore not represented by generated typed Drift table definitions. SQL is manually embedded and result rows are manually cast/mapped.
- One 1,925-line database class currently acts as schema owner, DAO and repository for several bounded features. Library, catalogue, tracking and reader presentation code call this concrete class directly.
- There are no distinct repository interfaces or use-case classes around these operations yet. The architecture document's intended Flutter → feature state → domain/use case → repository → Drift boundary is only partially implemented.
- This is acceptable as an early vertical slice if deliberately contained, but it must not become the permanent dependency model. Refactor feature-by-feature, not as a risky wholesale rewrite.

Required direction: keep one database connection/schema owner, but split feature-facing persistence contracts and implementations (local library/category repository, catalogue repository, tracking repository, reader progress/bookmark repository). Keep SQL and row mapping in data. UI should depend on providers/use cases/repository-facing operations, not a giant database object.

### 80.2 Category creation and CRUD

Current create path:
1. LibraryScreen._manageCategories closes the manage dialog and invokes _createCategory().
2. _createCategory displays the name dialog and trims/validates blank input.
3. It obtains ComicShelfDatabase from comicShelfDatabaseProvider.
4. It calls db.createCategory(name).
5. It invalidates libraryCategoriesProvider after success.
6. The database reads coalesce(max(position), -1) + 1, creates a time-derived ID and inserts the category.

Current category table has id, name, position, is_hidden, created_at. Category names are unique by lower(name). Categories are listed by position then case-insensitive name; count is computed through a left join. Assignments use a composite primary key and foreign keys. Hiding, renaming and deleting are implemented. Deleting a category removes its assignments through the declared cascade when foreign keys are active.

Observed gaps:
- There is no category reorder method or reorder UI despite storing position.
- There is no unique constraint on position and no transaction around the MAX(position)+1 read plus insert. Concurrent creates can receive the same position; name ordering then becomes the tie-breaker rather than user-defined order.
- Category creation is not expressed as a use case and has no dedicated widget-level regression test.
- _createCategory catches every exception from createCategory and reports “That category already exists.” This mislabels database, disk, migration and other failures as duplicates. Database acquisition is outside that try.
- Rename does not apply the same user-facing error handling; a unique-name conflict can escape its asynchronous menu callback.
- The category test covers basic create, assignment, count, rename, hidden state and query filtering, but not duplicate/case-equivalent names, blank input, delete/cascade, concurrent creation, ordering or UI interaction.
- The UI invalidates Riverpod FutureProviders manually. This works only when every mutation path remembers the right invalidations; it is not a database change stream.

Category red-screen incident: source inspection does not establish the root cause of the previously reported red Flutter screen. The SQL insert and subsequent UI/provider lifecycle must be traced with the actual exception and stack trace. The fact that the row survives restart only establishes that the insert committed before the later failure. Do not assert that MAX(position), SQLite or Riverpod is the confirmed cause.

Required diagnostic sequence:
1. Capture the complete Flutter exception/stack trace and Android logcat at the moment the category is created.
2. Reproduce on a clean database and on a database containing existing categories.
3. Trace the manage-dialog callback, _createCategory, database provider initialization, createCategory, provider invalidation and the next Library build separately.
4. Add a widget test that opens Manage categories, creates a category, waits for the dialog/provider rebuild and verifies the category is rendered without an exception.
5. Add database tests for duplicate/case-equivalent names, invalid names, delete/cascade, concurrent calls and deterministic ordering.
6. Preserve the original exception and distinguish unique-constraint conflicts from other failures. Never use a blanket catch that labels every error as “already exists”.
7. Only after reproduction, implement the smallest fix and retain the regression test.

### 80.3 Database integrity and migration work

Keep the current good invariants: foreign keys, unique source URI, unique comic/page index, transactionally inserted comic/page rows, category assignment composite key, and explicit migration versioning.

Before expanding the schema:
- Add a populated fixture for every released schema version, not only minimal table stubs.
- Test rollback when a migration statement fails; test foreign-key integrity with PRAGMA foreign_key_check.
- Test uniqueness and cascade behavior for every relationship that is expected to be authoritative.
- Add database-level validation for page progress/bookmark indexes against the current page count when a document is reopened or re-imported.
- Review polymorphic references: external_identifier(entity_type, entity_id), metadata_field_provenance(entity_type, entity_id), metadata_field_candidate(entity_type, entity_id) and local_file_link(target_type, target_id) cannot use ordinary foreign keys to every target table. Their repositories must validate target existence and clean up or report dangling references.
- Review indexes for real query plans as library/catalogue sizes grow. Do not add indexes speculatively.
- Move toward typed Drift table definitions and generated query code when the schema/query surface expands; keep raw SQL localized if a deliberate low-level choice is retained.

getLibrary() currently builds SQL filters and ordering but returns the full matching result set; there is no limit/offset or keyset pagination in the inspected query. This is acceptable for a small early library, but not a scalable Mihon-like library. Add stable pagination and indexes before large libraries, bulk filters or multi-source catalogues are introduced.

## 81. Application/data boundary audit

The repository documentation says presentation must not talk directly to SQLite, files, archive libraries or provider APIs. Current source has several direct database dependencies:
- LibraryScreen reads ComicShelfDatabase and invokes category, preference, import, bulk and metadata operations.
- CatalogueScreen directly inserts series/issues and updates tracking/library membership through the database.
- ReaderScreen directly reads/writes progress, bookmarks and reader preferences.
- Riverpod providers expose the concrete database instance and simple FutureProvider queries.
- The large database class combines all feature data operations.

This is a real architecture mismatch, not just a naming issue. It makes UI callbacks responsible for orchestration, error handling and cache invalidation, and makes database changes affect unrelated feature code.

Refactor incrementally:
1. Define a feature repository interface for one vertical slice at a time.
2. Put SQL mapping and transaction policy behind its implementation.
3. Add a use case only where a user action has business rules or is shared (e.g. create category, import candidates, open/relink comic, save progress).
4. Expose typed loading/data/error/operation state through Riverpod.
5. Make UI call one operation and render the resulting state; remove direct SQL/database knowledge from widgets.
6. Add repository/use-case tests before changing presentation.
7. Avoid a generic repository framework or dozens of abstractions for trivial getters.

The current manual FutureProvider invalidation strategy is fragile as features grow. Prefer a clear owner for mutations and a consistent invalidation/stream strategy. If using Drift streams later, register read dependencies deliberately; low-level customSelect queries need the correct readsFrom metadata to participate in reactive query invalidation.

## 82. Local document and import audit

### 82.1 Strengths to preserve

The current Android local-import path is a substantive and security-conscious slice:
- AndroidSafStorage isolates the Flutter MethodChannel API from import logic.
- MainActivity uses ACTION_OPEN_DOCUMENT and ACTION_OPEN_DOCUMENT_TREE; it requests read and persistable grants and calls takePersistableUriPermission when offered.
- Original content:// URIs are persisted. ComicShelf does not assume a permanent raw path.
- Android copies selected documents to a unique app cache file using a 64 KiB streaming buffer, syncs the output and enforces the 512 MiB limit.
- Folder scanning is bounded by maximum depth, result count and visited-document count.
- Temporary import copies are removed after indexing. The original file is not moved, renamed or modified.
- Import is sequential, supports cancellation between files, computes SHA-256, skips duplicate URI/hash records, reports per-file failures and uses compute for archive indexing.
- CBZ/ZIP indexing uses file-backed ZIP input and validates archive size/signature, entry count, entry paths, symbolic links, per-entry size, total expanded size and compression ratio.
- Page images are identified by bytes/signatures rather than extension alone. ComicInfo XML has a size limit and parser tests reject DTD/entity declarations.
- ComicInfo page indexes are resolved against original archive image order; natural filename order is fallback. Unknown XML fields/raw XML are retained.
- Cover decode is bounded and creates an app-private thumbnail. Page bytes remain in the archive.
- Local document open re-copies the selected SAF document, checks byte size and SHA-256 against the imported record, then opens a CBZ document. Relinking only updates the saved URI after a matching content hash.

These boundaries align with the local-first and archive-safety decisions. Preserve them when adding formats.

### 82.2 Risks and missing lifecycle coverage

- The Android bridge uses deprecated startActivityForResult/onActivityResult and stores the pending MethodChannel result in an Activity field. Test rotation, Activity recreation and process death while a picker or folder scan is active; migrate to Activity Result APIs if needed.
- A selected file whose metadata query returns null is silently omitted by documentMetadata; consider returning an explicit per-file selection failure instead of making a file disappear from the import result.
- The Dart bridge accepts a caller-provided maximumBytes; enforce the absolute product ceiling again on the native side rather than trusting every future Dart caller.
- Folder traversal is bounded, but test providers that return malformed cursors, duplicate document IDs, permission errors, cycles, null sizes and very slow queries.
- Import cancellation is between archive files, not during a large file copy/hash/index. Keep that limitation explicit in UX; add cooperative cancellation if users need to stop a single large archive.
- Add tests for ComicImportService with fake SAF storage and database failures, not only indexer/parser/database units.
- Add Android integration tests for local storage, cloud-backed providers, persistable grants, revoked grants, relink and temporary-file cleanup. CI debug build cannot validate provider-specific SAF behavior.
- Ensure temporary cache and orphaned cover thumbnails are pruned after process death or failed/cancelled import. In-memory finally blocks cannot clean up after process termination.
- Verify source archive changes after import: current open correctly rejects changed content by SHA-256 and asks for re-import; preserve this behavior.
- Do not treat a folder selected for archive discovery as a raw image-folder ComicDocument. That format is not implemented.

## 83. Reader pipeline audit

### 83.1 Current working slice

The current reader is a local CBZ reader:
- ComicDocument / ComicDocumentRepository are source-neutral interfaces, with a CBZ implementation.
- LocalComicDocumentRepository.open validates the saved page index, resolves the SAF URI, copies to a session cache and verifies size/hash before returning the document.
- CbzComicDocument reads a requested archive entry, validates ZIP data, decodes the raster on compute, downsizes to target dimensions and uses a document-scoped LRU cache.
- BoundedPageCache is bounded by both entry count and encoded bytes (defaults: 3 entries, 24 MiB).
- ReaderSessionController clamps page navigation and keeps logical page identity independent of LTR/RTL.
- Reader UI supports single-page, continuous vertical and double-page presentation, cover-first grouping, LTR/RTL, fit modes, bookmarks, page seeking, rotation, crop and background selection.
- Progress is stored as the original zero-based page index and is debounced during navigation, with best-effort writes on app lifecycle changes and route disposal.
- Reader progress and bookmarks have database tests; reader layout and controller behavior have unit tests.

### 83.2 Gaps compared with Mihon's reader pipeline

The current implementation does not yet have Mihon's full page-loader/session orchestration:
- There is no explicit page state machine (queued/resolving/downloading/decoding/ready/failed/cancelled/evicted).
- There is no in-flight job map or duplicate-request coalescing. Concurrent widgets requesting the same page can independently start decode work before the cache is populated.
- There is no bounded page-worker scheduler, visible-page priority queue, next-page/neighbor prefetch coordinator or network concurrency policy.
- There is no explicit cancellation token or session generation attached to page requests. compute work may continue after the page widget/document is no longer interested.
- Closing a CbzComicDocument clears the cache and may immediately delete its temporary archive. An already-running decode can still be reading that file; the _closed check occurs after the worker returns. Coordinate in-flight jobs with close (await/cancel safely) before deleting the backing file.
- Each page load opens the ZIP input and decodes the archive structure again. Measure this on large archives; consider a reader-owned archive/index strategy that does not keep unsafe unbounded resources open.
- Failed-page retry is currently a widget-level concern, not a loader queue with attempt identity. Ensure stale attempts cannot overwrite newer page state when retry is expanded.
- The LRU bounds completed encoded page bytes, but it does not bound simultaneous in-flight decode memory. Add a concurrency budget and stress test on low-memory Android devices.
- The current page widget loads through a FutureBuilder. Test rapid flinging, route exit during decode, duplicate loads, corrupt pages, memory pressure, and viewport changes.
- The reader does not yet support remote pages, downloads, PDF, RAR/CBR, 7z, image folders or OPDS acquisitions. Do not build UI that implies these formats are supported.

### 83.3 Progress and preference correctness

Observed progress persistence:
- _scheduleProgressSave debounces by 500 ms.
- _saveProgress catches all errors to avoid interrupting navigation.
- App lifecycle inactive/paused/detached and dispose start an unawaited save.
- Database save clamps the page index to the document's current page count.

Risks to address:
- Saves are not serialized through a dedicated writer/queue and there is no monotonic session/write token. Rapid navigation plus lifecycle/route saves can race. Capture the page index before awaiting and ensure an older write cannot overwrite a newer one.
- dispose launches an unawaited save; this is best-effort, not a durability guarantee. Add a controlled session close/flush path and test process/background transitions on Android.
- If _openDocument successfully creates a document and a later database/preference read throws, the catch sets an error but does not close the newly opened document. Close it on every unsuccessful open path.
- Make sure a previous document is closed before replacing it if a future reopen/relink path can replace an active document.
- The reader preference writer exists, but audit every setting callback. In the inspected ReaderScreen, presentation-mode, rotation, crop and background callbacks update in-memory state without consistently calling _saveReaderPreferences; ensure every setting advertised as persistent is actually saved and add reopen tests.
- Add page-count shrink/re-import behavior for saved progress/bookmarks; clamp or mark invalid bookmarks rather than silently navigating to a stale page.

### 83.4 Reader implementation order

Before advanced gestures or more formats:
1. Introduce a reader-session owner with deterministic close and a generation/token.
2. Add in-flight page request deduplication and bounded concurrency.
3. Prioritize visible page and a small neighbor window; add prefetch only after visible-page reliability.
4. Add cancellation/retry/eviction states and stale-result rejection.
5. Serialize progress writes and flush on close/background.
6. Ensure all preferences advertised as persistent survive reader reopen.
7. Add reader-widget and Android lifecycle tests.
8. Benchmark large CBZ files and low-memory devices before increasing cache or concurrency.

Do not prematurely port Mihon's entire reader feature set. The first goal is a reliable local page pipeline.

## 84. Catalogue/provider architecture audit

### 84.1 What exists

- Catalogue domain models cover publishers, imprints, creators, series, issues, variants, collected editions, credits and tracking state.
- SQLite has normalized catalogue tables, external identifiers, local-file links, field-level provenance and metadata candidates/conflict status.
- Issue matching scores provider ID, barcode, series, publisher/imprint, run year/volume, display number, title/date and creator overlap; ambiguous matches are intended to require user confirmation.
- The GCD adapter maps a supplied payload into ComicShelf models and attaches external ID, license and adapter version.
- Catalogue Riverpod providers query the local database. The UI currently offers manual local creation/inspection/editing.

### 84.2 What does not exist on audited main

No lib/features/sources implementation or equivalent provider engine appears in the audited tree. The ComicSource interface, OPDS, declarative HTTP manifests and extension policy are described in docs/AGENTS, not implemented code.

Specifically absent:
- ComicSource capability interface and source DTOs.
- Provider registry, source repository/index parser, source install/update lifecycle.
- OPDS 1.2 parser/navigation/acquisition support.
- Declarative HTTP manifest schema, validator and bounded execution engine.
- HTTP client/network boundary, per-source request policy, pagination and retry.
- Provider-scoped credential storage and host allowlist.
- Remote GCD fetching; the GCD adapter explicitly states it performs no network requests.
- Remote series/issue browse/search/update, remote cover attribution retrieval and content-page resolution.
- Provider failure isolation and source-stub lifecycle.

Therefore the catalogue currently demonstrates local data modeling and manual entry, not remote discovery. The Browse destination must not imply a live source ecosystem until the above contracts and adapters exist.

### 84.3 Provider implementation guardrails

When implementation begins:
1. Add the typed ComicSource contract and capability model before a UI catalogue of sources.
2. Start with OPDS and constrained declarative HTTP providers; no downloaded executable Dart/JavaScript.
3. Keep provider DTOs separate from catalogue/domain/database models.
4. Give each provider a stable identity and explicit version/capabilities; never use display name/title as identity.
5. Bound request timeout, response size, redirects, pagination, concurrency and per-host rate. Validate all external URLs and prevent private-network/localhost access unless an explicit local-server feature authorizes it.
6. Keep credentials in a secure store scoped to that provider. Never pass the database handle, arbitrary filesystem access or app-wide secrets to provider code.
7. Map remote metadata into candidates with provenance/license and conflict review. Never overwrite user overrides.
8. A provider failure must not break local import, local library, reader or other providers.
9. Keep provider removal independent from library/tracking data; persist stubs so saved records remain intelligible.
10. Add fixture tests for malformed/missing fields, pagination, redirects, rate limits, timeouts, HTML/API changes, duplicate IDs, invalid URLs and provider cancellation.
11. Only consider Android APK extensions after a separate proof of concept and threat model. Signing is publisher identity, not sandboxing.

## 85. Tests, CI and workflow audit

### 85.1 Existing coverage

The current test tree includes:
- Local database import/query/category tests.
- CBZ archive indexer and ComicInfo parser tests.
- Catalogue mapper, issue matcher/sorter, metadata merge, inspection and migration tests.
- Reader cache, CBZ document, bookmarks, progress, migration, layout and session-controller tests.
- One app widget test that checks initial Library and navigation to Browse.

The latest main CI run for the audited commit succeeded. CI runs Flutter dependency installation with lockfile enforcement, Dart format check, flutter analyze, flutter test and Android debug APK build.

### 85.2 Coverage gaps

No dedicated tests were found for:
- Category create/rename/delete/hide UI flow and the reported red-screen regression.
- Concurrent category creation/order.
- ComicImportService orchestration, partial batch failures, cancellation and orphan cleanup.
- Real Android SAF picker/copy/folder/revoked-grant behavior.
- LocalComicDocumentRepository open/relink lifecycle and temp-file cleanup.
- ReaderScreen end-to-end navigation, preference persistence, retry, lifecycle flush and close-during-decode.
- In-flight page deduplication/cancellation because those mechanisms do not yet exist.
- Source/provider contract or remote HTTP/OPDS behavior because those features do not yet exist.
- A full end-to-end local import → close/restart → reopen → progress/bookmark resume scenario on Android.

### 85.3 CI improvements

Observed .github/workflows/flutter_ci.yml:
- Runs format, analyze, full Flutter tests and Android debug APK build.
- Uses actions/checkout@v4 and subosito/flutter-action@v2, not immutable action commit SHAs.
- Does not define workflow concurrency/cancel-in-progress.
- Does not upload test reports, coverage, APK or mapping/symbol artifacts.
- Does not run a release APK build or physical-device integration test.

Improve CI incrementally:
- Pin third-party actions to reviewed immutable SHAs.
- Add concurrency groups to cancel superseded PR/push runs.
- Preserve the existing debug build; add a separate release-build validation when signing/release setup is ready.
- Publish test results/coverage and APK artifacts for testers.
- Add integration tests for platform boundaries where feasible; retain a manual physical Android checklist for SAF, process death, lifecycle and memory.
- Keep PR jobs secret-free and permissions minimal.
- Report exactly which device checks remain manual. A green CI badge is not proof of SAF or lifecycle correctness.

## 86. Current in-progress PRs are not part of audited main

At the audit snapshot, the open PRs were drafts and were stacked on feature branches:
- PR #21: ComicVault archive validation.
- PR #22: read-only ComicVault restore preview.
- PR #23: transactional ComicVault restore apply.
- PR #25: reader-session history.

They are not merged into the audited main commit. Their branch code and CI results must not be described as released/current-main functionality. PR #25's own description still requires physical Android lifecycle verification. Review the complete stack/base relationships before merging; do not merge a later stack layer without its prerequisites.

The main branch CI run 49299250101 completed successfully for commit 6c5fd44f99b447f28d6536c9d882a9f505301bdc. This run does not validate draft PR-only code.

## 87. Prioritized ComicShelf corrective roadmap from the audit

P0 — Reproduce and close correctness gaps
1. Capture and fix the category-creation red-screen incident; add a widget regression test.
2. Replace broad “already exists” exception handling with typed/precise error mapping.
3. Add category delete, duplicate, case-equivalent, concurrent-create and ordering tests.
4. Fix reader document cleanup on failed open and close-vs-in-flight-decode lifecycle.
5. Serialize reader progress writes and test background/route-exit durability.
6. Persist every reader preference that the UI presents as persistent.
7. Verify SAF on a physical Android device: cloud provider, folder grant, revoked permission, relink, rotation/process recreation and temporary-file cleanup.

P1 — Strengthen core boundaries
1. Split the monolithic database API into feature repositories while retaining one database owner.
2. Move category/import/reader orchestration out of widgets into feature use cases/controllers.
3. Add library pagination and query-plan review before large-library optimization.
4. Add import-service and document-repository tests with fake storage.
5. Add a reader page request coordinator: in-flight deduplication, bounded concurrency, priority, cancellation, retry and stale-result rejection.
6. Add migration rollback and foreign-key integrity tests.

P2 — Complete actual local-first experience
1. Finish reliable local document relinking and process-death cleanup.
2. Complete reader lifecycle, preference persistence, progress and bookmarks.
3. Complete library selection/category ordering and large-library pagination.
4. Complete history only after reader-session persistence is merged and physically verified.
5. Keep placeholder destinations honest until their backing use cases exist.

P3 — Begin source ecosystem only after the local core is stable
1. Implement the versioned provider contract and registry.
2. Implement OPDS and declarative HTTP provider adapters.
3. Add provider-scoped security, credentials, index validation and error isolation.
4. Integrate remote metadata as provenance-bearing candidates.
5. Add remote content/page adapters only after the reader's page pipeline supports bounded network work.

Do not add more placeholder UI while P0/P1 gaps remain. Every new feature should be a complete vertical slice: schema/migration, domain contract, repository/use case, loading/empty/error states, tests, and platform verification where applicable.

## 88. Audit limitations and maintenance

- The repository tree was completely enumerated (200 tracked file blobs, not truncated), but not every line of every file was reviewed. The focus was the requested database/category, reader, local-document and provider boundaries plus their tests/docs/workflow.
- The audit is pinned to 6c5fd44f99b447f28d6536c9d882a9f505301bdc; later commits may already change findings.
- GitHub Actions success was checked, but no local Flutter commands, emulator run or physical-device test was executed during this audit.
- The category red-screen root cause remains unconfirmed until the runtime stack trace is captured.
- Keep observed implementation, inferred risk and planned architecture clearly distinguished in future updates.


---

## 89. Keiyoushi comic-source research update (14 December 2026)

A separate code-level survey is recorded in `docs/research/KEYOUSHI_COMIC_EXTENSION_AUDIT.md`. The inspected repositories are Keiyoushi's extension catalogue and its linked `extensions-source` code repository.

Findings:
- XOXO Comics is present in the current source tree and extends the shared WPComics implementation. Its overrides cover search/latest/filter behavior, paginated issue/chapter updates and a source-specific image-response workaround.
- BatCave is present and actively maintained in the inspected tree. It is a custom KeiSource implementation with HTML catalogue parsing, JSON reader API page retrieval, filters and a DLE guard resolver that uses Android WebView/cookie handling. This is not a plain declarative HTTP source.
- Read Comics Online is present in the inspected tree, uses the MMRCMS shared implementation with site-specific selectors and page parsing, and currently identifies `readcomicsonline.ru` as its base URL. Do not conflate it with other similarly named domains.
- ReadAllComics is absent from the inspected current Keiyoushi source tree. The 15 October 2026 Keiyoushi commit removing 31 dead 1.4 extensions explicitly lists ReadAllComics. Historical March 2026 commits show earlier search/chapter/popular-list repairs before its later removal.
- The Yuzono catalogue identified in this research describes Aniyomi/AniKku extensions; no target Western-comic sources were verified there.

Product/architecture decision:
- Give Western-comic sources first-class priority in Browse and the provider roadmap, but do not bypass the existing source security requirements.
- Start with constrained, fixture-tested HTTP/JSON/HTML providers and source-specific transport/parser strategies. The source contract must model series, issues and pages, pagination, filters, page headers, cookies, image-host behavior and per-source failure state.
- Explicitly model interactive challenge requirements. BatCave's WebView guard must not be represented as a generic HTML parser capability.
- Do not load arbitrary executable APK/Dart/Kotlin code as the first implementation. Any executable extension bridge remains subject to a separate threat model, trust UX and compatibility review.
- Source repository presence and recent commits are not a live uptime check. Run health checks for search, details, issue pagination and image retrieval before marking a source working.
- Treat upstream code as behavioral reference; do not copy it wholesale. Review and preserve applicable per-file license notices if code is adapted.

## 90. Library loading and dialog assertion report (14 December 2026)

The owner reports that a CBZ import persists but does not appear in Library, which remains in a loading state. The owner also reports a Flutter assertion described as `dependents.isEmpty` (line 6286, position 12) after cancelling Add series and during category creation.

A concrete defect was found in the current source:
- `LibraryQuery` is passed as the argument to `libraryQueryProvider`, a `FutureProvider.family`.
- `LibraryScreen.build` creates a new `LibraryQuery` object on every build.
- `LibraryQuery` did not implement value equality or `hashCode`, so equivalent filters could be treated as distinct family keys. Provider rebuilds could therefore start a new database query instead of reusing the existing family instance, producing repeated loading/provider churn.
- The corrective branch adds field-by-field value equality and a matching `Object.hash`, with unit coverage. A widget test now exercises initial Library loading, category creation and cancelling the Add series dialog against an in-memory database.

The broad catch in `LibraryScreen._createCategory` was also removed. It previously labelled every exception as a duplicate-name error, including unrelated database/provider failures. Category errors should remain diagnosable until a precise duplicate constraint mapping is implemented.

Dialog assertion diagnosis from the widget regression test:
- The test reproduced the exact Flutter framework assertion at `framework.dart:6286`, in `InheritedElement.debugDeactivated`, while closing a dialog.
- The preceding exception was `A TextEditingController was used after being disposed`, originating in `material_ui`'s TextField. The dialog's `showDialog` future had returned when the route was popped, but its reverse transition and overlay removal had not finished. The caller disposed the controller while the TextField was still mounted; Flutter then failed while deactivating the Navigator overlay.
- This shared lifecycle defect explains the category and Add series dialog reports. The same pattern existed in other controller-backed dialogs, so the fix introduces `showManagedDialog`, which awaits the dialog route's `completed` future before returning and allowing caller-owned controllers to be disposed.
- The Manage categories -> Add category action also previously opened a second dialog immediately after popping the first. It now waits for the manager dialog to finish before opening the category form.
- The query-key equality defect is a separate confirmed bug and explains the endless Library loading/provider churn.
- Keep the imported CBZ and database intact. The widget test seeds a persisted comic and verifies that it is rendered, then exercises category creation and cancelling Add series. CI and physical-device verification are still required before declaring the fix complete.


---

# PART XVI — Direct source-tree study of the uploaded Mihon and Komikku snapshots

## 89. Snapshot identity, scope and evidence rules

This section records direct inspection of the two source archives uploaded to this Project on 14 December 2026:

- mihon-main.zip — extracted root: mihon-main/.
- komikku-master.zip — extracted root: komikku-master/.

These archives are snapshots, not proof of the current upstream default-branch state. They do not provide usable Git history metadata in this inspection. Re-check upstream before relying on version-sensitive APIs, Gradle configuration, extension indexes or Android behavior.

The extracted trees contain approximately 959 Kotlin files in Mihon and 1,417 in Komikku, excluding generated/build output. Komikku's larger count includes inherited Mihon and TachiyomiSY code and must not be interpreted as all-new Komikku functionality.

Evidence labels:
- Observed: directly visible in the uploaded source tree.
- Interpretation: architectural meaning inferred from the implementation.
- ComicShelf decision: our product choice, not an upstream fact.

## 90. Mihon project structure and dependency boundaries

### 90.1 Gradle modules observed

Mihon's settings include app, baseline-profile, core-metadata, core:archive, core:common, core:metro, core:navigation, data, domain, i18n, three icon modules, presentation-core, presentation-widget, source-api, source-local and telemetry. The root build uses an included build at gradle/build-logic, centralized version catalogs and convention plugins.

### 90.2 Responsibility boundaries

| Area | Upstream responsibility | Flutter translation |
|---|---|---|
| app | Android composition, screens, navigation, ViewModels, workers and platform integration | Flutter app shell, feature presentation and platform adapters |
| domain | Business models, repository interfaces and interactors | Pure Dart entities, repository contracts and use cases |
| data | SQLDelight schema, queries, mappers and repository implementations | Drift/SQLite schema, DAOs and repositories |
| core:common | Shared networking, security, storage and utilities | Small shared Dart/platform services |
| core:archive | Archive/document access and decoding support | Archive abstraction behind a document interface |
| core-metadata | ComicInfo-style metadata parsing | Comic metadata parser |
| source-api | Provider/source contracts and compatibility-facing models | Versioned provider contract and DTO adapters |
| source-local | Local filesystem source | Local library provider/document adapter |
| presentation-core | Reusable UI primitives | Flutter design system and reusable components |
| presentation-widget | Android home-screen widget | Optional Android widget feature |
| telemetry | Isolated telemetry integration | Opt-in diagnostics adapter |
| i18n | Localization resources | Flutter localization resources |

Interpretation: preserve the one-way dependency direction. Presentation calls domain operations; domain defines repository contracts; data/platform layers implement them. Provider code must not reach into widgets or mutate database tables directly.

ComicShelf decision: preserve these boundaries in Dart packages/features, but do not reproduce every Gradle module as a Flutter package. Split only where a boundary is independently testable or has a platform/security concern.

### 90.3 Domain model separates remote metadata from user state

The inspected Mihon Manga domain model carries source identity, source URL, title and alternate titles, creators, description, genres, status, language, content rating, rating, external links, tracker mappings, statistics, update policy and source-specific memo data. It also carries user/library state such as favorite timestamp, notes and reader/chapter flags, plus refresh timestamps and initialization state.

The SQLDelight manga.sq schema makes ownership explicit:
- source_id and remote_url identify a source record, with a unique constraint on the pair.
- remote_* columns represent provider-supplied metadata.
- user_* columns represent user-owned state and preferences.
- state_* columns represent refresh and initialization state.

A metadata refresh should not erase notes, reading preferences, library membership or locally curated values.

ComicShelf decision: keep catalog/provider metadata, local file/document metadata and user collection/tracking state distinct. Define merge rules field-by-field. A provider refresh must never silently overwrite user annotations, ownership, issue state, reading progress or local file links.

### 90.4 SQLDelight is more than a persistence wrapper

Observed Mihon data-layer characteristics:
- SQLDelight .sq files define schema and named queries together.
- .sqm files provide ordered schema migrations.
- Repository implementations map SQL rows to domain models.
- Purpose-built joins/views support library, history and updates instead of pushing every filter into UI code.
- The schema is treated as a long-lived compatibility contract.

ComicShelf decision: use explicit migrations, indexes, foreign keys and database-level uniqueness. Query library screens in the database, including search/filter/sort/page boundaries. Keep SQL out of presentation code. Test migrations against populated databases, not only empty installs.

## 91. Mihon navigation and library presentation

### 91.1 Adaptive home shell

The inspected HomeScreen.kt defines typed top-level routes for Library, Updates, History, Browse and More. It uses Material 3 adaptive navigation-suite APIs, navigation state, saveable navigation-entry state and route/event mechanisms for tab reselection and cross-tab actions. Navigation adapts to window size.

ComicShelf decision: retain five top-level areas, with adaptive bottom navigation on compact screens and a rail/navigation pattern on larger screens. Preserve each tab's nested state when switching tabs. Reselecting the active tab should have intentional behavior, not accidentally reset navigation.

### 91.2 Library is a stateful feature, not a grid widget

Mihon's library is divided among LibraryTab, LibraryViewModel, LibraryContent, LibraryPager, CommonMangaItem, toolbar components and a dedicated settings dialog.

Observed responsibilities:
- The screen model owns search, category, refresh, selection and action state.
- Category selection is coordinated with swipe/pager navigation.
- Category pages are lazily composed; adjacent pages may be retained for responsive switching.
- Compact grid, comfortable grid and list are separate renderers.
- Item semantics/actions are shared while layout density is specific to each mode.
- Selection mode changes toolbar actions and supports long-press and bulk operations.
- Filters, sorting, display mode and grid density are explicit state/settings.
- Cover badges communicate item state and continue-reading affordances.

ComicShelf decision: create a LibraryController/feature state owner and distinct CompactGrid, ComfortableGrid and List Flutter renderers. Share item semantics and actions, not the entire layout. Use comic-specific badges for unread issues, progress, ownership, missing files, downloads and local/provider origin. Bulk actions must use domain use cases and transactions.

### 91.3 Search and categories

Categories affect membership, order, counts, filters and the active library query. Search and selection must remain coherent when categories or filters change.

ComicShelf decision: persist category membership independently of series metadata. Category ordering and per-category filters/sort must survive process death. Bulk assignment, mark-read, mark-unread, archive/hide and remove operations need explicit semantics and tests. Use stable category IDs, not names as identities.

## 92. Mihon reader: pipeline, session and rendering separation

### 92.1 Reader activity and ViewModel

The reader is not a single image widget. ReaderActivity hosts the Android surface while ReaderViewModel coordinates the loaded series/chapter, source, chapter list, preferences, page loaders, download services, history/progress updates, caches and navigation events.

ReaderViewModel keeps saved-state identifiers for the manga, initial chapter, current chapter and visible page index. The code explicitly describes current chapter/page as state used to restore after process death. Progress writes are serialized with a Mutex, and pending progress is flushed around chapter loading. StateFlow carries screen state and a channel/flow carries one-off events.

Interpretation: session lifecycle and rendering are separate. The viewer should not own database writes, source calls or file cleanup. A page change is consumed by a session coordinator, not written directly by an image widget.

### 92.2 Loading pipeline

The inspected loaders include ChapterLoader, ArchivePageLoader, DirectoryPageLoader, DownloadPageLoader, HttpPageLoader and EpubPageLoader. Page/chapter models include ReaderPage, ReaderChapter, ViewerChapters and ChapterTransition. The viewer layer has separate paged and continuous/webtoon implementations, page holders/adapters, transition handling, navigation strategies, image processing, error/loading UI and settings.

This lets local archives, downloaded content and remote HTTP content resolve to a common page contract.

### 92.3 Viewer families and controls

The tree contains paged, continuous/long-strip and webtoon-oriented vertical viewers, plus WebGPU-backed paged/continuous implementations in this snapshot. Separate components cover navigation strategies, dual-page settings, long-strip settings, page transitions, page error/loading UI and image processing.

ComicShelf decision: implement a stable ComicDocument → PageSource → ReaderSession → ReaderViewport pipeline. Keep retrieval/decoding separate from Flutter rendering. Support LTR paged mode, single-page mode, two-page spread, continuous vertical mode, fit-width/fit-height/original scaling, optional RTL, tap zones and explicit page progress. Western comics should default to LTR and may need cover-aware spread alignment.

### 92.4 Reader reliability requirements

1. Every session has a stable ID/generation; old results cannot update a newly opened book.
2. Decode/network work is cancellable when no longer needed or when the session closes.
3. Page requests use bounded concurrency and visible-page priority.
4. Progress writes are ordered; a slower old write cannot overwrite a newer page.
5. Resume state identifies the correct document and page after route recreation/process death.
6. Archive handles, streams, temporary files and image buffers are released deterministically.
7. Corrupt pages fail independently where possible.
8. Reader preferences have clear global, series and document scopes.
9. Page cache is bounded and reacts to memory pressure.
10. Reader states distinguish loading, loaded, failed, retrying and unavailable/offline.

## 93. Mihon source/provider API and extension lifecycle

### 93.1 Source contract

The inspected source-api defines a common Source abstraction with stable ID/name, language metadata, latest-support capability, filter retrieval, paged popular/latest/search methods, series update retrieval and page retrieval. Source-facing models (SManga, SChapter, Page, MangasPage, filters and update results) are separate from persisted domain models.

The API contains compatibility accommodations for language accessors and has evolved to suspend functions in this snapshot; RxJava compatibility remains relevant to the larger extension ecosystem.

ComicShelf decision: define a versioned Dart provider interface with explicit capabilities: search, browse/popular, latest, series detail, issue listing, page stream/download, filters, pagination, authentication, content rating, language, metadata fields and stable identity. Providers implement only supported capabilities. Return typed results/errors and cancellation-aware streams. Do not assume every provider supports latest, pagination, issue metadata or downloads.

### 93.2 Extension manager and loader

Mihon's extension loader supports shared Android extension packages and private extension APKs in the app's private directory. It discovers packages through a declared package feature and metadata keys, reads package information/signatures, checks supported extension-library versions, chooses between shared/private copies, stages private APK installation and loads source classes through a delegate-last class loader. Loading is concurrent, and unchanged previously loaded extensions may be reused.

The extension manager/loader also integrates repository metadata, source preferences, trust decisions and content-warning settings. This is a full Android package/classloader system, not a simple script loader.

### 93.3 Security boundary

The source checks signature continuity when replacing a private extension and applies a trust-extension decision during loading. These checks establish publisher/key continuity and user trust; they do not sandbox arbitrary extension code or prove behavior safe.

ComicShelf decision: do not claim a signature makes an extension safe. Do not execute arbitrary downloaded Dart code in the initial release. Start with local files, OPDS and declarative HTTP providers with constrained permissions. Native Android extension APK support, if ever added, needs a separate threat model for package installation, signing identity, permissions, class loading, credentials, network/data access, updates, downgrades and uninstall.

## 94. Mihon downloads, history, backups and background work

### 94.1 Downloads

The inspected download package separates manager, downloader, worker, persistent store, cache, provider, notification and pending-delete handling. A download is a durable operation with state and lifecycle, not merely an HTTP request started by a button.

ComicShelf decision: use one download queue/service. Persist queued/running/paused/failed/completed state, destination, byte progress, retry metadata and provider identity. Download to a unique temporary path, validate HTTP status and content length/range, then atomically promote. Cancellation must stop network and file writes. Retries must not share mutable output paths with old attempts.

### 94.2 History and progress

Mihon has dedicated history models/interactors and database queries/views for history and updates. The reader coordinates chapter-level read state and last-page state; this is richer than one last-opened timestamp.

ComicShelf decision: separate reading-session history from durable issue progress. Store document ID, issue ID, page index/count when known, started/last-read/completed timestamps and session outcome. Reopening a completed issue must not erase completion. Resetting progress must be explicit.

### 94.3 Backup

Mihon has dedicated backup creation/restoration services and domain backup contracts. Backup is a schema-versioned interchange format, not a raw database copy.

ComicShelf decision: export user-owned metadata and references with schema version, checksums and stable IDs. Exclude comic page data by default. Restore supports preview, duplicate policy, validation, staged writes, transaction/rollback and final integrity check. Re-link files separately where SAF grants cannot transfer.

### 94.4 Background jobs

Workers/services are separated from UI lifetimes. Library updates and downloads must survive screen disposal and expose progress through observable state.

ComicShelf decision: background work needs an owner, durable job identity, bounded concurrency, cancellation, retry/backoff, network constraints and observable status. Avoid unbounded Future.wait across arbitrary provider lists or detached widget callbacks for long-lived work.

## 95. Komikku: inherited foundation and verified fork-specific practices

### 95.1 Multiple provenance layers

Komikku's uploaded AGENTS.md describes three origins:
- Mihon base code (no fork marker).
- TachiyomiSY additions (// SY --> / // SY <--, with legacy // EXH blocks).
- Komikku additions (// KMK --> / // KMK <--).

Its instructions require new Komikku behavior to use KMK markers, preserve upstream markers and place Komikku-only strings in i18n-kmk using KMR. Existing upstream strings remain in their own localization modules. This is a concrete provenance practice for a long-lived fork.

ComicShelf decision: we are not creating a Mihon fork. Do not add KMK or SY markers to Flutter code. Document adapted architecture or copied code with source URL, copyright and license; prefer clean-room Dart implementations and maintain a provenance register.

### 95.2 Module additions

Komikku's settings include the Mihon-style app/domain/data/core/source modules plus i18n-sy, i18n-kmk, flagkit and macrobenchmark. It uses centralized version catalogs for Mihon and TachiyomiSY and shared Gradle build logic.

Its agent guide identifies app as UI/ScreenModel/DI/worker composition; domain as use cases/models/repository interfaces; data as SQLDelight and repository implementations; core:common as network/security/storage/utilities; core:archive as archive reading; core-metadata as ComicInfo parsing; source-api/source-local as provider/local-source boundaries; presentation-core as shared components; presentation-widget as home-screen widget; telemetry as optional telemetry; and gradle/build-logic as convention plugins.

The added features sit on top of a modular inherited core rather than replacing it.

### 95.3 Feed implementation

The inspected FeedScreenModel builds a global feed from persisted FeedSavedSearch records and source-specific SavedSearch definitions. It waits for source initialization, resolves each source, then fetches catalogue results. It exposes add/delete/action dialogs and uses domain interactors for listing, counting, inserting, deleting and reordering entries.

A feed is therefore a persisted aggregation of saved source queries, not simply a static latest-updates screen. ReorderFeed is explicitly marked KMK. The implementation uses limited-parallelism IO work and immutable UI state.

ComicShelf decision: feeds are a later provider feature. Model a feed as a saved provider query plus provider identity, display name, enabled state and explicit order. Refresh independently per feed so one failed provider does not blank the entire feed. Limit concurrent requests, preserve partial results and allow retry per feed. Do not build feed UI before provider contract and saved-search persistence exist.

### 95.4 WebDAV and synchronization

The Komikku tree contains SyncManager, SyncDataJob, SyncService, GoogleDriveSyncService, SyncYomiSyncService, WebDavSyncService and SyncNotifier, plus settings and sync-trigger models.

Interpretation: multiple sync transports can implement a shared service contract, while scheduling, settings, notifications and data serialization remain separate concerns.

ComicShelf decision: do not copy this sync design wholesale. Define account/device identity, server-side versioning, conflict resolution and privacy rules before cloud sync. Start with local export/import. Later, separate transport from conflict engine and test offline edits, duplicate devices, deleted records, concurrent progress, retries, partial uploads and server rollback. Sync personal metadata/progress by default, never comic page files.

### 95.5 Classify fork-specific behavior using evidence

A file present in Komikku but not Mihon is not automatically Komikku-authored; it may come from TachiyomiSY, a dependency, generated code or a later upstream change. KMK markers and the fork provenance guide are the primary evidence for Komikku-specific behavior.

When auditing a behavior, find its implementation and call sites, identify KMK/SY/unmarked regions, trace domain contract and persistence, inspect tests/issue notes, then classify it as Mihon inherited, TachiyomiSY inherited, Komikku-added or uncertain.

## 96. Visual design and interaction lessons

The upstream visual language comes from consistent interaction rules and reusable component systems, not merely colors and cards.

Observed patterns worth adapting:
- Persistent five-destination app shell with adaptive navigation.
- Category-aware library browsing with synchronized tabs/pages.
- Dense but legible cover grids, optional list mode and configurable density.
- Toolbar that changes meaningfully in selection mode.
- Contextual item actions and bulk actions rather than many always-visible buttons.
- Clear empty/loading/error states and screen-specific settings.
- Reader chrome shown/hidden independently of page content.
- Distinct viewer implementations sharing page/session models.
- Shared typography, icons, spacing, color roles and reusable presentation components.
- State restoration when switching tabs or recreating screens.

ComicShelf design decision: use Material 3 as a token/component foundation, not as a generic template. Define spacing, typography, radii, surfaces, outlines, elevation, cover ratios, badges and selected states. Keep cover art dominant, library density compact, series/issue detail generous and reader immersive/quiet. Tablet layouts should use two-pane catalogue/detail, wider grids and optional reader controls rather than stretch phone layouts.

Do not copy manga-specific labels, chapter-number assumptions, Japanese reading defaults or language assumptions into Western-comic UX.

## 97. Direct upstream-to-ComicShelf architecture mapping

| Upstream concept | ComicShelf equivalent | Required boundary |
|---|---|---|
| Manga | Series / Volume / Issue / CollectedEdition | Catalog identity separate from ownership and file |
| Chapter | IssueContent / ReadingUnit | A series may have multiple reading units/editions |
| Source | ComicProvider | Versioned capability-based contract |
| SourceManager | ProviderRegistry | Stable provider IDs and lifecycle |
| source-local | LocalLibraryProvider / LocalDocumentRepository | Local content is first-class |
| ReaderPage | ComicPage | Stable page index, dimensions, source and state |
| ChapterLoader | ComicDocumentLoader | Origin-specific loading behind common contract |
| ReaderViewModel | ReaderSessionController | Session, progress, cancellation and resume |
| Viewer implementations | ReaderViewport strategies | Paged, spread, continuous and strip |
| DownloadManager | DownloadQueue | Durable queue, safe temp files, atomic promotion |
| LibraryViewModel | LibraryController | Query state, selection, filters, sort and category |
| SQLDelight repository | Drift/SQLite repository | Schema/query ownership and migration |
| Backup service | BackupExportService / RestoreService | Versioned interchange and validated restore |
| Feed saved search | ProviderFeed | Persisted query, order and isolated refresh |
| WebDAV sync service | SyncTransport | Transport separated from conflict engine |

These are conceptual mappings, not one-to-one ports. ComicShelf must retain Western-comic domain semantics and avoid copying Android/Compose implementation details.

## 98. Implementation rules added after direct source inspection

1. Keep provider metadata, local document state and user-owned collection/tracking state distinct.
2. Every provider record needs stable provider ID and remote identity; title and cover are not identity.
3. Define provider capabilities explicitly; do not infer support from null values or provider names.
4. Local files and imported folders must work without provider setup, network or account.
5. Use one reader session coordinator and common page contract across archive, directory, remote and downloaded content.
6. Page widgets never write directly to the database or own archive/network handles.
7. Serialize progress writes and reject stale session results.
8. Make downloads durable and protect output files with unique temporary paths and atomic promotion.
9. Keep library query/filter/sort/pagination in repositories/database for scale.
10. Persist category and feed order; use stable IDs.
11. Isolate provider feed failures and show partial results.
12. Treat extension signature trust as identity verification, not code sandboxing.
13. Keep executable third-party extensions out of the initial Flutter release.
14. Use schema migrations and populated-database migration tests.
15. Separate local backup/restore from cloud sync; design restore before sync.
16. Dispose screen/session/provider resources deterministically.
17. Adapt upstream visual behavior, not manga-specific semantics.
18. Verify reader, SAF, download, background and process-death behavior on a physical Android device; compilation alone is insufficient.

## 99. What was and was not reviewed in these ZIP archives

Reviewed directly:
- Both root build/settings files and root agent guides.
- Module layouts and source-file distributions.
- Mihon home navigation, library architecture, domain Manga model, SQLDelight manga schema, source API, extension loader and reader ViewModel/loader/viewer structure.
- Komikku fork-provenance instructions, module additions, feed implementation and sync-service inventory.
- Relevant directory inventories for downloads, history, backups, reader modes and source/provider code.

Not completed:
- Literal line-by-line review of all Kotlin/XML/resource files.
- Running either upstream Gradle build or test suite.
- Building/installing either upstream APK.
- Exercising every screen, extension, download, tracker, sync transport or reader mode.
- Reviewing complete upstream Git histories, all issue/PR discussions or every dependency's source.
- Verifying every feature on a physical device.

This is a broad architecture and implementation-pattern audit, not a formal security audit or exhaustive code review. Do not claim every upstream feature has been verified. For a feature selected for implementation, inspect exact source files, tests, migrations and current upstream documentation again before coding.

## 100. Final design principle

Use Mihon as the strongest reference for a mature reader's boundaries, lifecycle, library interaction and provider ecosystem. Use Komikku as evidence of how a fork can extend that foundation with feeds, synchronization and provenance rules. Neither project is a ready-made Flutter architecture, and neither fully models Western-comic collection semantics.

ComicShelf should reproduce the quality of their engineering decisions—not their Android implementation, inherited complexity or manga-specific assumptions.


---

# PART XVII — Comprehensive archive census, comparative code audit, and implementation transfer

## 101. Audit scope, evidence, and limits

This part records a second, materially broader inspection of the two source archives uploaded for this project: the Mihon snapshot (mihon-main.zip) and the Komikku snapshot (komikku-master.zip).

The review is grounded in those extracted snapshots, not in a claim that either archive is the newest upstream commit. The uploaded ZIPs do not include full Git history, and this comparison cannot reconstruct every commit, author, regression or rationale.

The audit used four complementary levels of inspection:

1. **Exhaustive path inventory:** every file and directory in both extracted trees was enumerated. The companion audit index contains one row per file and directory, relative paths, extension, byte size, text line counts where readable, SHA-256, and selected Kotlin declaration/package/TODO counts.
2. **Cross-snapshot comparison:** all shared relative paths were compared byte-for-byte; changed text files were diffed to identify where the fork diverges and where additional inspection is warranted.
3. **Repository-wide static inspection:** build scripts, dependency catalogs, manifests, resources, SQLDelight schemas and migrations, localization, tests, extension/source APIs, and code markers were scanned across both trees.
4. **Focused manual source tracing:** important execution paths were read across their callers, data models, repositories, persistence, UI state and error handling. The risk ledger below identifies the strongest findings.

This is a thorough static architecture and code-path audit, but **not a human line-by-line proof of all approximately 300,000 Kotlin/Kotlin-script lines**. It is also not a formal penetration test, a compiler run, a runtime reproduction of every suspected defect, or a guarantee that future development problems have been eliminated. Treat the exact findings as evidence from the uploaded snapshots and verify them again against the chosen upstream revision before porting code.

The archive inventory includes code and non-code assets. XML, JSON and TOML files in the snapshots parsed successfully with the available parsers; YAML/YML files also parsed successfully. That verifies syntax for those formats only—not Android resource linking, Gradle configuration validity, dependency resolution or app behavior.

## 102. Exhaustive file and folder census

The extracted trees contain:

| Measure | Mihon | Komikku | Combined |
|---|---:|---:|---:|
| Files | 1,505 | 2,301 | 3,806 |
| Non-root directories | 639 | 823 | 1,462 |
| Kotlin .kt files | 959 | 1,417 | 2,376 |
| Kotlin build scripts .kts | 22 | 20 | 42 |
| Kotlin/KTS files | 981 | 1,437 | 2,418 |
| Approx. physical Kotlin/KTS lines | 103,514 | 196,012 | 299,526 |
| Unit-test source files counted | 10 | 39 | 49 |
| androidTest source files | 0 | 0 | 0 |

The line counts are physical text-line counts from the extracted files, not compiler-generated statements or a measure of complexity. The counts are snapshot-specific.

### Mihon top-level module and folder inventory

| Top-level path | Files | Primary responsibility |
|---|---:|---|
| app | 745 | Android application, activities, Compose screens, older screen models, reader, library, source/extension integration, downloads, backup, tracking and orchestration |
| icons | 142 | Material, custom Material Symbol and Simple Icons resources |
| i18n | 138 | Application localization |
| domain | 128 | Domain models, repository contracts and use cases/interactors |
| core | 77 | Shared core utilities and infrastructure, including archive/common/metro/navigation concerns |
| presentation-core | 72 | Shared presentation primitives and design-system foundations |
| data | 63 | SQLDelight database, repository implementations, mapping and persistence |
| presentation-widget | 28 | Reusable presentation widgets |
| gradle | 24 | Gradle convention/build logic and dependency management |
| source-api | 22 | Extension/source-facing contracts and models |
| fastlane | 14 | Release automation |
| .github | 11 | CI and repository automation |
| source-local | 9 | Local filesystem/archive source |
| telemetry | 6 | Telemetry boundary and implementation |
| baseline-profile | 6 | Startup/runtime baseline profile |
| core-metadata | 4 | Metadata-specific core functionality |

Additional root, IDE, release and configuration files are included in the archive count.

### Komikku top-level module and folder inventory

| Top-level path | Files | Primary responsibility |
|---|---:|---|
| app | 1,162 | Application host plus the majority of UI, reader, source, extension, sync, backup and Komikku/TachiyomiSY-derived features |
| flagkit | 256 | Country/flag assets and associated resources |
| domain | 184 | Domain models, repository interfaces and use cases |
| i18n | 138 | Mihon/upstream-derived strings |
| data | 118 | SQLDelight schema, migrations, repository implementations and persistence |
| presentation-core | 91 | Shared presentation components and theme infrastructure |
| core | 72 | Common and archive/core facilities |
| source-api | 56 | Expanded, multiplatform source/extension API |
| i18n-sy | 54 | TachiyomiSY-derived strings |
| i18n-kmk | 40 | Komikku-only strings |
| presentation-widget | 27 | Reusable widgets |
| gradle | 24 | Gradle convention/build logic and version catalog |
| .github | 19 | Workflows, issue/PR templates and repository automation |
| source-local | 11 | Local source and file/archive integration |
| .claude | 11 | Repository-specific agent guidance |
| telemetry | 8 | Telemetry |
| macrobenchmark | 5 | Macrobenchmark setup |
| core-metadata | 4 | Metadata infrastructure |
| .gemini | 1 | Repository-specific assistant configuration |

Additional root, IDE and configuration files are included in the archive count.

### File-type distribution and why it matters

The dominant extensions are Kotlin source, Android XML resources, SQLDelight .sq schema/query files and .sqm migrations, localization/resource assets, SVG/PNG/WebP artwork, Gradle Kotlin scripts, GraphQL operations/schema, YAML workflows, ProGuard rules and documentation.

Do not treat the repositories as “just Kotlin projects.” Changes can break the app through:
- A SQL query or migration even when Kotlin compiles.
- A string-resource key, plural, placeholder or localization module.
- Android manifest permissions, exported components, file-provider paths or network policy.
- Gradle convention plugins, build variants, dependency catalogs or generated source tasks.
- GraphQL operations and server schema assumptions.
- Archive/native-library packaging and ABI configuration.
- Extension ABI compatibility or serialized backup field compatibility.

The companion file index is the exact path-level reference. Use it before creating, renaming or replacing a file copied from either upstream.

## 103. Mihon-versus-Komikku structural and code divergence

The path/hash comparison found:

| Same-path comparison | Count |
|---|---:|
| Paths present in both trees | 1,061 |
| Byte-identical files | 313 |
| Same-path files that differ | 748 |
| Mihon-only paths | 444 |
| Komikku-only paths | 1,240 |

Among common source files, 588 Kotlin files differ, with approximately 38,228 added and 22,810 removed lines in the Komikku-side versions under a same-path textual diff. Fourteen common Kotlin build scripts also differ. The figures are diff statistics, not counts of new features or defects.

The difference is larger than a small patch series. Komikku contains substantial TachiyomiSY-derived functionality and Komikku-specific work, as well as upstream modifications, removals, moved files and new modules. A same-path file being different does not identify who authored the changes or why.

### Fork provenance rules to preserve

The Komikku repository guidance identifies three provenance classes:

- Mihon/base code is upstream-derived.
- TachiyomiSY-derived code is marked with // SY --> and // SY <--; older portions may retain // EXH markers.
- Komikku-only code is marked with // KMK --> and // KMK <--.

When inspecting, copying or updating Komikku-derived code, preserve those markers and do not remove or rewrite the SY/legacy blocks casually. A block that looks unused may be an upstream compatibility boundary or an intentional fork divergence.

Localization is also split by provenance:
- Base/upstream strings belong in i18n and use the base resource accessor.
- SY-derived strings belong in i18n-sy.
- Komikku-only strings belong in i18n-kmk.

Only edit the canonical/base locale files and let the repository's localization workflow propagate translations. Do not add ComicShelf strings to a fork-specific catalog merely because a feature first appeared there.

### The two snapshots are references, not interchangeable source branches

Use Mihon to understand the stable upstream design and mature boundaries. Use Komikku to study how a downstream fork extends those boundaries. Before copying any changed Komikku file:
1. Check whether its changed block is base, SY or KMK.
2. Identify all corresponding models, queries, migrations, resources and tests.
3. Compare the matching Mihon implementation.
4. Decide whether ComicShelf needs the behavior, not whether Komikku happens to have it.
5. Implement the behavior in ComicShelf's architecture with independent tests and attribution where code is copied.

## 104. Module boundaries and dependency direction

### Mihon module shape

Mihon has a recognizably layered structure:
- app: Android composition root, platform entry points, navigation, feature screens and app-specific orchestration.
- domain: app-independent models, repository contracts and use cases/interactors.
- data: repository implementations, SQLDelight adapters, database mapping and persistence.
- source-api: contracts exposed to external sources/extensions.
- source-local: local library integration.
- core:archive: archive-reading primitives.
- core:common: shared platform/core types and utilities.
- core:metro and core:navigation: infrastructure that is not a direct Flutter dependency.
- presentation-core and presentation-widget: shared UI foundations and reusable widgets.
- core-metadata, i18n, icons and telemetry: supporting capabilities.
- baseline-profile: Android performance/startup profile.

### Komikku module shape

Komikku retains much of that shape but changes the boundaries:
- domain and data cover a broader set of features and repositories.
- source-api and source-local are Kotlin Multiplatform projects with commonMain and Android-specific source sets.
- flagkit and separate i18n-sy / i18n-kmk modules support fork-specific presentation and localization.
- macrobenchmark appears instead of Mihon's baseline-profile module.
- core:metro and core:navigation are not present in the same form.
- The app module contains both older eu.kanade... roots and newer mihon... / tachiyomi... layers.

The layering is therefore transitional, not perfectly clean. Some use cases, presentation state and screen models remain in the large app module while newer feature/domain/data code exists in separate modules. Do not assume a package name proves a clean architecture boundary.

### Observed dependency direction

The Komikku Gradle dependencies show the intended direction:
- App composes core, metadata, data/domain, presentation, source, localization and telemetry modules.
- Domain depends on common core and source contracts, not on Android UI.
- Data implements domain-facing persistence and depends on database/source abstractions.
- Presentation modules consume domain models and shared core/localization.
- Source API defines contracts; source-local implements local filesystem/archive behavior.

For ComicShelf, preserve the dependency rule even if initial development starts in fewer Flutter packages: UI depends on application/use-case interfaces; application depends on domain contracts; data implements repository contracts; domain must not import Flutter widgets, SQLite adapters, HTTP clients or platform plugins.

A sensible Flutter package split is:
- app: routes, dependency composition, app lifecycle and platform integration.
- core/domain: entities, value objects, repository contracts and use cases.
- core/data: database, migrations, repository implementations and DTO mapping.
- core/source_api: provider contracts and capability interfaces.
- core/local_source: local folders, archive readers and comic metadata.
- core/reader: page pipeline, reader session, renderer contracts and cache orchestration.
- shared/design_system: theme, typography, controls and shared layout.
- features/library, features/discover, features/updates, features/history, features/reader, features/downloads, features/backup_sync and features/settings.

Do not create all packages merely to match this list. Create them when they establish a real ownership boundary and test seam.

## 105. Application shell, navigation and presentation layout

Mihon's main app shell organizes the primary user destinations around Library, Updates, History, Browse and More. The navigation implementation uses typed destinations, adaptive Material navigation and saveable nested navigation state. The app shell is distinct from the full-screen reader activity.

The library is not one giant composable. It is divided into tab/screen state, content, pager/category pages, item rendering, toolbar and settings concerns. It supports:
- Category tabs and category-specific pages.
- Compact grid, comfortable grid and list presentation modes.
- Search, filter and sort state.
- Selection mode and multi-select actions.
- Bulk add/remove, update, download and category operations.
- Persistent scroll/navigation state and adaptive navigation behavior.

Komikku adds or expands source categories, genre/category browsing, feed screens, merged manga views, library-update error UI and settings/connections screens. It also has a large presentation surface for fork-specific metadata, recommendations, tags and source integrations.

### ComicShelf presentation guidance

Keep the same separation of concerns:
- App shell owns top-level destinations and restoration.
- Feature screen/model owns interaction state and actions.
- Reusable presentation widgets render state without owning repositories.
- A list/grid item is not responsible for fetching its own database record.
- Filters/sort/search should be represented as typed state and applied by a query/use case, not scattered across widgets.
- Bulk operations must be explicit, cancellable where appropriate and transactionally persisted.
- Reader is a dedicated full-screen route/session and should not inherit library navigation state accidentally.

Use Mihon as inspiration for interaction density, information hierarchy and practical browsing controls, not for a pixel-perfect Android-to-Flutter copy. ComicShelf's visual language should remain consistent across phone/tablet sizes and Western-comic metadata layouts.

## 106. Domain model, persistence and data-integrity lessons

### Separate provider facts from user state

Mihon's manga schema separates remote metadata, user-owned metadata and app-managed state. This prevents a source refresh from overwriting the user's reading state or preferences.

Komikku's manga domain model adds a larger legacy data surface, including original metadata and sync/favorite tracking fields. It also overlays SY-style custom metadata from a separate JSON file. That makes the distinction between provider facts and user overrides especially important.

ComicShelf should explicitly distinguish:
- Provider-supplied title, description, cover, creators, dates, issue numbering and status.
- User edits/overrides to those fields.
- Library membership, collection placement, reading status, progress, rating, notes and personal ordering.
- Download/cache state, provider sync state and transient UI state.

A refresh must update provider-owned fields only. It must not silently reset reading progress, user overrides, library membership or personal metadata.

### Stable identity and uniqueness

Mihon's SQLDelight manga schema enforces a unique (source_id, remote_url) identity. The Komikku mangas.sq schema does not provide the equivalent unique constraint on (source, url). Its lookup query getMangaByUrlAndSource uses LIMIT 1, and its insert path has an application-level WHERE NOT EXISTS check. An application-level check is not equivalent to a database uniqueness constraint when concurrent operations or other insert paths exist.

This is an important design choice for ComicShelf: enforce identity in the database. Prefer a stable provider ID plus provider-owned remote identifier/canonical key, not only a display title or a mutable URL. If the same comic can be imported from multiple providers, represent provider records separately and optionally link them to one canonical work/series entity.

For local files, use a stable file/library identity that survives a rename when possible, and keep path changes separate from the logical comic identity.

### SQLDelight and migration discipline

Komikku's data layer contains 23 .sq files and 48 .sqm migration files. Mihon contains 12 .sq files and 22 .sqm files. The Komikku schema contains tables/queries for categories, chapters, feeds, history, library update errors, manga, manga/category relationships, merges, saved searches, search metadata/tags/titles, sources, tracking and sync state. It also uses read-oriented views such as history, library, updates and library-update-error views.

Its library/history/update views calculate aggregate data in SQL. This is a valuable performance pattern: calculate counts, latest-read values, unread totals and category associations in a repository query/read model rather than repeatedly asking for related entities from each UI row.

Migration 48 adds a favorite-modified timestamp trigger conditioned on an actual favorite-state change. This avoids ordinary metadata/library-refresh updates changing the timestamp used to resolve sync precedence. The broader rule is that sync metadata must change only when the corresponding user action really changes the synchronized field.

For every ComicShelf schema change:
1. Update the canonical schema/query.
2. Add a forward migration; never edit an already-shipped migration to fix history.
3. Keep migration order and migration metadata deterministic.
4. Test an empty database and representative databases from previous versions.
5. Test rollback/restart behavior where supported.
6. Update generated schema snapshots if the chosen SQLite code generator requires them.
7. Preserve IDs and foreign-key relationships; verify cascade behavior.
8. Add database-enforced unique constraints for identity invariants.
9. Test migrations with realistic data volume and interrupted upgrades.
10. Keep serialization/backup compatibility separate from SQL schema versioning.

### Custom metadata persistence defect found in Komikku

File: data/src/main/java/tachiyomi/data/manga/CustomMangaRepositoryImpl.kt

The set() method removes an entry from customMangaMap when all custom fields are null, then calls saveCustomInfo(). In saveCustomInfo(), the file is deleted and rewritten only when the serialized map is non-empty. When the last custom entry is removed, the map is empty and the old edits.json is left on disk. On a later process start, fetchCustomData() can read the stale file and restore the supposedly deleted override.

This is a concrete static persistence bug in the uploaded snapshot. Fix pattern for ComicShelf: atomically replace the persisted file even when the new collection is empty (or delete the file when empty), and test adding an override, removing the final override, killing/restarting the process and confirming that no stale override returns. Prefer a transactional database table for user overrides rather than a loosely coupled JSON sidecar once the feature is central to the product.

## 107. Source/provider APIs, extension system and local comic support

### Remote source contract

The upstream source abstraction is deliberately separate from the app's own Manga/Chapter domain entities. Source-side models such as SManga and SChapter are mapped into domain models. This protects the database and UI from an extension's implementation details.

The common source capabilities include:
- Stable source identifier, name and language.
- Optional latest-update support.
- Filter definitions and source-specific search.
- Popular, latest and search listing operations.
- Manga/series detail refresh.
- Chapter/page-list retrieval.

Komikku expands the source API and includes optional capabilities such as login, follows, metadata, namespace, page previews, random content, URL import/resolution and related manga. Its source API and local-source modules are Kotlin Multiplatform, with platform-specific implementation boundaries. Deprecated RxJava-based methods remain in the ABI surface for compatibility with older extension implementations.

### ComicShelf provider architecture

Use a small stable base contract and optional capability interfaces. A provider that cannot return latest updates should not implement a fake/latest method. A provider that supports login or metadata should expose those capabilities explicitly. Avoid one giant provider interface with dozens of mandatory methods.

Each adapter should:
- Have a stable provider ID distinct from its display name.
- Declare capabilities and supported operations.
- Map provider DTOs to ComicShelf-owned domain entities.
- Normalize stable remote IDs and canonical URLs.
- Handle pagination, rate limits, retries and cancellation.
- Preserve provider errors as typed outcomes, not empty-success responses.
- Version its adapter contract and test compatibility.
- Avoid leaking provider-specific DTOs into widgets or database models.

### Extension security

Mihon-style extension installation uses APK/package metadata, version compatibility, signature identity/fingerprint checks, package installation and a delegate-last class loader. These mechanisms help establish compatibility and signing-key continuity; they do not sandbox arbitrary extension code or prove that the code is safe.

ComicShelf should not equate “downloaded from a repository” or “signature matches” with a safe execution environment. For a Flutter app, do not download and execute arbitrary Dart code from providers. Prefer declarative provider manifests and tightly scoped HTTP/provider adapters, or a separately permissioned plugin process/runtime with a deliberately narrow API. Never expose unrestricted app storage, authentication tokens or arbitrary file access by default.

Provider permissions should be explicit, reviewable, revocable and least-privilege. A provider should not be able to read the whole library simply because it can perform search.

### Local source and Western comic metadata

The local source and metadata code is particularly relevant to a Western-comic reader. The source tree contains archive and directory page loaders, archive tooling, EPUB handling and parsing support for comic metadata such as ComicInfo.xml / .cbm-style metadata.

The archive path includes support for common comic/archive formats such as CBZ/ZIP and CBR/RAR, with additional archive formats handled through the archive library. Local directories and downloaded files are separate source cases; they should not be collapsed into a single assumed URL flow.

This is useful groundwork, but the underlying Mihon/Komikku domain is still centered on manga/series and chapters. ComicShelf must model Western comic concepts deliberately:
- Publisher and imprint.
- Series/work and issue.
- Volume, issue number, annual/special/one-shot classification.
- Arc/event and collection membership.
- Writers, pencillers, inkers, colorists, letterers, cover artists and editors.
- Original publication date and release date.
- Multiple cover/variant editions where relevant.
- ISBN/UPC or another external catalog identifier when supplied.
- Local file metadata and user overrides.

Do not force issue numbering, one-shots, annuals, collected editions or arcs into a manga-chapter field if that loses important semantics. A manga-like “chapter” abstraction may still be useful for sequential reading, but it should not be the canonical identity for a Western issue.

## 108. Reader architecture, page loading and lifecycle

The reader is a separate product subsystem, not a page embedded in the library. Mihon uses a dedicated ReaderActivity and ReaderViewModel. The reader session restores the comic/manga, chapter/issue and page position from saved state, and writes progress through a serialized path so concurrent page/position events do not corrupt one another.

The load pipeline chooses a loader according to the content location and state. The inspected loader families include:
- Archive page loader.
- Directory page loader.
- Downloaded-page loader.
- HTTP/remote page loader.
- EPUB page loader.

A shared page-loader abstraction hides where a page came from. The viewer family is separately responsible for presentation and navigation:
- Paged reader.
- Continuous/webtoon reader.
- WebGPU-oriented path.
- Page navigation, transitions and zoom/subsampling behavior.

The HTTP loader uses bounded concurrency, prioritized work, per-page coordination to avoid duplicate fetch/cache writes and adjacent-page preloading. The archive path can stream or stage page data depending on source and memory needs. Downloaded content has its own loader rather than pretending it is a network response.

### Required ComicShelf separation

Keep at least these boundaries:
1. **Reader session:** current issue, page, direction, settings snapshot, restoration state and lifecycle.
2. **Page source/loader:** resolves pages from local files, archives, cache, downloads or remote providers.
3. **Page repository/cache:** cache key, disk/memory policy, invalidation and cleanup.
4. **Renderer/viewer:** paged, continuous and any additional modes.
5. **Input/navigation:** tap zones, swipe, keyboard/remote controls, orientation and reading direction.
6. **Progress writer:** serialized/debounced persistence and synchronization with app state.
7. **Preloader:** bounded, prioritized neighbor-page work that cancels when the user changes issue or exits.

Never let a widget independently download and cache the same page. Never let a stale loader callback update the new reader session. Associate asynchronous work with a session/generation identifier and cancel it on session change. Keep memory use bounded for high-resolution scanned pages; decode only what the current viewport and prefetch window require.

Reader lifecycle tests must include process recreation, rotation/resizing, app background/foreground, source failure, corrupt archive, missing page, large page, rapid page changes, download completion during reading and opening an issue from a restored deep link.

## 109. Library update, downloads, history and tracking

### Downloads

Mihon separates download orchestration into manager, downloader, workers, storage/provider access, cache, notifications and pending-delete handling. This avoids coupling a reader's HTTP request to the long-lived download queue.

ComicShelf should retain separate operations for:
- On-demand page loading.
- Explicit issue download.
- Background batch download.
- Cache warming/preloading.
- Cleanup and deletion.

Use one shared download repository/queue, not separate ad hoc download paths inside individual screens. Persist enough state to recover interrupted work. Verify free space, partial-file cleanup, file naming/collision strategy and provider changes. Do not mark a download complete before the final file passes integrity/length checks and is atomically moved into its completed location.

### Background library update

The upstream projects group update work by source/provider and bound concurrency. Komikku also persists per-item update errors. A source that fails should not prevent unrelated sources from being updated.

For ComicShelf:
- Bound provider concurrency and per-provider requests.
- Respect pagination, rate limits, cancellation and network constraints.
- Re-check cancellation between batches/items.
- Persist partial successes and typed failures.
- Never use unstructured global-scope tasks for app work.
- Distinguish “not checked,” “checked with no changes,” “failed,” “unsupported” and “skipped by user rule.”
- Expose why an update was skipped or failed in a useful UI.

### History and tracking

History is a separate persisted concept from library membership. Tracking services such as AniList, Kitsu, MyAnimeList, Komga/Komga-like servers and others are separate adapters, and authentication/OAuth lifecycle is not a screen-level concern. Komikku includes tracker integrations and fork-specific metadata/search. Some tracker flows still have TODO/incomplete-search markers in the snapshot.

For ComicShelf, make tracking optional and isolated. A tracker outage must not block local reading. Keep remote tracking IDs and sync timestamps separate from provider IDs. Queue and retry remote updates without losing local reading progress. Explicitly test unlink/relink, expired credentials, duplicate matches and partial update failures.

## 110. Komikku feeds, saved searches and browse behavior

Komikku adds a feed subsystem that combines persisted feed-to-saved-search relationships with the source manager. The global feed screen waits for sources to initialize, resolves saved searches, requests latest updates when a source supports them or popular listings otherwise, applies stored filters and maps source records into local/domain manga models. It deduplicates by source URL and can hide items already in the library. Per-source feeds add source-scoped behavior, ordering and actions.

This is a useful pattern for ComicShelf's Discover/Subscriptions area: persist a saved query independently from each place where it is displayed; a feed references the saved query and a provider. Keep ordering in persistence and keep the UI as a projection of the source/feed state.

### Feed limit off-by-one

Files:
- app/src/main/java/eu/kanade/tachiyomi/ui/browse/feed/FeedScreenModel.kt
- app/src/main/java/eu/kanade/tachiyomi/ui/browse/source/feed/SourceFeedScreenModel.kt

The global and per-source hasTooManyFeeds() checks compare the current count with MaxFeedItems using >. With a declared maximum of 20, a count of exactly 20 is not considered too many, so one more item can be added. The check-then-insert path is also not a database-enforced invariant. Treat this as a confirmed off-by-one logic defect in the uploaded snapshot; add tests for counts 19, 20 and 21 and enforce a limit atomically if the cap is a hard product rule.

### Malformed saved filters fail open

FeedScreenModel.getFilterList() catches saved-filter JSON decoding failures and returns an empty FilterList. That prevents a crash but can silently broaden the results because the saved constraints no longer apply. Prefer a typed invalid-saved-search state, preserve the original serialized value for repair/export, show the user that the filter could not be loaded and do not silently present unfiltered results as though the saved query was honored.

### Feed behavior tests required for ComicShelf

Cover invalid/deleted providers, unsupported latest capability, saved query migration, malformed filter JSON, duplicate IDs/URLs, hidden-in-library filtering, empty feed, partial provider failure, cancellation, ordering persistence, provider initialization delay and hard-limit enforcement. A UI test should confirm that reordering and deleting feeds do not lose the saved search itself.

## 111. Backup, restore and cross-device synchronization

Mihon separates backup creation, backup models, restoration and restore jobs. Komikku extends backup serialization with additional fields and implements sync services including SyncYomi, Google Drive and WebDAV. Sync logic builds a backup-like payload, merges local/remote data and then pushes it with a revision/ETag condition.

The inspected sync model merges library state and related records such as categories, sources, preferences and chapter progress. Favorite modification timestamps help resolve cross-device changes. The sync test suite includes merge cases for later favorite removal, re-addition, newer state/version and missing timestamps.

### Backup compatibility rules

- Treat backup format as a public, versioned data contract.
- Preserve existing protobuf field numbers forever once released; never reuse a retired tag.
- Add optional fields with safe defaults and migration logic.
- Test old backup restore into a new app and new backup downgrade behavior.
- Restore into staging or a transaction; validate before replacing user data.
- A backup parse failure must never be treated as an empty/missing backup.
- Keep backup schema version separate from local SQL schema version.
- Test truncated, corrupt, oversized and partially written backups.
- Expose restore conflicts and partial failures; do not silently discard local edits.

### Static WebDAV findings in the uploaded Komikku snapshot

File: app/src/main/java/eu/kanade/tachiyomi/data/sync/service/WebDavSyncService.kt

The following behaviors deserve explicit remediation/tests before adapting the pattern:

1. **Folder creation occurs outside the main error-handling block.** doSync() calls ensureFolderExists() at line 103 before entering its try at line 104. A network or WebDAV error at that step can escape the method's own notifier/error-return path.
2. **Unreadable remote backup can be treated as absent.** pullSyncData() reads the response body and tries to decode protobuf. A decode exception is caught and returned as (null, ""). doSync() interprets a null remote backup as a first-time/missing remote and calls pushSyncData() with an empty ETag. That push omits If-Match, so an existing corrupt/unreadable remote file may be overwritten without optimistic concurrency protection. A corrupt remote backup must be a hard error or quarantined, never equivalent to HTTP 404.
3. **HTTP 412 conflict is reported but not propagated.** pushSyncData() displays a conflict warning for SC_PRECONDITION_FAILED but returns normally. doSync() then returns finalSyncData.backup; its caller can interpret a non-null backup as successful sync even though the remote write did not occur. Make the push result typed (success, conflict, failure) and ensure a conflict produces a non-success result.
4. **Invalid settings can follow a no-op success-shaped path.** pullSyncData() returns (null, "") when validation fails, while pushSyncData() returns normally when validation fails. Ensure doSync() reports invalid configuration as a typed failure instead of returning the local backup as though the operation completed.
5. **Remote response size is unbounded in the current read path.** The successful download path uses readBytes() with no explicit maximum size. Enforce a configured backup-size limit before decoding and stream safely where possible.
6. **Not every response branch closes the response explicitly.** The 304 and 404 branches return without an explicit close/use scope in the inspected function. Use response-body/response use handling on every branch.
7. **ETag preconditions must be mandatory when overwriting an existing remote object.** If the remote exists, a missing ETag should not silently disable If-Match. Distinguish “remote absent” from “remote exists but revision unavailable.”
8. **Folder and endpoint security needs a narrower policy.** Sync configuration should require HTTPS by default. The upstream app's network_security_config.xml allows cleartext traffic globally to support some sources; that broad source compatibility policy should not be copied as the default for backup/sync endpoints.

These are source-level findings, not runtime reproductions against a live WebDAV server. No dedicated WebDAV service tests were present in the inspected Komikku unit-test inventory.

### Better sync state machine for ComicShelf

Implement sync as explicit phases:
1. Validate endpoint, TLS, account and permissions.
2. Fetch remote metadata/ETag and distinguish NotFound, Unchanged, Found, Unauthorized, Conflict, TransportError, TooLarge and Corrupt.
3. Parse and validate remote backup; never convert parse failure to NotFound.
4. Merge into a staged local candidate without mutating live state.
5. Upload with mandatory conditional write when a remote revision exists.
6. Treat 412 as conflict and retain both local/remote copies for user resolution.
7. Only apply staged local changes and update last-sync timestamps after the remote write has succeeded or the chosen sync contract explicitly allows a local-only result.
8. Persist diagnostic status without logging credentials, tokens or comic content.

Sync is a data-integrity feature. Prefer conservative failure over silent overwrite.

## 112. Android platform, network and security surfaces

The Komikku Android manifest includes network, notification, background-work, wake-lock, package-install/update and storage-related permissions, plus exported activities/components for entry points, callbacks and integrations. It uses file-provider paths and a Shizuku-related provider. The app also declares broad package visibility and storage capabilities needed by its Android-specific behavior.

The inspected network_security_config.xml sets cleartext traffic as permitted at the base configuration to support some source providers. That is a product trade-off in the upstream Android app; it is not a default ComicShelf policy.

For ComicShelf, review every permission against a user-visible feature and platform version:
- Prefer the Storage Access Framework or scoped access to user-selected directories over broad filesystem access.
- Request notifications only when the user enables or uses features that need them.
- Keep background data work observable and cancellable.
- Minimize exported activities, receivers and providers; validate every incoming URI/intent.
- Use HTTPS for account, backup, sync and provider traffic unless a user has explicitly configured a trusted local endpoint and understands the risk.
- Never log Authorization headers, tokens, credentials or full private WebDAV URLs.
- Do not assume a URL, extension repository, package signature or file extension is trustworthy.
- Treat ZIP/CBZ/CBR/EPUB and image parsing as untrusted-input boundaries; enforce size, entry-count, path-traversal, decompression and image-dimension limits.
- Verify archive extraction cannot write outside the target directory.
- Keep provider and WebView content isolated from privileged app actions.

The Flutter implementation must review Android and iOS permission/plugin behavior independently. Do not copy an Android permission list into a cross-platform application without mapping each capability to a platform-specific need.

## 113. Build system, dependency and CI findings

The Komikku snapshot identifies the following build stack in its version catalogs/wrapper:
- Gradle wrapper: 9.8.2 distribution.
- Android Gradle Plugin: 9.4.1.
- Kotlin Gradle tooling: 2.4.20.
- Coil: 3.5.0.
- OkHttp: 5.3.2.
- SQLDelight: 2.3.2.
- Kotlin coroutines/serialization: 1.11.0.
- Compose BOM: 2026.12.00.
- Android min SDK 26, target SDK 36, compile SDK 37.2, NDK 29.
- JDK 21 for the build and Java/Kotlin bytecode target 17.

These values describe the uploaded archive, not an instruction to copy the same dependency versions into Flutter or assume these values remain current. Mihon uses a different set of build variants and includes baseline profiling; Komikku includes debug, release, release-test, FOSS, preview and benchmark-style configuration.

Build configuration is split across root settings, module build files, Gradle convention plugins and version catalogs. Update dependencies centrally and inspect the convention plugin before changing a module's build file. The CI workflows include formatting, build/dependency checks and unit-test tasks; use them as the source of truth for repository checks.

### Verification attempted for this audit

The available environment has OpenJDK 21 but no configured Android SDK. Running the Komikku Gradle wrapper attempted to download the pinned Gradle 9.8.2 distribution and failed because services.gradle.org could not be resolved in this environment. Consequently:
- No Gradle build completed.
- No upstream unit tests were executed.
- No Android APK was built or installed.
- No device/emulator behavior was verified.

Do not report these snapshots as build-verified. A developer workstation/CI run with the correct SDK, JDK and network access is still required.

## 114. Test inventory and test gaps

The archive inventory counted 10 Mihon unit-test source files and 39 Komikku unit-test source files. Neither archive contains an androidTest source file in the inspected tree.

Komikku tests cover a wider set of areas including source extensions, global search/deep links, extension-store refresh, MangaDex authentication/follows, trackers, migrations, markdown rendering, screen serialization and sync merge logic. The sync merge tests do not amount to a WebDAV transport/conflict test suite.

The most consequential gaps exposed by this review are:
- No test for CustomMangaRepositoryImpl persistence when deleting the final override.
- No feed cap boundary test for 19/20/21 entries.
- No malformed saved-filter behavior test that proves filters are not silently dropped.
- No HTTP/WebDAV tests for corrupt remote backup, missing ETag, 412 conflict, invalid config, folder-creation failure, oversized response or response closure.
- No migration test for every historical schema path and realistic production data.
- No dedicated reader lifecycle suite covering process recreation and source/page failures.
- No comprehensive extension-security boundary test.
- No device/UI automation suite in these snapshots.

ComicShelf must not copy the apparent upstream test-to-feature ratio. Establish tests at the repository boundary while the app is still small.

### Minimum ComicShelf test gates

- Domain unit tests for issue identity, issue numbering, collection membership, reading state, progress and merge policy.
- Repository tests against a real temporary SQLite database.
- Migration tests from every released schema.
- Provider contract tests for capability declarations, pagination, mapping, cancellation, HTTP failures and malformed responses.
- Local source tests for archive traversal, corruption, metadata parsing and large files.
- Reader tests for stale requests, session restoration, cache keys, page ordering and progress writes.
- Download tests for retries, cancellation, partial files, duplicate jobs and storage exhaustion.
- Feed/saved-search tests for boundaries and malformed saved filters.
- Backup/sync tests for schema compatibility, atomic restore, conflict, corrupt remote, conditional write and partial failure.
- Widget tests for empty/loading/error/loaded/selection states and accessibility.
- Android integration/device tests for permissions, SAF, lifecycle, notifications, background work and deep links.

## 115. Risk ledger: findings to avoid inheriting

The findings below are based on the uploaded Komikku snapshot. “Confirmed static behavior” means the relevant branch/logic is visible in source; it does not mean a runtime incident was reproduced.

| Severity | Finding | Evidence | Required ComicShelf safeguard |
|---|---|---|---|
| High | Corrupt/unreadable WebDAV backup can be treated as absent and overwritten | WebDavSyncService.kt, pullSyncData() decode catch around lines 144–148 and doSync() null-remote branch around 107–117 | Model corrupt vs missing distinctly; preserve remote; conditional writes |
| High | HTTP 412 conflict is surfaced but sync method returns a backup-shaped result | WebDavSyncService.kt, pushSyncData() lines 180–185 and return from doSync() line 117 | Typed sync result; conflict is not success |
| High | Custom metadata deletion can reappear after process restart | CustomMangaRepositoryImpl.kt, lines 48–60 | Delete/replace empty persistence; restart regression test |
| Medium | Feed max 20 permits a 21st item | FeedScreenModel.kt line 189; SourceFeedScreenModel.kt line 166; constant line 413 | Boundary and atomic cap tests |
| Medium | Malformed saved filter silently becomes empty filter list | FeedScreenModel.kt, lines 344–353 | Surface invalid saved query; do not silently broaden |
| Medium | WebDAV folder creation is outside doSync() try/catch | WebDavSyncService.kt, lines 102–104 | Put whole operation under typed error boundary |
| Medium | WebDAV response body is read without a maximum size | WebDavSyncService.kt, line 142 | Enforce size limits and streaming decode |
| Medium | WebDAV 304/404 branches lack explicit response-use closure | WebDavSyncService.kt, lines 136–139 | Close response/body in all branches |
| Medium | Global cleartext network policy is broader than backup/sync needs | network_security_config.xml, lines 3–5 | Require TLS for sync and minimize cleartext exceptions |
| Medium | Manga URL/source uniqueness is not enforced at the Komikku DB level | mangas.sq, getMangaByUrlAndSource lines 77–82 and insert guard around 257; compare Mihon's unique constraint | Add database uniqueness over stable provider identity |
| Medium | Library code contains documented N+1 merged-manga lookups | LibraryScreenModel.kt, lines 464–466 and 797–799 | Batch query/preaggregate read models |
| Medium | SY favorites sync has an explicit partial-apply TODO | exh/favorites/FavoritesSyncHelper.kt TODO concerning applying database changes only after sync | Stage remote changes and commit transactionally |
| Low/Medium | Invalid endpoint settings can follow a no-op return path | WebDavSyncService.kt, validation early returns in pull/push methods | Return typed configuration failure |
| Medium | Remote endpoint without ETag can be overwritten without conditional protection | WebDavSyncService.kt, lines 167–172 | Require revision token for existing remote objects |

Do not copy these behaviors into ComicShelf. When an upstream implementation is otherwise useful, port the intended feature while correcting the data-integrity and error-state model.

## 116. Direct upstream-to-ComicShelf transfer map

| Upstream concept | Keep the engineering idea | ComicShelf adaptation |
|---|---|---|
| Library tab/category/filter/sort model | Typed, persisted library state and separate rendering modes | Series/issue library with publisher, volume, arc and collection filters |
| Manga/Chapter domain separation | Provider models separated from app-owned models | Series, issue, volume, arc, edition and file entities |
| SQLDelight repositories/views | Explicit persistence, migrations and aggregate read models | SQLite/Drift or selected Flutter database with unique IDs and migration tests |
| Source API + SourceManager | Capability-based adapters and centralized provider lifecycle | Versioned ComicShelf provider contract and provider registry |
| Source-local + archive readers | Local files are a first-class provider | SAF-selected folders, CBZ/CBR/ZIP/EPUB parsing, ComicInfo support |
| ReaderActivity + loaders + viewers | Reader session, page loader and renderer are separate | Dedicated reader route with paged/continuous modes and session-safe async work |
| HTTP loader priority and bounded concurrency | Avoid duplicate requests and runaway prefetch | Prioritized page queue with bounded workers and cancellation |
| DownloadManager/Worker/Provider | Durable downloads separate from viewing | Persisted download queue and atomic completed-file promotion |
| Library update worker | Group, throttle and cancel provider updates | Per-provider concurrency/rate limits and item-level status |
| BackupCreator/Restorer | Versioned backup contract and isolated restore pipeline | Staged, validated backup import/export |
| Komikku sync + ETag | Optimistic concurrency for cloud sync | Revision-aware merge with explicit conflict UI |
| Saved searches/feeds | Persist query definitions independently from feed presentation | Provider search subscriptions with validation and cap invariants |
| Komikku fork markers | Preserve code provenance and separation | Keep ComicShelf implementation independent; record upstream attribution for copied snippets |

## 117. Implementation order that reduces avoidable rework

Implement in dependency order, not by copying whichever screen looks easiest:

1. Define the Western-comic domain vocabulary and stable identity rules.
2. Define the provider contract and optional capability model.
3. Define the local database schema, unique constraints and migration/test policy.
4. Implement local file access and metadata extraction first; it provides a reliable offline foundation.
5. Implement repository/use-case boundaries and the library read model.
6. Implement the reader session, page loader, cache, progress writer and one reliable viewer mode.
7. Add provider discovery/search/details and then updates.
8. Add downloads and background scheduling with bounded concurrency.
9. Add saved searches/feeds only after provider pagination and filter serialization are stable.
10. Add backup/restore before cloud sync; validate backup compatibility and atomic restore.
11. Add cross-device sync only after merge semantics, conflict policy and recovery are tested.
12. Add tracking integrations and optional external services behind independent adapters.
13. Add visual polish, animation, tablet layouts and advanced reader modes without changing domain/persistence invariants.

At each stage, add tests for the invariant before expanding the UI. The most expensive future bugs will come from identity, migrations, reader lifecycle, asynchronous cancellation and sync conflict semantics—not from missing decorative components.

## 118. Final audit boundary and usage

The generated companion audit index contains:
- One row for each of the 3,806 files.
- One row for each of the 1,462 non-root directories.
- Same-path comparison results.
- Textual diff statistics for changed source/config/resource text files.

Use it as the path-level index when investigating a subsystem. This inventory is generated from the uploaded ZIP snapshots and is a research aid; it is not a replacement for upstream documentation, project history, current source review or runtime tests.

The strongest transferable lessons are:
- Mihon provides the clearest reference for mature reader, library, source, download and application lifecycle boundaries.
- Komikku demonstrates how a fork can extend those foundations with saved-search feeds, richer source capabilities, metadata and cross-device synchronization.
- The fork also illustrates why provenance, migrations, identity constraints, conflict semantics and negative-path tests matter.
- ComicShelf must adapt the concepts to Western comic series/issues/editions and a Flutter runtime rather than reproduce Android activities, Compose, Kotlin APIs or manga-only assumptions.

This audit should materially reduce foreseeable architectural and data-integrity mistakes, but it cannot guarantee that it solves any fixed percentage of future development problems. Keep the risk ledger and test gates as active engineering requirements, and re-check the exact upstream files whenever a feature is selected for implementation.

## 119. GitHub contribution and pull-request conventions (Mihon/Komikku audit)

### 119.1 Evidence and scope

The contribution workflow was sampled from public Mihon (mihonapp/mihon) and Komikku (komikku-app/komikku) pull requests, branch refs, descriptions, review submissions and inline review threads available on 14 December 2026. This is an observed convention sample, not a claim that every upstream PR follows one mandatory template. Examples included Mihon #4292, #4425 and #4426, and Komikku #2079, #2080 and #2081.

Detailed examples and links are recorded in [GitHub contribution workflow audit](docs/research/GITHUB_CONTRIBUTION_WORKFLOW_AUDIT.md).

### 119.2 ComicShelf branch and PR title convention

Use one branch and one pull request for one reviewable, coherent change. Prefer these branch prefixes:

- `feat/<scope>-<short-slug>` — user-visible capability.
- `fix/<scope>-<short-slug>` — correctness/regression fix.
- `perf/<scope>-<short-slug>` — measured performance work.
- `refactor/<scope>-<short-slug>` — behavior-preserving structural work.
- `test/<scope>-<short-slug>` — test-only change.
- `docs/<short-slug>` — documentation/research/agent guidance.
- `chore/<short-slug>` — tooling or maintenance.

Use conventional PR titles: `<type>(<scope>): <imperative, specific outcome>`. Keep the title short enough to scan and describe the user/technical outcome, not an implementation diary. Do not copy upstream's occasional inconsistent branch casing or unprefixed branch names; those are observed variations, not our target convention.

### 119.3 Required PR description structure

Every non-trivial ComicShelf PR must use these headings, in this order, and fill them with concrete information:

1. `## Summary` — what changes and why; link the issue with `Fixes #N` or `Relates to #N` when applicable.
2. `## Problem` — current behavior, reproducible symptom and root cause when established. Do not state a suspected cause as fact.
3. `## Changes` — concise file/component-level bullets describing the actual implementation and important design decisions.
4. `## Testing` — exact commands and outcomes (format, analyze, focused tests, full tests, Android build); include added regression coverage.
5. `## Manual verification` — device/model/Android version and actual scenarios checked. If not performed, say `Not yet verified on a physical device` and list the precise checks still needed.
6. `## Limitations and follow-ups` — unsupported paths, trade-offs, deferred work and known edge cases. Say `None known` only after review.
7. `## Review notes` — scope boundaries, migration/compatibility implications, risky code paths and anything reviewers should specifically inspect.

For UI changes, include before/after screenshots or a short recording with meaningful captions. For reader/performance changes, report measured device, archive/page characteristics, cold/warm timings and frame/memory observations when available; never label an unmeasured change as smooth or faster. For substantial multi-step agent work, an optional collapsible `<details><summary>Implementation/decision history</summary>` section may preserve decisions, but it must not replace the concise summary, testing or limitations.

### 119.4 Review and readiness workflow

- Open work as a draft while implementation, CI or required device verification is incomplete. Mark ready only when the description is accurate, the diff is self-reviewed, required CI is green and all required manual checks are complete or explicitly accepted as a documented residual gate.
- Treat CI and device verification as separate evidence. A successful build/test run does not prove Android SAF, process-death, gesture, visual or low-memory behavior.
- Review every inline thread and submitted review. For each actionable finding, either fix it in a follow-up commit and verify the new head, or reply with a concise technical reason for not changing it. Do not silently ignore review feedback.
- Resolve threads only after the issue is actually addressed or the reviewer accepts the explanation. Re-check that the thread is resolved/outdated and that the final PR head contains the fix.
- After each review-driven push, rerun the relevant tests and wait for the new CI/review checks before claiming the PR is ready. Automated review bots are supplemental reviewers, not substitutes for human review or project tests.
- Keep PR scope narrow. Split unrelated fixes. If work genuinely depends on another unmerged PR, document the dependency and target the correct feature branch; do not retarget a stacked PR to `main` merely to make it appear independently mergeable.
- Before merge, verify the base branch, head branch, dependency order, current head SHA, mergeability, CI on that exact head and outstanding review threads. Never infer merge readiness from an earlier commit's green checks.

### 119.5 Upstream-specific conventions are not copied blindly

Komikku's `// KMK -->` / `// KMK <--` ownership markers protect its fork-specific Kotlin changes from upstream syncs. They are specific to Komikku's upstream/fork maintenance model. ComicShelf must not add these markers to Dart/Kotlin code unless ComicShelf itself adopts and documents an equivalent ownership policy. Adopt the underlying principle instead: make ownership and intentional local divergence explicit in comments/docs where an upstream sync could overwrite code.

### 119.6 Review quality standard

A good review comment identifies the affected behavior/path, explains a concrete failure mode and gives an actionable correction or test. Prioritize correctness, data loss, lifecycle/concurrency, security, performance regressions and platform compatibility. Avoid style-only blocking comments when formatter/linter rules already decide the matter. The author must verify the fix rather than treating an automated bot's acknowledgement as proof.


---

## 120. Reader progress ordering and failed-open cleanup (14 December 2026)

The reader reliability roadmap identified two remaining lifecycle risks after the reader performance work:

- Progress persistence was invoked independently from the debounce timer, app lifecycle callbacks and route disposal. Each call read the session state after awaiting the database provider, so multiple asynchronous writes had no explicit ordering guarantee.
- `ReaderScreen._openDocument` opened the archive before loading progress, bookmarks and reader preferences. If a later database read failed, the catch path displayed an error but did not close the newly opened document and its archive worker.

The corrective implementation on branch `fix/reader-progress-write-order`:

1. Captures comic ID, zero-based page index and page count at the moment each save is requested.
2. Sends captured snapshots through a FIFO `ReaderProgressWriteQueue`. A failed write does not poison the queue or prevent later progress writes.
3. Closes a newly opened document on every path where the screen does not adopt it.
4. Closes the previously active document only after the replacement document and its saved state have loaded successfully.
5. Adds unit tests for write ordering and queue recovery after a failed write.

The queue tests are automated coverage of the ordering primitive. The full Flutter CI and physical Android lifecycle checks remain separate validation gates. In particular, background/route-exit durability and opening a comic while the database becomes unavailable must still be checked on a device before release.

## 121. Detailed delivery roadmap

The implementation-ready milestone plan, work packages, acceptance criteria, cross-cutting definition of done and release gates are maintained in [docs/ROADMAP.md](docs/ROADMAP.md). Treat it as the execution companion to Part IX. The roadmap is planned scope, not a claim that listed features are implemented; re-audit the active branch before starting each milestone.



## 122. Grouped reader settings surface

PR #31 (merged into main on 15 December 2026) replaces the long reader-settings popup menu with a scrollable bottom sheet. The settings are grouped into reading mode, direction, spread layout, page appearance, background and image fit. The sheet returns typed actions to the existing reader handler; state changes and persistence remain owned by the reader screen.

The change is a control-layout improvement only. It does not establish page-turn performance or Mihon/Komikku parity. Verify compact-height phones, landscape, gesture navigation and display cutouts on physical Android hardware. Keep visible-page priority/cancellation and timing instrumentation as separate follow-up work packages.


## 123. Reader settings and request-pipeline delivery status (15 December 2026)

PR #31's grouped reader settings bottom sheet is merged into `main` at `d9d8e6e26228787832d2ce5a4bff25485fbf918a`. PR #33 is also merged into `main` at `47a867bbb1b4079091a0ffce5f12b6c1f6c7946e`; the CBZ request pipeline now prioritizes visible pages, promotes queued work when it becomes visible, cancels queued requests outside the active/neighbor window and rejects stale completions before caching.

The scheduler keeps bounded concurrency and FIFO ordering within each priority. Active archive decodes are not interrupted mid-operation; stale results are discarded. The PR #33 merge-triggered Flutter CI run `49471538876` passed format, analyze and tests; its Android debug APK build was still running at the time this note was written.

Physical-device checks remain separate: compact-height settings, landscape, gesture navigation, display cutouts, settings persistence, SAF/relinking, reader lifecycle, low-memory behavior and real archive performance.

## 124. Reader stage-timing instrumentation delivered (15 December 2026)

PR #34 is merged into `main` at `3ddbe9e14cb5b39685bb9652b261029ed5054aa3`. Its exact-head Flutter CI run `49477093873` passed formatting, analysis, the full Flutter test suite and the Android debug APK build.

The CBZ pipeline now emits Dart VM timeline events for:

1. Archive open and ZIP entry indexing in the session worker.
2. Selected page-entry extraction.
3. Image decode, resize and output encoding.
4. Page-cache hit/miss and in-flight request deduplication.
5. End-to-end page-request duration, including scheduler wait.
6. First-page readiness from the first successful uncached request.

Inspect the named `ComicShelf.reader.*` events in Flutter DevTools' Performance view. Instrumentation is observational: it does not change page scheduling, cache policy, persistence or reader UI, and it does not log archive paths, page bytes or user content.

CI success does not close the physical-device gate. Profile representative small, large and image-heavy CBZ archives on physical Android devices. Record device/Android version, archive size/page count, cold and repeat first-page/next-page timings, peak memory and dropped frames. Use [the reader device profiling runbook](docs/research/READER_DEVICE_PROFILING.md). Do not claim smoothness or a speed improvement without those measurements.

PDF is the next format candidate under ADR-0010, but it must be a complete SAF import/index-to-reader vertical slice with explicit page lifecycle, bounded rendering, progress restoration, tests and a lockfile regenerated by the pinned Flutter toolchain. RAR/CBR remains separately gated.



## 125. Physical Android reader validation handoff

The implementation and CI portions of CBZ stage timing are complete. The next required action is physical-device validation, not another speculative cache or scheduler optimization.

Follow `docs/research/READER_DEVICE_PROFILING.md` to:
- Run the exact main commit in profile mode on a physical Android device.
- Measure process-cold and repeat first-page readiness separately for small, large and image-heavy CBZ fixtures.
- Inspect worker and UI isolate `ComicShelf.reader.*` timeline events.
- Record next-page readiness, peak memory, dropped frames and visible stalls.
- Keep SAF/relinking, process recreation, progress/bookmark restoration, gestures, landscape, display cutouts and low-memory checks as separate manual gates.

Do not clear app data to manufacture a cold run; preserve the user's local library. Do not publish comic artwork, file paths or private metadata in profiling reports. Do not mark the reader performance gate complete until measurements and device details are recorded.

After this gate is reviewed, PDF may proceed as the next format candidate under ADR-0010. The PDF adapter must use the existing format-agnostic document contract and deliver SAF selection/import, page indexing, lazy bounded rendering, explicit renderer page/document cleanup, stable progress restoration, migration/import tests and a lockfile generated by the pinned Flutter 3.50.3 CI toolchain. RAR/CBR remains gated.


## 126. Milestone 4 event and story-arc foundation

The first PR 7 slice introduces schema v7 story arcs, cross-series events and issue membership. Keep catalogue membership separate from issue read/ownership state. Event issue roles are typed and positions are explicit; event/arc associations must not silently mark issues read. Ordered reading lists, source/version/attribution metadata, progress, next-issue navigation and pull/wishlist collections are still separate follow-up slices. Physical verification of the local reader/catalogue foundation remains outstanding; CI does not close that gate.


## 127. Milestone 4 ordered reading-list persistence

Schema v8 introduces user/catalogue reading orders independently from event membership and issue chronology. Each order records source name, optional source version, attribution and source URL. Entries use stable IDs, explicit non-negative positions, typed event-style roles and a required display-label snapshot. The issue link is nullable: an unavailable/unmatched issue remains a visible sequence entry, and deleting a linked catalogue issue must preserve its entry with a null issue reference. Never infer issue completion from list position or membership. Reading-order progress and next-issue navigation are a separate follow-up slice; pull lists and wishlists remain later work. Keep this persistence layer local-first and source-independent.



## 128. Milestone 4 reading-order progress and navigation

Schema v9 adds completion state keyed by reading-order entry, not by catalogue issue. The same issue may appear in multiple curated orders with independent completion. Marking/resetting an order entry must never mutate `user_issue_state`, ownership, local reader page progress or event membership. Unmatched entries remain visible and cannot be marked complete; next-issue lookup skips unmatched and already-completed entries. Optional and alternate-path entries are included by default and may be excluded explicitly. Entry progress is removed only with its reading-order entry. Keep this slice local-first and persistence/domain-only; screens, pull lists, wishlists and provider sync are separate work.


## 129. Milestone 4 reading-order presentation

The first reading-order UI slice is developed on `feat/reading-order-ui`. Browse opens a dedicated Reading orders screen; users can create local orders, add linked catalogue issues or preserve unavailable issues as unmatched labelled entries, inspect role labels, and toggle completion for linked entries. The detail view shows the first eligible next entry and order-level completion progress. Completion must continue to use schema v9's entry-scoped API and must not mutate global issue read/ownership/page state.

This is not the full Milestone 4 UI. Manual drag reordering is now implemented by PR #41 and its invariants are specified in Section 130. Event presentation/progress is being delivered separately under Section 131; story-arc presentation/progress, ownership/download indicators, issue-to-reader navigation, personal pull/wishlist collections and list import/export remain follow-up work. Keep unmatched reading-order entries visible and non-completable. Physical Android verification remains separate from CI.


## 130. Milestone 4 manual reading-order reordering

Reading-order entries can be manually reordered without changing their identity, issue links, roles, labels, notes or entry-scoped completion. Persist the complete ordered entry-ID sequence in one database transaction and normalize positions to a dense zero-based sequence. Validate that the submitted IDs contain every current entry exactly once. Use a collision-safe temporary position range because the table has a unique constraint on (reading_order_id, position). Reordering must not mutate global issue read state, ownership, reader page progress or event membership. Keep unmatched entries in the same sequence and allow them to be reordered.


## 131. Milestone 4 event-scoped progress and presentation

Schema v10 adds completion state keyed by `(event_id, issue_id)` for an issue's membership in a specific comic event. It references the composite primary key of `comic_event_issue`, so removing an event membership removes only that membership's progress. Event completion is independent from global `user_issue_state`, ownership, reader page progress and reading-order entry completion. Validate membership before writing progress; do not allow progress for an issue that is not part of the event.

The Browse event workflow creates local events, attaches catalogue issues across series, displays typed roles and shows global read/ownership state as separate information. The event checkbox updates only event-scoped progress. This is not a claim that all Milestone 4 work is complete: story-arc presentation/progress, missing-issue placeholders, event reordering, direct issue-to-reader navigation, download availability, pull/wishlist collections and validated list import/export remain follow-ups. Physical Android verification remains separate from CI.


## 132. Milestone 4 story-arc progress

Schema v11 adds `story_arc_issue_progress`, keyed by the issue's membership in a specific story arc and foreign-keyed to `story_arc_issue(arc_id, issue_id)` with cascade deletion. Validate membership before changing progress. A story-arc checkbox may update only this table: it must not change global `user_issue_state`, ownership, local reader page progress, comic-event progress or reading-order entry progress. Browse must expose story arcs as a local-first discovery/detail workflow, support cross-series issue membership, and display global read/ownership state separately from arc completion. CI and migration tests do not replace physical Android validation.


## Execution status update — 15 December 2026 (after PR #42)

- PR #42 is merged into `main` at `853c376273eaa3a91a341c25b2a412f4ba6adedb`. Browse now includes local comic-event list/detail and event-membership-scoped completion in schema v10.
- PR #43 (`feat/story-arc-progress`) is the next draft slice: story-arc list/detail, cross-series issue membership, separate progress and schema v11 migration.
- Keep story-arc progress independent from global read/ownership, reader page progress, event completion and reading-order entry completion.
- Physical Android verification remains outstanding; install the merged `main` build on-device and record the manual reader/catalogue checks rather than treating CI as device verification.


## 133. Category creation ordering and integrity follow-up (15 December 2026)

The category audit identified that category creation calculated the next position and inserted the row as two independent database operations. Concurrent create requests could therefore observe the same maximum position. Category names are already protected by a case-insensitive unique index on `lower(name)`; preserve that database constraint as the authority for duplicate and case-equivalent names.

The corrective slice wraps next-position calculation and insertion in one database transaction. Regression coverage verifies case-insensitive duplicate rejection on create and rename, unique contiguous positions under concurrent creation, sequential display order, and cascading removal of category assignments without deleting the comic. Keep duplicate-name presentation separate from unrelated database failures; do not convert every exception into a duplicate warning.


## 134. Category duplicate-name error mapping (15 December 2026)

Category create and rename now check case-insensitive name collisions inside the same transaction as the write and raise a typed `CategoryNameAlreadyExistsException`. The database unique index on `lower(name)` remains the final integrity guard. The library UI reports duplicate names distinctly and reports other persistence failures as generic operation errors with diagnostic logging; it must never label unrelated failures as duplicates. Database tests assert the typed exception, and the library widget test covers duplicate creation without an uncaught Flutter exception.


## 135. Feature-scoped database accessors (15 December 2026)

The first database API extraction moves library-category SQL and transaction logic into LibraryCategoryDao, a Drift DatabaseAccessor attached to the single ComicShelfDatabase owner. The database continues to own the connection, schema and migrations. Existing database category methods remain thin forwarding methods during the transition so current callers can migrate incrementally without duplicating SQL or changing persistence semantics. Future feature slices should follow the same boundary: feature-owned accessors/repositories, one database owner, and tests at both the accessor contract and relevant user journey.


## 136. Feature-scoped local comic queries (15 December 2026)

The next database-boundary slice moves local library filtering, sorting, comic lookup and row mapping into LibraryComicDao, another Drift DatabaseAccessor attached to the single ComicShelfDatabase owner. Existing getLibrary and getComicById database methods remain forwarding methods so current presentation and application code retains its contract. Keep query semantics, parameter binding and deterministic secondary ordering unchanged. Add pagination as a separate, explicitly tested extension rather than silently changing the existing all-results query contract.
