# ADR-0004: Western comic issue identity

**Status:** Accepted baseline

## Decision

Represent series/run, issue, variant/printing and collected edition as distinct concepts. Preserve the provider's display issue number as text and retain structured sort metadata separately.

## Context

Western comics contain reboots, duplicate series titles, annuals, specials, fractional/non-numeric numbering, variants and collected editions. A title plus issue number is not a safe identity.

## Consequences

- Never impose a global unique constraint on series title or issue display number.
- Matching considers publisher/imprint, run year/volume, external IDs, barcode/ISBN, issue number and variant/edition.
- Ambiguous matches require user confirmation.
