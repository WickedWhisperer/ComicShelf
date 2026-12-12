# ADR-0014: External catalogue and remote library providers

- **Status:** Accepted for phased implementation
- **Date:** 2026-12-12
- **Milestone:** 6 — External catalogue and remote libraries

## Context

ComicShelf needs more than one metadata provider and optional integrations with user-owned remote servers. GCD, Metron and Open Library have different identity, authentication, licensing, rate and content models. Komga and Kavita are remote content servers, not metadata databases. Combining them behind one generic API or storing their IDs as local primary keys would create data loss and licensing/security problems.

## Decision

1. Keep a small ExternalMetadataProvider interface and independently disableable provider registry.
2. Keep provider-specific mapping in adapters; preserve external identifiers in external_identifier.
3. Search results are candidates. A user selects a local series before candidate fields enter the existing metadata conflict queue. The user resolves each conflict explicitly.
4. Store provider, canonical source URL, retrieval time, license identifier and attribution. Keep API/mapping version available to diagnostics and future sync logs.
5. GCD remains optional and rate-limited. Preserve CC BY-SA 4.0 attribution/share-alike obligations. Never infer cover rights from the database license.
6. Metron remains optional, user-token-only and read-only. Store the token in Android Keystore-backed storage; never ship a shared token. Bound pagination and detail hydration, cache detail Last-Modified values, and surface rate-limit responses.
7. Open Library is used for actual Edition records and ISBN enrichment only. A Work ID is never stored as an Edition ID. Open Library metadata is CC0; artwork remains a separate rights decision.
8. Komga/Kavita server credentials are user-provided and stored in secure storage. Their server records are distinct from OPDS and metadata provider configuration.
9. External requests use HTTPS, bounded response sizes, timeouts, same-origin policy and explicit rate-limit errors. No provider is required for local reading.

## Consequences

- Local IDs remain stable when provider records are merged, renamed or removed.
- Conflicting values are reviewable and provenance remains inspectable.
- Providers can be replaced independently.
- This first implementation is intentionally read-only for Metron and browse/search-only for Komga/Kavita.
- Full remote book streaming, reader integration, progress synchronization, version negotiation and device validation remain a separate completion gate. Do not claim those capabilities until implemented and tested.
- GCD live fixture capture remains outstanding; do not label a hand-authored fixture as captured.
