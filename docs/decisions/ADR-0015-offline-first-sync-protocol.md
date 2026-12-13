# ADR-0015: Offline-first sync protocol

- **Status:** Accepted for the first Milestone 7 implementation slice
- **Date:** 2026-12-12

## Context

ComicShelf already stores the library, reader progress, bookmarks, catalogue tracking and reading orders locally. Cloud accounts must remain optional. A device must not require a network connection to open the library or read imported comics.

A naive direct-to-cloud write path would make user actions dependent on network availability and would allow partial local/cloud updates. A generic last-write-wins policy would also allow stale page progress to undo an explicit Mark Read/Unread action.

## Decision

1. Keep Drift as the local source of truth.
2. Record eligible mutations in an immutable local outbox in the same SQLite transaction as the mutation.
3. Give every installation a persistent UUIDv4 device ID.
4. Use UUID event IDs for idempotent upload and server-issued monotonically increasing revisions for pull pagination.
5. Store per-user/device pull checkpoints and advance them only in the same transaction that applies a complete pull page.
6. Use entity-specific conflict rules: manual read state outranks automatic progress, page position is ordered by timestamp with deterministic tie-breakers, and concurrent text edits preserve a conflict copy.
7. Never sync comic bytes, absolute local paths, SAF permissions, source credentials or extension APKs by default.
8. Use Supabase Auth + Postgres RLS as an optional transport. The client uses only a publishable key and the authenticated user's JWT.


9. Define explicit versioned payload codecs per supported personal-data entity. Reject unknown fields and entities; bookmarks use content fingerprints, never local file identity or paths. Remote application must be transactional, idempotent and dependency-aware before transport is enabled.
10. Persist remote event receipts and per-entity conflict clocks locally. Apply an entity mutation and its receipt in one SQLite transaction, and never enqueue a second local outbox event for a remote mutation.
11. Persist whether issue read state came from an explicit user action. A manual read/unread action outranks automatic page progress. Do not apply per-item reading-list upserts or deletes independently. A complete `reading_list_revision` snapshot is the reorder conflict unit; apply only strictly newer revisions atomically, and defer missing dependencies without recording a receipt.
12. Store losing concurrent text edits in a local conflict-copy table, separate from canonical values and the sync outbox. Keep the copy until the user resolves or dismisses it; never sync local conflict copies as a second canonical record.

## Versioned text conflict payloads

Schema v2 preserves the existing typed entity contract while adding explicit prior-value snapshots for allowlisted text fields on series/issue user state. Schema v1 remains readable and does not require base values. A local `sync_field_clock` records the base/current value and event identity in the same transaction as a v2 outbox event. The remote applier uses those clocks to detect same-base divergent edits, applies the deterministic winner and stores the losing text in `sync_conflict_copy` in the same transaction as the receipt. UI/domain edit call sites still need to produce v2 events; older v1 events remain compatible but cannot preserve text conflicts.

## Consequences

- Local-only behavior remains unchanged when sync is unconfigured or unavailable.
- Syncable mutations must be migrated incrementally to transactionally enqueue typed events.
- The first slice provides the local queue, retry scheduling, checkpoint storage, conflict policy and backend event-store schema; it does not yet claim end-to-end cloud sync.
- Account linking and restore need explicit preview and user choice before the first cloud write.
- Schema v12 adds remote-apply receipts/clocks and the manual-read-state marker. Schema v13 adds a local reading-list revision counter. Revisioned complete snapshots are now applied atomically; legacy item-level upserts remain deferred.
