# ADR-0010: PDF and RAR/CBR adapter feasibility

- **Status:** PDF candidate validated; adapter implementation pending. RAR/CBR remains gated.
- **Date:** 2026-12-12
- **Milestone:** 2 — Reader modes and polish

## Context

The format-agnostic `ComicDocument` contract should allow PDF and RAR/CBR documents without coupling the reader UI to a renderer or archive library. The app currently imports CBZ/ZIP only. Adding a reader adapter without a corresponding safe import, durable SAF access, page-count/index persistence and lifecycle tests would create a format that users cannot reliably import or resume.

## PDF package evaluation

The current candidate is `pdfx 2.11.1`:

- Pub.dev lists an MIT license and Android support; the package's Android renderer uses the platform `PdfRenderer`.
- The renderer API exposes document page count, page open/render/close and encoded page bytes, which can be adapted to `ComicDocument.loadPageImage`.
- Its Android support floor is below ComicShelf's API 26 target.
- The page lifecycle must be explicit: close each rendered page and close the document. The package documentation warns that not closing a page before opening another can crash on Android.
- Its renderer supports a crop rectangle and output dimensions. This is useful for the existing page-fit and crop controls.

References:
- https://pub.dev/packages/pdfx/versions/2.11.1
- https://pub.dev/documentation/pdfx/latest/
- https://pub.dev/packages/pdfx/license

## Decision for this milestone

Treat `pdfx 2.11.1` as the preferred PDF renderer candidate, but do not add it until dependency resolution can regenerate `pubspec.lock` with the repository's pinned Flutter 3.50.3 toolchain. Do not hand-edit the lockfile. The adapter must also be paired with PDF import/indexing through SAF and tests for page lifecycle, malformed files, large page dimensions, orientation, memory bounds and progress restoration.

## RAR/CBR feasibility

The current `rar` package on pub.dev advertises Android support through native `libarchive` compiled and accessed through FFI, with a package-level MIT license and BSD licensing noted for the native library. This is a promising feasibility candidate, not sufficient evidence for production readiness.

Before adopting it, validate:
- actual RAR4 and RAR5 fixture coverage, including solid archives and encrypted archives;
- upstream `libarchive` version and build provenance for every Android ABI;
- native build reproducibility and supported NDK/CMake/AGP versions;
- license/notice inventory for all bundled native code;
- bounded entry count, decompressed size, compression ratio, path traversal and symlink protections;
- memory use when decoding large pages and handling malformed archives;
- whether required RAR variants are supported without proprietary or restricted components.

Do not silently treat CBR as CBZ renamed to .rar. Do not add a low-confidence native dependency to the core reader until the above checks pass. CB7 remains separately gated and is not implied by RAR support.

References:
- https://pub.dev/packages/rar
- https://pub.dev/packages/rar/license
- https://www.libarchive.org/

## Consequences

- The core reader remains CBZ-only until a complete import-to-reader vertical slice exists for another format.
- PDF and CBR decisions remain adapter-level; they must not change the format-agnostic reader presentation contract.
- No archive should be extracted wholesale. All adapters must use bounded, lazy page delivery and recoverable page-level errors.
