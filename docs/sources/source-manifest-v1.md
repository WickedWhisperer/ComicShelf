# ComicShelf declarative source manifest v1

This is a data-only source description. It is not executable code, a Dart package, JavaScript, or an APK.

## Security and compatibility

- \`schemaVersion\` must equal \`1\`; unknown fields and capability names are rejected.
- \`baseUrl\` must be HTTPS and its host must appear in \`allowedHosts\`.
- Allowed hosts are exact hostnames; wildcards, ports, URL paths and credentials are not accepted in host entries.
- Endpoint paths are relative to \`baseUrl\`. Parent-directory traversal, absolute paths and backslashes are rejected.
- All requests are GET-only. The manifest cannot supply arbitrary headers, scripts, code, redirect policies or TLS settings.
- Responses are bounded and their returned URLs must remain HTTPS and within the declared host allowlist.
- Authentication values are entered by the user and stored separately from the manifest, keyed by source ID.

## Example

\`\`\`json
{
  "schemaVersion": 1,
  "id": "community.example",
  "name": "Community Comics",
  "baseUrl": "https://catalog.example/api/",
  "language": "en",
  "allowedHosts": ["catalog.example", "images.catalog.example"],
  "capabilities": ["search", "latest", "seriesDetails", "issues", "pages"],
  "endpoints": {
    "search": {"path": "search", "query": {"q": "query", "page": "page"}},
    "latest": {"path": "latest"},
    "series": {"path": "series", "query": {"id": "seriesId"}},
    "issues": {"path": "issues", "query": {"series": "seriesId", "page": "page"}},
    "pages": {"path": "pages", "query": {"issue": "issueId"}}
  }
}
\`\`\`

## Response shapes

Series listings return an object with \`items\`, optional \`nextPage\` and \`previousPage\`. Each item has \`id\`, \`title\`, and \`url\`; \`description\`, \`coverUrl\` and \`language\` are optional.

Issue listings use the same pagination envelope. Issue items require \`id\`, \`title\`, and \`url\`; optional fields are \`displayNumber\`, \`releaseDate\`, \`mediaType\`, and \`sizeBytes\`.

Series detail returns one series object. Page listings return an \`items\` array of objects with \`url\` and optional \`mediaType\`.
