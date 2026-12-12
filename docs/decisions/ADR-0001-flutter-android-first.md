# ADR-0001: Flutter Android-first with native source bridge

**Status:** Accepted baseline

## Decision

Build the application UI and portable domain/data layers in Flutter/Dart. Keep Android-specific source APK loading in a Kotlin module behind a typed Pigeon or versioned platform-channel bridge. OPDS and declarative HTTP sources remain portable.

## Context

Mihon extensions are Android APKs loaded using Android package metadata, signature verification and class loading. Flutter AOT is not a cross-platform runtime for arbitrary downloaded Dart modules.

## Consequences

- Android can eventually support a Mihon-like extension model after a proof of concept and security review.
- iOS and desktop use portable OPDS/manifest integrations rather than APK extensions.
- APK extensions run with host-process privileges; signatures authenticate publishers but do not sandbox code.
- No production APK extension support is promised until compatibility, trust, install and uninstall flows are tested.
