# ADR-0006: Metadata provenance and artwork licensing

**Status:** Accepted baseline

## Decision

Retain provider/source/license provenance for third-party metadata and artwork independently. Do not assume an API's data license also grants rights to redistribute cover artwork.

## Consequences

- Provider integrations require terms, attribution, caching and rate-limit review.
- User-entered metadata wins over provider refreshes.
- Secondary providers fill gaps rather than destructively overwriting populated fields.
- Artwork is not bundled or redistributed without an appropriate license.
