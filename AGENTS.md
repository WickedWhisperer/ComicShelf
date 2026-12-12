# ComicShelf — Repository Agent Instructions

> This file is the repository-level operating contract. The complete 43-section master specification is maintained in the ChatGPT Project source as `AGENTS.md` (185 KB, research snapshot 12 December 2026). That master document remains the product source of truth and must be consulted for feature requirements, UX details, architecture, security, acceptance criteria and roadmap. This shorter file does not replace it.

## Product identity

ComicShelf is an Android-first, GitHub-distributed Flutter comic reader and library manager for Western comics. It combines:
1. A Mihon/Komikku-inspired local library and reader.
2. A source/discovery ecosystem with user-configured repositories, OPDS and controlled third-party sources.
3. A comic-specific tracker for series/runs, issues, variants, editions, ownership, events and reading orders.

The core app must work offline and without an account, source repository, metadata API or remote server.

## Non-negotiable rules

- Read the master project specification and relevant ADRs before implementing a feature.
- Inspect the current repository, branch, working tree, dependencies and tests before editing. Preserve all existing user changes.
- Work in small, reviewable vertical slices. Keep the app runnable after each milestone.
- Follow the roadmap in the master specification: repository foundation, local CBZ reader, reader polish, catalogue/tracker, reading orders, source engine, metadata/remote libraries, optional sync/backup, then advanced polish.
- Never let a cloud service, metadata provider or content source become a dependency of local reading.
- Keep catalogue metadata, comic content/files and user tracking state separate.
- Model Western comic series/runs, issues, variants/printings and collected editions as distinct entities. Do not identify an issue by title plus issue number alone.
- Use feature-first layered architecture. UI must not access SQLite, filesystem/archive parsing or HTTP directly. Repositories are the persisted-data source of truth.
- Use Riverpod for state/dependency injection, go_router for navigation and Drift/SQLite for local persistence, subject to compatibility with the repository's pinned Flutter/Dart SDK.
- Use migrations for every database schema change. Add unit, widget and integration tests for relevant behavior.
- Reader UI must be format-agnostic. File scanning, archive parsing and image decoding must not block the UI isolate. Bound caches and release resources.
- Treat comic archives, ComicInfo.xml, manifests and remote responses as untrusted input. Validate sizes, paths, redirects, domains and payloads.
- Never execute downloaded Dart/JavaScript code. Portable sources are declarative manifests/OPDS. Any Android APK source runtime requires an explicit trust model, signer verification and a Kotlin bridge; signed code is not sandboxed.
- Do not implement DRM circumvention, paywall bypass, CAPTCHA/anti-bot evasion, credential harvesting or unauthorized extraction. Do not bundle or host comic content.
- Do not ship a GetComics-specific connector by default. Do not invent undocumented provider APIs.
- Verify provider terms, data/artwork licenses and API availability before integration. Preserve metadata provenance.
- Never commit secrets, tokens, cookies, signing keys, keystores, comic archives or generated local databases.
- Do not claim a feature, platform or performance target works until it has been built and tested on that target.
- Use current compatible stable dependencies; inspect licenses, platform support and native dependencies. Do not blindly upgrade the SDK.
- Follow Dart style, format code, preserve accessibility and localizable UI strings. No decorative controls that do nothing.
- Do not copy Mihon/Komikku source code wholesale. Reimplement behavior in Flutter and preserve notices if code is legitimately adapted.
- Work on feature branches for multi-commit work. Do not force-push, reset, overwrite unrelated changes, merge or create a PR unless the project owner explicitly requests it.

## Required verification

Run the available equivalents of:
```sh
flutter --version
dart --version
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```

For Kotlin source-runtime changes, also run Android Gradle unit tests and assembleDebug. Report commands and actual outcomes; identify anything not run.

## Definition of done

A change is done only when the requested behavior is reachable, loading/empty/error/offline states are handled, relevant tests pass, existing data is preserved, migrations are safe, security/privacy boundaries are respected, documentation is updated and the final report lists files changed, decisions, tests and limitations.

## Master roadmap

See the project-source master `AGENTS.md`, especially Part IX (Milestones 0–8), Part VIII (test strategy), Part VII (coding workflow), Part XI (GitHub distribution/source governance) and Part XII (baseline ADRs). Do not implement later milestones ahead of the local reader merely because they are easier.
