# ADR-0002: Local-first persistence

**Status:** Accepted baseline

## Decision

Use Drift/SQLite as the authoritative local store. Accounts, Supabase and cloud sync are optional integrations. Local library, reading progress, bookmarks, tracking and settings must work without network access.

## Consequences

- Every schema change requires a migration and migration test.
- Comic bytes remain in user-selected or app-managed file storage, not SQLite or default cloud sync.
- Cloud sync uses an outbox/cursor protocol and per-entity conflict rules; it is not direct remote CRUD.
- Logging out or disabling sync never deletes local data without explicit confirmation.
