# ComicVault Android SAF validation

This checklist is the physical-device gate for PRs #20–#23. Automated Flutter tests do not prove that Android's Storage Access Framework (SAF), document providers, persisted URI grants, or real SQLite files behave correctly on-device.

## Test setup

- Install the exact debug APK built from the PR head under test.
- Use Android 8.0/API 26 or newer.
- Use disposable test profiles and comic files that you are permitted to use. Do not use production source credentials or personal comic archives.
- Prepare two app installations or two isolated app-data profiles:
  - **Device A (source):** contains the library state to export.
  - **Device B (target):** contains deliberately different local state.
- Test at least one local document provider (for example, Downloads) and one cloud-backed document provider if available.
- Record the app commit SHA, APK SHA-256, Android version, device model, provider name, and test date.

## Fixture state

Create a small, recognizable dataset before export:

- One publisher, series, and issue that will exist in the backup.
- One tracked issue with a non-default read/ownership state and a reading session.
- One reading list with at least two ordered entries.
- One bookmark and one user preference.
- One source-repository definition using a harmless test URL and no credentials.
- One imported local comic whose SHA-256 can be matched on Device B.
- On Device B, also create a different local comic whose SHA-256 is absent from the backup, with a category assignment and a local-file link where possible.
- Give Device B one catalogue record that conflicts with a backup record by stable identity. For a separate conflict case, use a secondary unique key collision.

Keep a note of the expected IDs, hashes, read state, category membership, and record counts. Never add comic bytes, SAF URIs, credentials, or sync transport data to the backup fixture.

## Export checks — Device A

1. Open **More → Backup & restore** and confirm the metadata-only explanation is visible.
2. Export to a local Downloads location through the Android document picker.
3. Confirm the picker allows the user to choose the destination and the resulting file has the .comicvault extension.
4. Repeat the export to a cloud document provider, if available.
5. Cancel an export from the picker and confirm the app does not report a successful backup or update the last-successful-backup status.
6. Confirm a successful export updates the backup status with the filename, timestamp, size, and scope.
7. Inspect a copy of the archive with a ZIP reader. Confirm it contains the versioned manifest and expected metadata datasets, and does not contain comic/page bytes, absolute paths, SAF content:// URIs, OAuth tokens, source passwords/cookies, or sync outbox/checkpoint records.

**Pass condition:** both completed exports can be selected again, the app reports the correct status, and the archive contains only the documented backup scope.

## Read-only preview checks — Device B

1. Select the exported .comicvault file through the Android document picker.
2. Confirm the preview displays the backup creation time/app version, aggregate counts, per-dataset counts, and matched/new/unmatched/ambiguous file information where applicable.
3. Capture the target database record counts and relevant fixture values before preview.
4. Open the preview, leave it, and open it again. Confirm the database is unchanged.
5. Cancel the picker and confirm no preview or database mutation is reported.
6. Select a non-.comicvault file and confirm a clear validation error.
7. Select a corrupted or checksum-modified archive and confirm validation fails before any restore plan can be applied.
8. If the provider permits it, revoke or remove access to a previously selected document and retry. The app must show a recoverable error and allow the user to reselect the file.

**Pass condition:** preview is read-only; invalid files and provider errors are recoverable and never mutate the library.

## Merge checks — Device B

1. Start from a copy of the populated target fixture and select the valid backup.
2. Prepare **Merge** and review the planned insert counts and conflicts.
3. Verify a stable-identity collision retains the complete local row; it must not silently overwrite local fields.
4. Verify a secondary unique-key collision blocks apply and identifies the affected dataset/record.
5. Verify new backup catalogue/tracking/list/settings records are staged for insertion.
6. Confirm the merge dialog names the selected operation and its consequences.
7. Cancel the confirmation once. Verify no rows changed.
8. Prepare again and confirm Merge.
9. Verify missing backup-managed records were inserted, conflicting local records remain unchanged, and no local records were deleted.
10. Verify file-specific backup state is attached only to the uniquely SHA-256-matched local comic. Missing or ambiguous matches must not create a local comic row or be attached arbitrarily.

**Pass condition:** Merge is additive, conservative on identity conflicts, and never deletes local data.

## Replace checks — Device B

1. Reset Device B to a fresh copy of the populated target fixture.
2. Select the same valid backup and prepare **Replace**.
3. Review the summary and confirm it distinguishes replaced backup-managed records from preserved local files/state.
4. Cancel the confirmation. Verify all database values are unchanged.
5. Prepare again and explicitly confirm Replace.
6. Verify backup-managed catalogue, library membership, tracking, reading sessions, bookmarks, lists, preferences, and source-repository definitions now reflect the backup snapshot.
7. Verify every pre-existing local_comics row and every comic_pages row remains present with unchanged identifiers, file hashes, page counts, and file bytes.
8. Verify unmatched local comics retain their metadata overrides, category assignments, bookmarks/progress, and local-file links.
9. Verify a matched local comic receives only the backup-owned file-specific state described by the restore contract.
10. Verify source URIs and persisted SAF permission grants were not replaced by values from the backup.
11. Verify sync outbox/checkpoint/receipt/conflict-clock tables and the encrypted credential vault are unchanged.
12. Reopen the library and a local comic. Confirm the local file remains readable and progress/bookmarks match the expected post-restore state.

**Pass condition:** Replace changes only backup-managed metadata/state; it does not delete or rewrite comic files, page rows, device grants, unmatched local state, sync transport state, or credentials.

## Failure and lifecycle checks

- Force-stop and relaunch the app between preview and apply. No partially applied restore may appear.
- Change a relevant database row after preparing a plan but before confirming it. Apply must reject the stale plan and require a fresh preview/plan.
- Trigger a recoverable provider read/copy error. The app must clear its loading state and show an actionable error.
- Confirm temporary cached backup files are removed after success, cancellation, and validation failure.
- Repeat Merge and Replace with an empty target library and with a populated target library.
- Repeat with a larger valid archive close to the documented size limit, without using an archive that could exhaust device storage.

## Evidence record

| Field | Result |
|---|---|
| PR / commit SHA | |
| APK SHA-256 | |
| Android version / device | |
| Document provider(s) | |
| Export to local provider | Pass / Fail / Not run |
| Export to cloud provider | Pass / Fail / Not available |
| Read-only preview | Pass / Fail |
| Merge and cancellation | Pass / Fail |
| Merge conflict gating | Pass / Fail |
| Replace and cancellation | Pass / Fail |
| Local comic/page preservation | Pass / Fail |
| SAF URI/grant preservation | Pass / Fail |
| Sync/credential preservation | Pass / Fail |
| Invalid archive/provider recovery | Pass / Fail |
| Evidence links / notes | |

Do not mark the backup/restore PR stack device-verified until the relevant rows have been completed on a physical Android device. Keep PR #23 in draft until PRs #20–#22's dependent export/preview flows and PR #23's Merge/Replace flows pass this checklist.
