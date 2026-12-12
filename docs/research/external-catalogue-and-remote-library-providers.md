# External catalogue and remote library provider research

**Reviewed:** 12 December 2026  
**Scope:** ComicShelf Milestone 6; this is a provider integration plan, not a claim that every connector capability is complete.

## Provider policy

- Providers are optional. Local catalogue, library and reader must remain usable when every provider is disabled or offline.
- Provider identifiers are stored in the external_identifier table; they never become local primary keys.
- Search results are candidates. Users select a local target and review field-level conflicts before values are applied.
- Store provider, canonical source URL, retrieval timestamp, API/mapping version and applicable license with imported metadata.
- Never infer artwork rights from metadata rights. Use local archive covers first; otherwise use separately licensed images with explicit attribution/cache policy.
- Store user API tokens only in Android Keystore-backed secure storage. Do not log request headers, query secrets or token values.
- Use HTTPS, same-origin redirects only (currently redirects are blocked), bounded JSON responses and explicit timeouts.
- Do not scrape commercial catalogues or bundle a provider token.

## GCD — Grand Comics Database

**Role:** Primary comics-focused metadata candidate for Western periodicals, series, publishers and issues.

**Upstream resources**
- Site: https://www.comics.org/
- API wiki: https://github.com/GrandComicsDatabase/gcd-django/wiki/API
- Project repository: https://github.com/GrandComicsDatabase/gcd-django

**Integration rules**
- GCD describes its API as a first REST API; its schema and deployment are evolving. Keep all JSON field mapping behind GcdMetadataAdapter and a named mapping version.
- The current adapter uses the documented series list resource (/api/series/) and name filtering. Do not assume undocumented endpoints or fields.
- Treat anonymous quota as limited; queries are user-initiated, not background crawls. Respect 429 responses and avoid automatic retries.
- For each imported field, retain GCD provider identity, record URL, retrieval time and CC-BY-SA-4.0 license identifier. Attribution/share-alike obligations apply to the database data and derived datasets as required by the license.
- GCD's cover scans and contributor uploads are not included automatically in metadata reuse rights. Do not download, cache or redistribute GCD cover images under the database license.
- Search follows same-origin GCD pagination for at most three pages, caches results in memory for ten minutes and retries a 429 once using bounded Retry-After backoff. No live response was captured in this implementation environment. A synthetic test payload must never be described as a captured response. A recorded live fixture remains a release-quality follow-up; CI must use recorded fixtures and never call production GCD.

**Current implementation**
- Optional provider toggle, user-triggered series search, version-isolated mapper, candidate attribution and provenance.
- Selecting a candidate links the external GCD ID to an existing local series and queues supported fields for review.
- No cover images are fetched.

## Metron

**Role:** Optional, authenticated comic metadata source with rich Western-comic entities and useful external GCD ID mapping.

**Upstream resources**
- Site: https://metron.cloud/
- API documentation: https://github.com/Metron-Project/metron/blob/master/api/README.md
- Base URL: https://metron.cloud/api/

**Authentication and API behavior**
- All API endpoints require authentication.
- Use a user-generated API token with Authorization: Bearer token; do not ask for the user's account password and never embed a shared application token.
- Read-only access is available to authenticated users; editor/admin rights are needed for writes. ComicShelf uses read-only search only.
- List endpoints are paginated (count, next, previous, results; default page size varies, commonly 100). Name filtering uses ?name=...
- Detail endpoints may provide attribution entries for descriptive content. Preserve and display those upstream attributions if detail data is later imported.
- Detail endpoints support If-Modified-Since/Last-Modified; general list endpoints do not support conditional requests.
- Observe X-RateLimit-* headers and 429 responses. Honor retry guidance; do not blindly retry POST/PUT/PATCH.
- Do not assume Metron cover images are licensed for reuse. API access is not a blanket image license.

**Current implementation**
- Optional provider toggle, user-supplied bearer token in secure storage and read-only series search.
- External IDs remain separate from local series IDs.
- Search follows at most three pages, hydrates up to ten series details, caches search results in memory and uses Last-Modified/If-Modified-Since for detail refreshes. 429 exceptions include available X-RateLimit headers. Persistent cache and proactive remaining-quota UI remain follow-up work.

## Open Library

**Role:** Supplementary ISBN and collected-edition enrichment for trade paperbacks, hardcovers, graphic novels and omnibuses. It is not a periodical issue database.

**Upstream resources**
- API: https://openlibrary.org/developers/api
- Data use / license FAQ: https://openlibrary.org/help/faq/using
- Search endpoint: https://openlibrary.org/search.json
- Edition detail endpoint: https://openlibrary.org/books/{OLID}.json

**Integration rules**
- Search works, then resolve actual edition_key values through edition detail records. Never treat a Work key as an Edition ID.
- Use exact edition title, ISBN-10/ISBN-13, publisher, publication date and page count where returned by the edition record.
- The catalog metadata is CC0 1.0; artwork and cover image rights must still be evaluated separately.
- Identify the client with a descriptive User-Agent containing the user-configured contact email.
- Keep requests low volume; current adapter spaces requests at least one second apart and caps a lookup to five edition detail records.
- Do not bulk-harvest via the public search API. Use official dumps for bulk use cases.
- Editions are not assumed to contain a known set of periodical issues. Do not create EditionIssue links without verified contents.

**Current implementation**
- Optional provider toggle, contact email stored securely, work search followed by actual edition detail fetch, ISBN/edition creation, external ID link and field provenance.
- No cover art is fetched.

## Komga

**Role:** Optional user-configured remote comic library, not a required service and not a content host operated by ComicShelf.

**Upstream resources**
- Site/docs: https://komga.org/
- REST API: https://komga.org/docs/openapi/komga-api/

**Current implementation**
- HTTPS user-provided base URL and user-generated API key.
- Key is stored in Android Keystore-backed secure storage.
- Connection validation through the libraries endpoint and read-only series search through the series list endpoint.
- Remote server records are separate from OPDS repositories and metadata provider configuration.

**Not yet implemented**
- Library/collection/series/book hierarchy, book file/page streaming, reader integration, read-progress synchronization, version capability negotiation and real-server integration fixtures.

## Kavita

**Role:** Optional user-configured remote library for comics and other supported reading formats.

**Upstream resources**
- Site/docs: https://www.kavitareader.com/
- API docs: https://www.kavitareader.com/docs/api/

**Current implementation**
- HTTPS user-provided base URL and user-generated auth key.
- Key is stored in Android Keystore-backed secure storage.
- Connection validation and read-only series search.
- Remote server records are separate from OPDS repositories and metadata provider configuration.

**Not yet implemented**
- Library/collection/series/book hierarchy, chapter/page streaming, reader integration, read-progress synchronization, version capability negotiation and real-server integration fixtures.

## Artwork provenance model

The UI must show source, source URL, license, attribution and cache policy whenever external artwork is used. Provider metadata adapters in this milestone intentionally return no external artwork. Catalogue cards should continue preferring:
1. a thumbnail generated from the user's own imported archive;
2. an image returned by an authorized content source under its terms;
3. separately licensed/public-domain artwork with recorded attribution;
4. a generated placeholder.

Never assume a metadata provider's cover field is covered by the metadata license.

## Test strategy and release gates

- Unit-test provider mappers against deterministic local JSON fixtures.
- GCD: add a captured live response fixture after a maintainer-verified API request; keep CI offline.
- Metron: test token header, pagination, 401/403/429, attribution, conditional detail caching and redaction.
- Open Library: test Work-to-Edition resolution, ISBN-10/13, missing edition IDs, malformed dates, 1 req/s throttle and CC0 provenance.
- Komga/Kavita: test URL validation, token redaction, endpoint fixtures, server errors and remote-ID isolation.
- Device QA: connect to real Komga and Kavita instances, browse libraries/books, open/stream a book and verify progress behavior before marking the full remote connector acceptance complete.
