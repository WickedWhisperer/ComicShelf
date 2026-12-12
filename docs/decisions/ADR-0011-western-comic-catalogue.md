# ADR-0011: Western comic catalogue identity and metadata provenance

- **Status:** Accepted for Milestone 3
- **Date:** 2026-12-12

## Context

A Western comic collection cannot be represented safely as a series title plus an integer chapter number. Runs reboot, numbering restarts, annuals and specials coexist with regular issues, variants have distinct print/cover identities, and collected editions reprint multiple issues. Imported files may be useful without a catalogue match.

Metadata providers can disagree or change their response formats. A refresh must not overwrite user corrections, and provider identifiers must not become internal primary keys.

## Decisions

1. Model publisher, imprint, series/run, issue, variant, edition and creator/issue-credit as distinct records.
2. Preserve issue display numbers as text. Do not enforce uniqueness on issue title or display number.
3. Keep local files separate from catalogue facts and connect them through an optional local-file link.
4. Keep reading state, ownership, rating, notes, condition/grade and purchase details in user-owned tables, never on catalogue issue rows.
5. Retain provider IDs as external identifiers and store field-level provenance.
6. Match explainably. Provider ID and barcode/ISBN are strongest; series/run identity and exact issue display number are required supporting signals. Auto-link only with a conservative score and clear lead; otherwise require manual selection.
7. Merge metadata by precedence: user override, local ComicInfo, primary provider, secondary provider. Preserve competing provider values/provenance rather than destructively overwriting.
8. Treat GCD API v1 as an unstable external contract behind a versioned mapper. Do not assume API field names or cover-image rights are permanent. Record CC BY-SA 4.0 attribution and source provenance for imported data.
9. Keep Metron optional and user-authenticated; do not write to remote accounts in this milestone. Do not integrate Comic Vine by default.

10. Persist competing provider field values in a dedicated candidate table. Users must be able to compare the current value and provider candidates and explicitly accept a candidate or retain the current value; resolving one candidate supersedes competing pending values for that field.
11. Keep live GCD HTTP transport out of the local-first catalogue milestone. The API is experimental and its response schema is explicitly unstable; validate a captured live response when the external-catalogue connector is implemented, and never label synthetic test data as a captured response.

## Consequences

- Schema v5 introduces catalogue and user-state tables while retaining the existing local CBZ database.
- The initial GCD adapter is a deterministic mapper, not an automatic network crawler.
- Artwork rights are handled separately from metadata rights.
- PR 7 adds event/story-arc and reading-order entities rather than conflating them with series or issues.
