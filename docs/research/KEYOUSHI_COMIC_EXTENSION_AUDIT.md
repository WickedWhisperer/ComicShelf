# Keiyoushi comic extension research

> Research date: 14 December 2026. This is a repository/code audit, not a live uptime test of the websites. Source presence, recent commits and a repository index do not guarantee that a site is reachable or that every operation currently works.

## Repositories checked

- Extension catalogue: [keiyoushi/extensions](https://github.com/keiyoushi/extensions). Its README points users to the separate source-code repository and documents the repository index at `https://github.com/keiyoushi/extensions/raw/repo/index.pb`.
- Source code: [keiyoushi/extensions-source](https://github.com/keiyoushi/extensions-source). Its README identifies this as the source implementation repository and documents the contribution/issue workflow.
- The `repo` branch of the catalogue was updated by the repository bot on 14 December 2026 (commit `f08ee4344192d76d33d2eeb48da35867db98bb82`). The index is protobuf (`index.pb`); a text-only GitHub fetch cannot decode it. Do not mistake the small legacy `index.min.json` response for the complete current catalogue.

## Source-by-source findings

### XOXO Comics

- Current source path: `src/en/xoxocomics/`.
- Source: [XoxoComics.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/xoxocomics/src/eu/kanade/tachiyomi/extension/en/xoxocomics/XoxoComics.kt).
- Build configuration: [build.gradle.kts](https://github.com/keiyoushi/extensions-source/blob/main/src/en/xoxocomics/build.gradle.kts), base URL `https://xoxocomic.com`, English, versionCode 6.
- Architecture: extends the shared `WPComics` implementation, then overrides source-specific latest updates, search/filter URL construction, chapter update parsing and page-list parsing.
- Supports popular/latest/search, genre/status filtering, details, paginated issue/chapter listing and ordered pages. The source-specific image request appends a marker and uses an OkHttp network interceptor to normalize a peculiar 404 response that the source reports even when an image is present.
- The shared implementation matters: much of the behavior is inherited from the WPComics multisource module rather than duplicated in XoxoComics itself.
- The source was migrated to extension library 1.6 in the August 2026 WPComics migration commit. This is evidence of recent maintenance, not proof of current website uptime.

### BatCave

- Current source path: `src/en/batcave/`.
- Source: [BatCave.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/batcave/src/eu/kanade/tachiyomi/extension/en/batcave/BatCave.kt).
- Supporting files: [DleGuardResolver.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/batcave/src/eu/kanade/tachiyomi/extension/en/batcave/DleGuardResolver.kt), [Dto.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/batcave/src/eu/kanade/tachiyomi/extension/en/batcave/Dto.kt), [Filters.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/batcave/src/eu/kanade/tachiyomi/extension/en/batcave/Filters.kt), [build.gradle.kts](https://github.com/keiyoushi/extensions-source/blob/main/src/en/batcave/build.gradle.kts).
- Build configuration identifies `https://batcave.biz`, English, versionCode 14 and a SAFE content warning.
- Architecture: a custom `KeiSource` implementation, not a simple WPComics/MMRCMS theme override. It builds catalogue/search URLs, parses result/detail HTML, loads filter data and parses a JSON reader API response into ordered page URLs.
- The page-list implementation POSTs to the site's `engine/ajax/controller.php?mod=api&action=reader/getChapterData` endpoint and maps returned image URLs to page records.
- The DLE guard resolver uses Android WebView/cookie handling. This is a significant capability boundary: a pure declarative HTTP/HTML manifest cannot honestly claim to support every challenge flow. Any future challenge handling needs a narrowly defined, user-visible and platform-specific capability—not unrestricted downloaded code.
- Maintenance evidence includes search fixes (September 2026), latest-update fixes (August 2026), reader-page parsing fixes (July 2026), and full-size poster handling (October 2026). This makes BatCave a strong research candidate, but live endpoint verification is still required.

### Read Comics Online

- Current source path: `src/en/readcomicsonline/`.
- Source: [ReadComicsOnline.kt](https://github.com/keiyoushi/extensions-source/blob/main/src/en/readcomicsonline/src/eu/kanade/tachiyomi/extension/en/readcomicsonline/ReadComicsOnline.kt).
- Build configuration: [build.gradle.kts](https://github.com/keiyoushi/extensions-source/blob/main/src/en/readcomicsonline/build.gradle.kts), base URL `https://readcomicsonline.ru`, English, versionCode 3, SAFE content warning.
- Architecture: extends the shared `MMRCMS` multisource implementation, overriding the site's catalogue/search selectors, detail parsing, chapter listing and page parsing.
- The reader page parser extracts ordered image URLs from `#reader-all img`. Search and popular/latest listings use site-specific CSS selectors and URL parameters.
- Historical maintenance shows that this source has required decryption/configuration updates, mirror handling and filter fixes. It is distinct from other similarly named ReadComicOnline domains; do not silently substitute one domain for another.
- The current source file and build configuration are present in the inspected source tree. That alone does not prove that its current website or image host works from every region/network.

### ReadAllComics

- I did not find a current `readallcomics` source module in the current Keiyoushi source tree.
- Keiyoushi source commit [58fd63f](https://github.com/keiyoushi/extensions-source/commit/58fd63ffeee7631436425748c01c1a727b0b6703), dated 15 October 2026, explicitly lists ReadAllComics among 31 dead 1.4 extensions removed.
- Earlier history shows it was restored and repaired in March 2026, including search/chapter fixes and restoring the popular-comics list, before being removed as dead later. This matches the concern that it may be orphaned or unreliable.
- Do not ship it as an enabled/default source based on old code. Reconsider only if a currently maintained fork is identified and its domain, search, issue listing and page URLs are verified.

## Yuzono clarification

The Yuzono catalogue I could identify is the Aniyomi/Anikku extension ecosystem (the README describes Aniyomi/AniKku extensions and points to the anime repository). I did not find the named Western comic sources in that catalogue during this audit. It may be a different fork/mirror you remember; no Yuzono comic source is treated as verified here.

## Architecture implications for ComicShelf

1. Model a source in comic terms: series, issues, pages and optional variants—not manga/chapter domain objects. An adapter may translate an upstream extension's chapter-shaped API into ComicShelf issues, but that translation must stay at the boundary.
2. The source contract needs distinct operations for popular/latest/search, pagination, filters, series details, issue listing and ordered page listing. Preserve source IDs, source URL, provenance, page headers/referer requirements, and typed per-source errors.
3. Shared multisource bases (WPComics, MMRCMS) should become reusable parser/transport strategies only where their actual behavior is common. Site-specific URL, selector, pagination, date, image and filter overrides must remain explicit and fixture-tested.
4. A provider capability model must account for request headers/cookies, image-host restrictions, redirects, pagination, challenge/captcha states, and possible interactive WebView handoff. BatCave's DLE guard is not equivalent to a plain GET/HTML parser.
5. Keep provider failures isolated from local import, library and reader. A dead source must not break app startup or offline use.
6. Per the master architecture, begin with constrained declarative HTTP/JSON/HTML providers and explicit parser capabilities. Do not load arbitrary Dart/Kotlin/APK code as the first solution. Any executable-extension bridge needs a separate security review, trust UX and compatibility policy.
7. Treat these repositories as behavioral/implementation references. Do not copy source files wholesale into ComicShelf. Check upstream per-file license and preserve applicable notices if any implementation is adapted.
8. Before enabling a source by default, run a repeatable health check for base URL, popular/latest/search, details, issue pagination, page URLs, image headers and regional/network failure. Record `verifiedAt`, tested operations and failure state; never label a source "working" merely because its code compiles.

## Suggested initial source research priority

1. XOXO Comics — current source code is present and its WPComics-based flow is comparatively bounded.
2. BatCave — current source code and recent maintenance exist, but its WebView/DLE guard means the challenge flow needs explicit design.
3. Read Comics Online — current source code is present, but domain/image/decryption behavior needs live verification and robust tests.
4. ReadAllComics — hold as retired/unverified unless a maintained fork and live behavior are established.

This is a research priority, not a guarantee of legality, availability or uninterrupted service. Users are responsible for access rights and compliance with applicable law and site terms.
