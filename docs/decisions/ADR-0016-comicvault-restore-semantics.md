# ADR-0016: ComicVault restore conflict and replacement semantics

- Status: Accepted for implementation
- Date: 2026-12-13
- Decision owners: ComicShelf maintainers

## Context

The backup contract requires a validated preview, an explicit Merge or Replace choice, and an all-or-nothing restore. A backup contains catalogue and user-state metadata, but deliberately excludes comic bytes, device paths, SAF grants, credentials and sync transport state. Restore must not turn a metadata backup into a destructive file operation.

The restore preview currently compares stable identities. That is useful for counts, but a matching primary identity does not prove that every other SQLite uniqueness constraint or foreign-key dependency will be satisfied. A restore plan must therefore be fully staged and checked before opening the write transaction.

## Decision

### Shared safety rules

1. Validate the complete archive, manifest, checksums, dataset shapes, row limits and schema compatibility before any database write.
2. Build a complete immutable restore plan before the apply operation. The plan records the selected mode, insert/update/delete counts, unresolved conflicts, and local-file matches.
3. Require an explicit user confirmation for the selected mode. A populated library is never replaced implicitly.
4. Apply the plan in one SQLite transaction with foreign-key enforcement enabled. Any failed statement, constraint violation, cancellation before commit, or integrity check failure rolls the transaction back.
5. Never write comic/page bytes, source_uri, SAF permission state, absolute paths, cover cache paths, credentials, OAuth tokens, cookies, or sync transport tables.
6. Never synthesize a local comic row merely because a backup mentions a file. Local-file state can only be attached to an already-present local comic whose SHA-256 matches.
7. If the same SHA-256 identifies multiple local comic rows, mark that file mapping ambiguous and block applying file-specific state for it until a future explicit resolution flow exists. Do not choose an arbitrary row.
8. Unknown datasets, unknown columns, unsupported schema versions, missing foreign-key parents, and secondary unique-key collisions are hard plan errors. Do not silently drop records or columns.

### Merge

- Insert backup records whose stable identity is absent locally.
- When a stable identity already exists, preserve the complete local row. Do not overwrite fields using a generic last-write-wins rule.
- Before apply, detect secondary unique-key collisions (for example, publisher slug or external provider identifier) and unresolved foreign-key references. Any such conflict blocks the entire restore; the preview must identify the affected dataset and record.
- For file-specific local state (category assignments, local-file links, bookmarks and page progress), apply only to a unique local file matched by SHA-256. Existing matching records are retained rather than overwritten.
- Merge does not delete local records.

This deliberately conservative behavior makes Merge additive and predictable. A later field-level conflict-resolution UX may offer more choices, but must not silently change this contract.

### Replace

Replace means replace the backup-managed metadata snapshot, not replace the user's comic files or device access.

- Replace the exported catalogue, library membership, tracking, reading sessions, bookmarks, lists, preferences and source-repository definitions with the backup snapshot.
- Delete/insert in foreign-key-safe order and keep the whole operation transactional.
- Never delete or recreate local_comics or comic_pages; their file bytes remain outside the backup system.
- For each uniquely hash-matched local comic, replace only its backup-owned metadata overrides, category assignments, file links, bookmarks and reading progress with the corresponding backup state.
- For local comics absent from the backup, or whose hashes do not match, preserve their local file records and all local-file-specific state. Report them as unmatched/preserved in the preview.
- Do not restore device-specific source URIs or permission grants. The user may need to reselect/re-authorize files or folders on another device.
- Do not clear, recreate, or write sync transport tables. Restore is not sync and must not manufacture outbox events.

### Preview and confirmation

The preview must distinguish:
- records that will be inserted;
- records already present and retained by Merge;
- records replaced or removed by Replace;
- unresolved conflicts that block apply;
- uniquely matched, unmatched and ambiguous local files;
- local-only files/state that will be preserved.

The confirmation step must state the chosen mode and the consequences. If the plan becomes stale between preview and apply (database content changed), rebuild/revalidate it and require confirmation again.

## Consequences

- Merge is safe and additive but does not reconcile conflicting values.
- Replace restores the selected backup-owned snapshot while preserving local comic bytes and unmatched local files.
- A staged planner, schema/constraint preflight, unique-hash matching, transaction rollback tests and stale-plan protection are prerequisites to enabling restore actions in the UI.
- Preview remains read-only. No Merge or Replace action is exposed until the applier and rollback tests are complete.
