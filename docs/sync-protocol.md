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
- `sync_applied_event`: durable receipt for each successfully applied remote event, committed atomically with its entity mutation.
- `sync_entity_clock`: per-entity timestamp/device/event ordering metadata used to ignore stale events deterministically.
- `sync_conflict_copy`: local-only, reviewable copies of losing concurrent text edits; conflict copies never enter the sync outbox.
- `sync_field_clock`: local per-field base/current values and event ordering metadata for the allowlisted text fields; it is updated transactionally with v2 local events and remote application.
- `user_issue_state.read_state_is_manual`: records whether read/unread state came from an explicit user action; the local Mark Read/Unread operation sets it.

The worker should upload at most 50 events per batch, accept server acknowledgements by event ID, then pull pages after the saved cursor. Apply a pull page and its new cursor in one local transaction. A failed page must not advance the cursor. Duplicate events are ignored by the server's `(user_id, event_id)` uniqueness constraint.

The database helper stores only a short, allowlisted failure code. It must never persist arbitrary HTTP error bodies, authorization headers, or tokens.

## Conflict policy

Conflict handling is per entity, not generic last-write-wins:

- Manual issue read/unread changes outrank automatic page-position progress. Among changes of equal kind, later UTC timestamp wins; ties are resolved by device ID and event ID for deterministic convergence.
- Current page position uses the same timestamp/device/event ordering. Read sessions are separate immutable events and are preserved from both devices.
- Divergent concurrent field edits based on the same prior value select a deterministic winner and preserve the losing value as a conflict copy. This is required for notes and user-entered metadata.
- List reorder operations are list-revision scoped; they must not be reduced to independent item timestamp comparisons. A `reading_list_revision` event carries a complete ordered snapshot and a strictly positive revision. Apply the snapshot atomically only when its revision is newer than the local list revision; stale revisions are receipt-only. The snapshot is bounded to 500 entries, with unique entry IDs and contiguous zero-based positions.
- Settings are merged per setting key. Metadata override merges are per field.

Client timestamps are useful conflict evidence but are not trusted as server authorization. The transport records a server revision and server timestamp for pull ordering.

## Typed payload contracts

The version-1 typed codec registry supports only these personal-data entities:

- `library_category`: category name, ordering, visibility and creation time.
- `library_series` and `library_issue`: library membership references and user tags.
- `user_series_state` and `user_issue_state`: reading, rating, notes and ownership state.
- `read_session`: issue reference and session timing/page bounds.
- `reading_list` and `reading_list_item`: list metadata and legacy per-item records. Reorder synchronization uses the separate `reading_list_revision` complete-snapshot event so an entire order is one conflict unit.
- `comic_bookmark`: content SHA-256 fingerprint, page index, label and creation time.

The codec registry rejects unknown entity types, unknown or missing fields, unsupported schema versions, invalid enum values, invalid numeric ranges and malformed content fingerprints. Payload schema v2 is backward-compatible with v1 entity shapes and adds a strict, complete `baseValues` map only to `user_series_state` and `user_issue_state`. It carries prior nullable text values for allowlisted fields (`notes`, `condition`, `grade`, `purchaseStore`) so the applier can distinguish concurrent edits. Unknown base-value keys, missing field bases and values exceeding each field's limit are rejected. Existing v1 events remain decodable. `commitWithSyncEvent` records per-field base/current values and event ordering in local `sync_field_clock` rows in the same transaction as the mutation/outbox event. The remote applier compares those clocks with incoming v2 bases and persists the losing value in `sync_conflict_copy` atomically with the canonical update and receipt. The database's series/issue tracking-state write APIs now emit schema-v2 events with the prior text values read before mutation; the local mutation, outbox event and field clocks commit in one SQLite transaction. Issue-state writes carry an explicit manual-read marker supplied by the caller; automatic page-progress writes must leave it false. Schema-v1 events remain supported without text-conflict preservation. Delete events must have an empty payload. The manual-read-state bit is part of the payload contract: event producers must set it only for explicit Mark Read/Unread actions, and leave it false for automatic page-progress events.

Bookmark payloads identify a local comic by its content fingerprint, never by a database ID, filesystem path or SAF URI. The registry never accepts arbitrary Drift row maps. Source definitions, source credentials, provider tokens, extension APKs, comic archives and page bytes are not supported entities.

Remote application is implemented locally for categories, library memberships, series/issue state, read sessions, reading-list metadata, revisioned reading-list snapshots and bookmarks. Each application and its receipt/clock are committed in one SQLite transaction; duplicate event IDs are ignored, stale events are recorded without mutating state, and remote application does not write to the local outbox. Missing series, issue, category, story-arc or local-comic-fingerprint dependencies throw a retryable dependency exception without recording a receipt. Bookmarks resolve against a local comic SHA-256 fingerprint. Manual read-state actions are persisted as explicit metadata and outrank automatic progress. All legacy `reading_list_item` upserts and deletes remain deliberately deferred; every structural list mutation must be part of a revisioned complete snapshot. The new `reading_list_revision` event carries a complete snapshot bounded to 500 entries and 200 KiB encoded and replaces the ordered entries in one transaction. Older revisions are ignored; equal revisions are resolved deterministically by event timestamp/device/event ID. Stale snapshots are receipt-only and never rewind the conflict clock. Missing list/catalogue dependencies roll back without a receipt. Authenticated bounded transport is now being integrated on a stacked implementation branch: the client uses the user's JWT, registers its device through the user's RLS-scoped REST access, uploads bounded idempotent batches, and validates bounded revision-ordered pull pages. The local page applier commits every event receipt/entity mutation and the matching cursor in one SQLite transaction; a deferred or failed event rolls back the entire page. The coordinator records bounded retry state for failed uploads. This remains an infrastructure slice, not a user-facing sync activation: account-link choice enforcement, complete two-device/offline recovery validation, and explicit sync controls remain gates.

## Supabase event store

The first backend migration creates per-user device records and an append-only event table. RLS is enabled on both tables. Authenticated users can read only their own events and append events only for a device they own. Clients cannot update or delete accepted events. The Flutter app uses only the publishable key and the current user's JWT; service-role credentials never ship in the APK.

The migration is in `supabase/migrations`; the follow-up entity allowlist migration admits the revisioned snapshot type while retaining legacy labels; the local stack is configured in `supabase/config.toml`, and two-user RLS checks are in `supabase/tests/sync_rls_test.sql`. Run `supabase start`, `supabase db reset`, then `supabase test db` against the disposable local stack before enabling cloud sync. Do not link or push this migration to a hosted project until its owner has reviewed the schema and RLS policies.

## ComicVault backup container

The version-1 `.comicvault` container follows the `comicvault-backup` manifest contract: format version, creation time, app version, database schema version, included data groups and explicit exclusions. It uses the documented `data/publishers.json`, `data/series.json`, `data/issues.json`, `data/user_library.json`, `data/tracking.json`, `data/read_sessions.json`, `data/bookmarks.json`, `data/lists.json` and `data/settings.json` layout, with optional source repository metadata. Its codec validates the format version, section allowlist, field allowlists, row counts, archive/expanded-size limits, entry paths and SHA-256 checksums before returning an import preview. It stores reading state by comic fingerprint rather than local filesystem path. It deliberately has no section for comic bytes, page images, SAF URIs, source credentials, tokens or APKs. The codec is implemented; database snapshot extraction, user-selected file export and transactional restore/merge preview remain rollout work.

## Remaining rollout gates

1. **Account linking:** before first sync, preview local and cloud record counts and let the user upload local, download cloud, or keep the accounts separate. Never merge automatically.

The first-link preview currently reports syncable local table counts and the authenticated account's exact append-only event count. The cloud value is explicitly an event count, not a distinct entity count: the event store does not yet expose a materialized current-state projection. The user's selected action is persisted locally per account, but saving it does not upload, download, overwrite or merge any records. Do not enable transfer until all typed event appliers and the bounded transport are complete. The transport coordinator now checks this saved choice before device registration or any network request: no choice blocks sync, `keepSeparate` blocks sync, and `uploadLocalAndMerge` is the only currently permitted mode. `downloadCloud` fails closed until a safe restore/merge preview and transactional import path exist. The account screen starts with no preselected option, so the user must explicitly choose before saving.
2. **Typed event application:** finish list-revision-aware item upserts, then validate every entity's conflict policy and migration behavior; do not serialize arbitrary database rows.
3. **Authenticated transport:** upload at most 50 events per batch, acknowledge by event ID, pull bounded pages after the saved server revision, and apply each page plus its cursor in one SQLite transaction.
4. **RLS verification:** keep the two-user isolation tests in `supabase/tests/sync_rls_test.sql` and run them against the local Supabase stack in CI. Do not push migrations to a hosted project without its owner's review.
5. **Backup export/restore:** extract an allowlisted database snapshot, export through Android's user-selected document picker, validate the full archive before showing a preview, and require an explicit merge/replace decision before a transaction.
6. **Optional cloud destination:** only after local export/restore works, add a user-selected destination. Never silently upload comic bytes or source credentials.
7. **Device verification:** test refresh-token lifecycle, offline retries, account switching and two-device conflicts on physical Android devices or emulators.

The initial email/password account screen is available only when `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are supplied at build time. Refresh tokens are stored through the Android Keystore-backed credential bridge. Authentication alone does not enable sync; no UI should claim cloud sync is active until account linking, authenticated transport and the first server cursor checkpoint have completed.


## Bounded server transport primitives

The follow-up migration `20261214000000_bounded_sync_transport.sql` adds two authenticated RPCs over the append-only event store:

- `push_sync_events(device_id, events)` accepts one to 50 typed event envelopes for a device already registered to the authenticated user. Event IDs are idempotent per user; retries do not duplicate accepted events. The RPC validates envelope shape, operation, schema version and payload size before insert.
- `pull_sync_events(device_id, after_revision, limit)` returns at most 100 events ordered by monotonically assigned server revision, plus `nextCursor`. The cursor is a response value, not a server-side acknowledgement.

The client must apply a returned page and persist `nextCursor` in one local SQLite transaction. It must not advance its durable cursor before every event in the page has either been applied or safely recorded as stale/duplicate. If application fails, retry from the prior cursor. Push acknowledgement remains based on event IDs returned/confirmed by the upload response; it must not acknowledge an entire batch merely because the request was sent.

These RPCs do not enable sync by themselves. The Flutter transport client, device registration, foreground push/pull coordinator, upload retry scheduling, and atomic page/cursor persistence are implemented on the stacked client-transport branch. Account-link choice enforcement is implemented on the follow-up branch: only an explicit `uploadLocalAndMerge` choice can pass the coordinator gate; `downloadCloud` and `keepSeparate` are blocked safely. Complete two-device/offline recovery tests and user-facing sync controls remain required. Never call them with a service-role key. Run `supabase db reset` and `supabase test db` against a disposable local stack; do not push migrations to a hosted project without owner review.


## Offline and two-device recovery validation

The automated recovery suite uses two independent in-memory Drift databases and a shared deterministic Supabase transport fake. It verifies that two devices can create concurrent offline category edits, upload in separate passes, consume ordered server revisions and converge according to the event clock policy. Each device maintains its own pull cursor.

The retry test injects a temporary upload failure, verifies the outbox event remains unacknowledged and stores only an allowlisted failure code plus a retry timestamp, then retries after that timestamp. It verifies idempotent server insertion, remote application and cursor advancement. These tests validate the client protocol without depending on a live Supabase project. They do not replace refresh-token, connectivity and conflict verification on two physical Android devices or emulators.
