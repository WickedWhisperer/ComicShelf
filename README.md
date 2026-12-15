# ComicShelf

ComicShelf is an Android-first Flutter comic reader and collection manager for Western comics.

The product combines an offline-first local reader/library, a user-configured source and discovery ecosystem, and a comic-specific tracker for series, runs, issues, variants, editions and reading orders.

## Product principles

- Local reading and tracking work without an account or network.
- Comic files are user-provided; the app does not host or bundle comic content.
- Catalogue metadata, content files and personal tracking state remain separate.
- Mihon/Komikku-inspired navigation and library interactions are adapted for Western comics.
- Third-party sources are optional, isolated and governed by explicit trust and provider-term checks.

## Development

Use the Flutter/Dart SDK compatible with `pubspec.yaml`.

```sh
flutter pub get
dart format .
flutter analyze
flutter test
flutter run
```

The complete authoritative product requirements, roadmap and agent instructions are committed in [AGENTS.md](AGENTS.md). Architecture decisions are recorded in [docs/decisions](docs/decisions), and implementation research is in [docs/research](docs/research).

## Current status

- The local-first CBZ/ZIP import, ComicInfo parsing, persistent library and paged/continuous reader are implemented.
- Browse includes the local Western-comic catalogue, issue tracking, creator credits, metadata provenance and reading-order management. PR #41 adds manual reading-order reordering.
- PR #42 develops local comic event screens and event-specific progress. Check its merge status before treating that workflow as available on `main`.
- Updates and History remain staged destinations. Third-party source integrations, story-arc presentation, personal pull/wishlist lists, list import/export, backup and sync are not represented as completed features.
- Physical Android verification of SAF providers, permissions/relinking, reader lifecycle, gestures, memory behavior and catalogue workflows remains a separate release gate.
