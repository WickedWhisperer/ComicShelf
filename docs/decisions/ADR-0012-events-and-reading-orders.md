# ADR-0012: Story arcs, reading orders and personal lists

- **Status:** Accepted for Milestone 4
- **Date:** 2026-12-12

## Context

Western comic events span multiple series and runs. Their canonical sequence may include prologues, main issues, tie-ins, epilogues, annuals and optional entries. Some issues may be absent from a user's catalogue or unavailable from their configured content sources. Personal pull and wishlist collections have different intent from a curated reading order.

## Decisions

1. Model a story arc/event separately from any one series or reading list.
2. Preserve an ordered event-to-issue relation with a role and optional flag.
3. Keep personal reading lists separate from event metadata. A list may be custom, event-linked, pull or wishlist.
4. A list entry may link to a catalogue issue or retain a missing-issue placeholder with series title, issue number and title snapshots.
5. Progress counts required entries only by default. Optional tie-ins remain visible but do not reduce completion percentage unless the user explicitly includes them.
6. Next-unread selection skips unresolved placeholders so they remain visible without blocking access to later available issues.
7. Reordering applies to the user's list only; it never mutates provider/event order.
8. Reading order state remains local-first and does not require a source, download or account.

## Consequences

- Schema v7 adds `story_arc`, `story_arc_issue`, `reading_list` and `reading_list_item`.
- Issue read status remains the source of truth for completion; list entries do not duplicate read state.
- The first implementation uses local/manual event and list creation. Provider-supplied event orders and Metron synchronization remain optional follow-up work.
- Continue opens a linked local comic when available; otherwise the UI identifies the next issue without implying content availability.
