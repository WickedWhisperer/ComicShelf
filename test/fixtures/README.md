# Test fixtures

Keep only synthetic, generated or explicitly redistributable fixtures here.

- Do not commit user comic archives, scans, cover art or copyrighted comic pages.
- Generate minimal CBZ/ZIP fixtures in tests from tiny synthetic images and ComicInfo.xml strings.
- Include malformed ZIP/XML fixtures for path traversal, corrupt archive, oversized entry and invalid image tests.
- Record fixture origin and license in this file before adding any binary fixture.
- Keep large/generated test files out of the repository; prefer deterministic generators under `tool/`.
