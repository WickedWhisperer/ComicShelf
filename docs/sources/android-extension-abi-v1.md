# ComicShelf Android Source Extension Metadata — API v1

**Status:** Inspection contract only; executable extension loading is not enabled.

This document defines the manifest metadata that the APK inspector recognizes. It is deliberately not a promise of binary compatibility with Mihon/Tachiyomi extensions.

## Required Android application metadata

Declare these keys inside the APK's Android `<application>` element:

| Key | Type | Requirement |
|---|---|---|
| `com.comicshelf.extension.api_version` | integer | Required; must equal `1` |
| `com.comicshelf.extension.source_class` | string | One of source class or factory class is required |
| `com.comicshelf.extension.source_factory` | string | Alternative entry point for extensions exposing multiple sources |

Optional metadata:

| Key | Type | Meaning |
|---|---|---|
| `com.comicshelf.extension.name` | string | Human-readable extension name |
| `com.comicshelf.extension.language` | string | BCP-47 language tag; defaults to `und` |
| `com.comicshelf.extension.capabilities` | comma-separated string | Declared source capabilities; informational until runtime validation exists |
| `com.comicshelf.extension.warning` | string | Content warning shown during review |

## Inspection behavior

The Android bridge:

1. Lets the user select an APK through the system document picker.
2. Copies at most 100 MB into app cache and removes the temporary file after inspection.
3. Uses Android package metadata APIs to read package name, version, application metadata and APK signing certificates.
4. Computes SHA-256 fingerprints from the APK signer certificates.
5. Marks the package compatible only when API version 1 and a source class/factory declaration are present.
6. Compares signer fingerprints with the user's explicit on-device trust decisions.

An unsigned or unreadable APK is rejected. A package with missing or unsupported API metadata is marked incompatible and cannot be trusted through this UI.

## Security boundary

- Trust is attached to a signer fingerprint, not a package name.
- Trust does not establish that code is safe.
- APK signing authenticates the publisher identity; it does not sandbox the APK.
- The current prototype does not install the APK, create a class loader, reflectively instantiate code, or register a source.
- The bridge reports `runtimeEnabled=false` and `extensionRuntimeMode=inspection_only`.
- No Mihon/Tachiyomi binary compatibility is implied. Any compatibility adapter requires separate API, license and behavior review.

Production execution remains blocked on a threat model, permission review, signer rotation/downgrade policy, malicious package fixtures, lifecycle isolation, and real Android install/uninstall testing.
