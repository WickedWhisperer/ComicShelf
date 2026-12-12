# ADR-0003: Separate catalogue, content and tracking

**Status:** Accepted baseline

## Decision

Model catalogue metadata, comic files/content sources and user tracking as separate bounded areas connected by explicit matching/link records.

## Context

Metadata providers can describe an issue without distributing pages. A content source can deliver a file without trustworthy catalogue metadata. User read/ownership state must survive provider/source changes.

## Consequences

- Provider IDs are external identifiers, not internal primary keys.
- File import may create an unlinked local item when no catalogue match is available.
- User overrides and metadata provenance are retained.
- Source removal never deletes library, catalogue or tracking data.
