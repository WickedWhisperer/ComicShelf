# ComicShelf sync protocol

**Status:** Initial implementation contract for Milestone 7. Cloud transport remains optional and is not initialized until the user configures a Supabase project.

## Boundaries

- Drift is authoritative for the current device.
- The app starts and remains usable without an account, network, or Supabase configuration.
- Sync carries personal metadata and references only. Comic archives, page bytes, absolute paths, SAF grants, APKs, cookies, passwords, OAuth refresh tokens, and source API keys are excluded.
- Every mutation that is eligible for sync must write its local change and outbox event in the same SQLite transaction through `commitWithSyncEvent`.
- Events are immutable and idempotent by `event_id`. Payloads are versioned and bounded before transport.
- A server cursor is a monotonically increasing revision scoped to the authenticated user's visible event stream.

## Local protocol

The local schema stores:

- `sync_device`: one persistent UUIDv4 identity per installation.
- `sync_outbox`: immutable mutation events, retry count, next-attempt timestamp and acknowledgement time.
- `sync_checkpoint`: last committed pull cursor for a user/device pair.

The worker should upload at most 50 events per batch, accept server acknowledgements by event ID, then pull pages after the saved cursor. Apply a pull page and its new cursor in one local transaction. A failed page must not advance the cursor. Duplicate events are ignored by the server's `(user_id, event_id)` uniqueness constraint.

The database helper stores only a short, allowlisted failure code. It must never persist arbitrary HTTP error bodies, authorization headers, or tokens.

## Conflict policy

Conflict handling is per entity, not generic last-write-wins:

- Manual issue read/unread changes outrank automatic page-position progress. Among changes of equal kind, later UTC timestamp wins; ties are resolved by device ID and event ID for deterministic convergence.
- Current page position uses the same timestamp/device/event ordering. Read sessions are separate immutable events and are preserved from both devices.
- Divergent concurrent field edits based on the same prior value select a deterministic winner and preserve the losing value as a conflict copy. This is required for notes and user-entered metadata.
- List reorder operations are list-revision scoped; they must not be reduced to independent item timestamp comparisons.
- Settings are merged per setting key. Metadata override merges are per field.

Client timestamps are useful conflict evidence but are not trusted as server authorization. The transport records a server revision and server timestamp for pull ordering.

## Supabase event store

The first backend migration creates per-user device records and an append-only event table. RLS is enabled on both tables. Authenticated users can read only their own events and append events only for a device they own. Clients cannot update or delete accepted events. The Flutter app uses only the publishable key and the current user's JWT; service-role credentials never ship in the APK.

The migration is in `supabase/migrations`; the local stack is configured in `supabase/config.toml`, and two-user RLS checks are in `supabase/tests/sync_rls_test.sql`. Run `supabase start`, `supabase db reset`, then `supabase test db` against the disposable local stack before enabling cloud sync. Do not link or push this migration to a hosted project until its owner has reviewed the schema and RLS policies.

## ComicVault backup container

The version-1 `.comicvault` container follows the `comicvault-backup` manifest contract: format version, creation time, app version, database schema version, included data groups and explicit exclusions. It uses the documented `data/publishers.json`, `data/series.json`, `data/issues.json`, `data/user_library.json`, `data/tracking.json`, `data/read_sessions.json`, `data/bookmarks.json`, `data/lists.json` and `data/settings.json` layout, with optional source repository metadata. Its codec validates the format version, section allowlist, field allowlists, row counts, archive/expanded-size limits, entry paths and SHA-256 checksums before returning an import preview. It stores reading state by comic fingerprint rather than local filesystem path. It deliberately has no section for comic bytes, page images, SAF URIs, source credentials, tokens or APKs. The codec is implemented; database snapshot extraction, user-selected file export and transactional restore/merge preview remain rollout work.

## Remaining rollout gates

1. Add optional Supabase initialization and sign-in only when URL and publishable key are configured at build time.
2. Add account-link preview (upload local, download cloud, or keep separate) before the first sync.
3. Add typed event codecs for each syncable entity; do not serialize arbitrary database rows.
4. Implement bounded upload/pull, idempotency, server-cursor pagination and atomic cursor commits.
5. Run the two-user RLS checks in `supabase/tests/sync_rls_test.sql` with `supabase test db`.
6. Add versioned `.comicvault` export/restore with validation and a merge/replace preview.
7. Verify offline retries and two-device conflicts using two Android devices or emulators.

No UI should claim that cloud sync is active until the account is authenticated, the initial merge choice is complete, and the first cursor checkpoint has committed.
