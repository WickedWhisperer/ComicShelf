# ADR-0012: Capability-based source engine and OPDS boundary

**Status:** Accepted for PR 8  
**Date:** 2026-12-12

## Context

ComicShelf needs Mihon/Komikku-style source discovery without making local reading depend on a remote website or executing arbitrary downloaded code in the Flutter process. Western comic series, issues and pages must remain the domain concepts; manga-shaped chapter models are not adopted.

## Decision

1. Define a typed, capability-based ComicSource interface returning ComicShelf series, issue and page models.
2. Implement OPDS 1.2 as a portable adapter. Preserve Atom navigation/acquisition links, media types, OpenSearch templates and pagination URLs.
3. Define versioned declarative HTTP manifests as data-only GET request descriptions. Reject unknown fields, unsupported schema versions, unsafe endpoint paths and unlisted response URLs. Never evaluate downloaded code.
4. Use a per-source credential boundary. Credentials are not part of manifests or SQLite source metadata. Android stores user-entered credentials encrypted with AES-GCM using an Android Keystore key.
5. Apply HTTPS-only requests, exact host allowlists, same-host redirect limits, response byte limits and request/stream timeouts.
6. Store source definitions and saved searches locally. Removing a source removes only its source configuration and saved searches; it never deletes local comic files, catalogue records or tracker state.
7. Keep Browse's Catalogue, Sources and Feed as nested destinations. Source failures are isolated per source.
8. Define a versioned Kotlin/Flutter source bridge contract, but do not load APK extensions in PR 8. Native extension execution remains gated by PR 9 and its signer/trust/security acceptance criteria.

## Consequences

- Local library, reader, catalogue and reading orders work without any source configured.
- OPDS and manifest adapters can be used on future Flutter platforms where the HTTP stack is supported.
- Source credentials are device-local and must be re-entered on another device until optional sync explicitly supports secure secret transfer.
- The initial UI supports user-added OPDS feeds. Repository indexes, source APK installation and arbitrary extension execution are separate work.
- Host allowlists are explicit. A source using a separate image/acquisition CDN must declare that host before requests to it are enabled.

## Rejected alternatives

- Arbitrary downloaded Dart/JavaScript: not compatible with the Flutter AOT security model and would introduce remote code execution.
- Bundled single-site scrapers: would couple the app to one provider and its terms/availability.
- Storing bearer tokens in SQLite or manifests: would mix secrets with portable metadata and backup/export formats.
- Enabling APK execution in this milestone: signer trust, install lifecycle, permission UX and malicious-extension threat model require the separately gated PR 9.
