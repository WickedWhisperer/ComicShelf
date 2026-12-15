# Physical Android reader profiling runbook

> Purpose: collect reproducible CBZ reader measurements after PR #34. This is a measurement procedure, not a performance target or a claim that the reader is already smooth.

## Preconditions

- Use a physical Android phone, not an emulator.
- Build the exact main commit being evaluated with the repository's pinned Flutter toolchain.
- Keep the same device, Android version, build mode and archive fixtures for comparisons.
- Use three locally owned/test CBZ files: one small, one large and one image-heavy. Do not upload comic files or include their names/paths in reports.
- Do not clear app data between runs. That would destroy the local library and reading state. Record whether a run is a fresh app process, a first open in the current process, or a revisit with a warm page cache.

## Build and launch

From the repository root:

~~~bash
flutter devices
flutter run --profile -d <device-id>
~~~

If the device is not listed, enable Android developer options and USB debugging, accept the computer's debugging prompt, reconnect the cable and run flutter devices again. Use the device ID printed by that command.

Open Flutter DevTools from the VS Code Flutter/Dart status controls or the running Flutter tool session. Open the Performance view and enable timeline recording.

## Measurement procedure

For each of the three CBZ fixtures:

1. Record the fixture's approximate file size and indexed page count. Use a neutral label such as small-1; do not record the file path.
2. Force-close and relaunch the app without clearing its data. Open the fixture and record process-cold first-page readiness.
3. Navigate forward through at least ten pages at a steady pace. Record whether each next page is ready before or after the page turn and note visible stalls.
4. Jump well ahead in the comic, then immediately navigate to a different page. Confirm that the newly visible page is not held behind obsolete queued preloads.
5. Revisit a page already viewed in this session. Record the warm/cache-hit behavior separately from first decode.
6. Repeat the open and navigation sequence once. Do not combine first-run and repeat-run values into one average.
7. Capture the DevTools Performance timeline and inspect the ComicShelf.reader.* events listed below.
8. Observe memory during the sequence with Android Studio's Memory Profiler or another device-level memory tool. Record peak observed memory and whether it trends upward after leaving/reopening documents.

The first-page event measures the first successful uncached page request, including scheduler wait. It is not necessarily page index zero if the UI requests a preload first. Use the page-index argument when interpreting the event.

## Timeline events

| Event | Interpretation |
|---|---|
| ComicShelf.reader.archive.open_index | Open the CBZ and index ZIP entries in the worker isolate |
| ComicShelf.reader.page.extract | Extract the selected archive entry |
| ComicShelf.reader.image.decode | Decode source image bytes |
| ComicShelf.reader.image.resize | Resize to the requested target dimensions |
| ComicShelf.reader.image.encode | Encode the resized image for the Flutter image widget |
| ComicShelf.reader.cache.hit / cache.miss | Decoded-page cache outcome |
| ComicShelf.reader.request.deduplicated | A concurrent caller reused an in-flight request |
| ComicShelf.reader.page_request | End-to-end page request, including scheduler wait and worker round-trip |
| ComicShelf.reader.first_page_ready | First successful uncached page request for the document session |

Worker-isolate events should be visible in the same VM timeline. If they are missing, record that as a tooling/observability issue; do not infer stage durations from total page-request time.

## Results template

Record one row per run. Use milliseconds for timings and MiB for memory.

| Device / Android | Build commit | Fixture label | Archive size | Page count | Run type | First page | Next-page readiness | Peak memory | Dropped frames / visible stalls |
|---|---|---|---:|---:|---|---:|---|---:|---|
| | | small-1 | | | process-cold | | | | |
| | | small-1 | | | repeat | | | | |
| | | large-1 | | | process-cold | | | | |
| | | large-1 | | | repeat | | | | |
| | | image-heavy-1 | | | process-cold | | | | |
| | | image-heavy-1 | | | repeat | | | | |

Also record:

- Device model, RAM tier if known, Android version and screen refresh rate.
- Flutter version, build mode and exact Git commit.
- Whether the archive is stored locally or supplied by a cloud-backed document provider.
- Any failed page, decoder error, app background/restore issue or worker cleanup issue.
- Whether the timeline contains all expected stage events.

## Interpretation rules

- Compare cold with cold and repeat with repeat on the same device and same fixture.
- Do not compare raw timings across different devices or unrelated archives as if they were controlled experiments.
- Do not claim a performance improvement from timeline instrumentation alone.
- Do not use a single small CBZ as evidence for large/image-heavy archive behavior.
- A passing CI build does not close Android SAF, lifecycle, gesture, memory or frame-pacing verification.
- Keep screenshots/timeline exports free of comic artwork, document paths and personal metadata before attaching them to an issue or PR.

## Related validation still required

The broader Milestone 1/2 device walkthrough also covers SAF permission persistence/revocation, relinking, process recreation, progress/bookmark restoration, landscape, gesture navigation, display cutouts, grouped reader settings and low-memory behavior. Track these separately from the CBZ timing measurements.
