# ADR-0013: Gated Android extension APK inspection and signer trust

**Status:** Accepted for PR 9 prototype; production runtime deferred  
**Date:** 2026-12-12

## Context

PR 8 established portable OPDS and declarative HTTP sources and a versioned Android bridge. Mihon/Komikku provide a useful behavioral reference for source repositories and APK extension management, but their extensions execute as host-process code. A signature match authenticates the signer; it does not prove an extension is harmless or sandboxed.

The project specification explicitly gates APK execution on a threat model, signer trust, compatibility, permission UX, lifecycle handling and malicious-package tests.

## Decision

1. Add a versioned Android bridge v2 while preserving existing credential-vault operations.
2. Implement APK inspection only: bounded temporary copy, Android package metadata, ComicShelf API metadata and SHA-256 signer fingerprints.
3. Store explicit signer trust/revocation decisions on the device. Do not silently trust a signer.
4. Expose an Android-only Browse → Extensions review screen. Portable OPDS/declarative sources remain unchanged.
5. Report the extension runtime as `inspection_only`; do not install APKs, create class loaders, reflectively instantiate classes, execute code or register extension sources in this PR.
6. Define ComicShelf metadata keys separately from Mihon/Tachiyomi. No binary compatibility is claimed.

## Security constraints

- Maximum inspected APK size is 100 MB.
- APK bytes are held in app cache only for inspection and the temporary file is deleted afterward.
- Unreadable or unsigned APKs are rejected.
- Incompatible API metadata is displayed and cannot be trusted through the UI.
- A trusted signer is not a safe signer. The UI repeats this warning.
- APK inspection and trust are not an extension sandbox.
- No new install permission is requested.

## Consequences

- Users can inspect package identity and make/revoke an explicit publisher trust decision.
- This is not a functioning third-party APK source runtime; OPDS and declarative HTTP sources remain the usable source options.
- Production execution requires a separate reviewed design and tests for signer rotation, downgrade, permissions, package lifecycle, cancellation, failure isolation and malicious extensions.
- If those requirements cannot be met, the app retains portable sources and does not ship APK execution.

## References

- [Android extension metadata contract](../sources/android-extension-abi-v1.md)
- [Mihon extension loader](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionLoader.kt)
- [Mihon extension installer](https://github.com/mihonapp/mihon/blob/main/app/src/main/java/eu/kanade/tachiyomi/extension/util/ExtensionInstaller.kt)
- [Mihon extension FAQ](https://mihon.app/docs/faq/browse/extensions)
