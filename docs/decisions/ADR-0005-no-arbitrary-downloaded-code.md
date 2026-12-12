# ADR-0005: No arbitrary downloaded code in portable sources

**Status:** Accepted baseline

## Decision

Portable source integrations use OPDS or a versioned declarative HTTP manifest. Do not load downloaded Dart, JavaScript or other executable payloads. A separate Android-native APK extension runtime is a later, explicit feature with signature/trust controls.

## Consequences

- Manifest schemas are validated and transformations are bounded; no eval.
- Network access is restricted to declared/approved hosts, with bounded redirects, timeouts, response sizes and request rates.
- Source integrations cannot access the app database, unrelated files or app secrets.
