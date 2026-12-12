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
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter run
```

The complete authoritative product requirements, roadmap and agent instructions are committed in [AGENTS.md](AGENTS.md). Architecture decisions are recorded in [docs/decisions](docs/decisions), and implementation research is in [docs/research](docs/research).

## Current status

PR 1 establishes the repository architecture, theme and five-destination navigation shell. PR 2 adds Android SAF-backed CBZ/ZIP import, ComicInfo parsing, bounded archive indexing, cover thumbnails and a persistent local Library. Updates, History, Browse, the reader, advanced library management and source integrations remain staged work; placeholder destinations are not represented as completed features.
