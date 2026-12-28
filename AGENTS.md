# Stockholm Traffic

Preserve the following behavior when changing the Omarchy plugin.

## Transit providers

Keep city-specific endpoints, request and response models, ID encoding, local
time handling, mode mappings, labels, and default stops inside the provider.
Stockholm SL lives in `core/stockholm-sl/`. The SL examples below describe that
provider only. Keep polling, caching, favorites, and UI behavior shared.

To add a city, implement the [provider contract](core/PROVIDERS.md) in
`core/<city>/index.mjs` and change the provider import in `core/Api.mjs`.
Only that file selects the active provider. Keep the plugin registration ID
stable. Give each provider a unique `cacheName` and preserve existing providers'
cache paths so their saved stops and favorites remain separate.

- Use `createApi(provider)` in `core/Transit.mjs` to validate the adapter.
  Shared code must use the selected API or shared helpers and avoid direct
  imports from city folders.
- Use `getPlaceId` and `getSiteId` for ID conversion. Pass site IDs to
  `planTrip` so the adapter converts them exactly once.
- Use `searchStops`, `getDepartures`, and `planTrip` to build commands for the
  asynchronous service. Use `readHits`, `readDepartures`, `getAreas`, and
  `readTrips` to translate responses and cached data into shared models.
- Preserve the public class aliases in `core/Api.mjs` when changing adapters.

| Provider exports | Public aliases |
| --- | --- |
| `SearchRequest`, `SearchResponse` | `StopSearchRequest`, `StopSearchResponse` |
| `DeparturesRequest`, `DeparturesResponse` | `DepartureRequest`, `DepartureResponse` |
| `JourneyRequest`, `JourneyResponse` | `TripRequest`, `TripResponse` |

When changing the contract, update the provider guide, the SL adapter, and
the [mock ferry provider](tests/provider.mjs) together. Run
`node tests/provider.mjs` and the affected regression tests.

## Background fetching

`core/Service.qml` owns one polling timer shared by all bar widgets across monitors.
Use a shared worker per distinct SL site. The original Centralen, T-Centralen and Stockholm City entries use `9091001001001080`.

Fetch once when the cache directory is ready and every 5 seconds thereafter.
Opening or closing a popup must leave the timer unchanged and must never
trigger an extra request. Keep the four-second request timeout. Skip a cycle
if a request or cache write is still in progress.

## Cache writes

Store the original snapshot at `$XDG_CACHE_HOME/omarchy/stockholm-traffic/departures.json`.
Use `departures-<siteId>.json` alongside it for other sites. Use `~/.cache` when `XDG_CACHE_HOME` is unset or empty.

- Validate each response with `DepartureResponse` before writing.
- Atomically replace the file on every successful cycle, even when departures
  are unchanged. Store `fetchedAt` as Unix time in milliseconds and `departures`
  as the full SL response array.
- Reload the site cache after each successful write. On failure, retain the last
  good snapshot and let the next scheduled cycle retry.

## Favorite departure or trip

Keep a single favorite in the shared service. Write only its ID to the
extensionless `favorite` file beside `departures.json`. Clearing the favorite
writes an empty file. Polling and filtering must leave this file untouched.
Prefix the ID with `departure:` or `trip:` and preserve existing unprefixed IDs through migration.
For trips, store only the ordered pair of origin and destination site IDs.
Use one favorite link beside the Upcoming trips heading for the whole route.
Keep favorite controls off individual trip cards. Follow the earliest upcoming boarding across all lines.
Show the starting stop and destination in the bar for both favorite types.
Refresh the saved pair on the shared timer. Cancel outstanding work on replacement or removal.

For departures, use the departure stop, destination, transport type, track, and line as the route ID.
Exclude timestamps and journey numbers. Keep repeated trips visible and star
only the earliest matching departure.

Resolve the favorite against all cached departures before applying quick filters.
Show the line, destination, and time in the bar (`T11 T-Centralen → Akalla · 2 mins`, B for buses) and a single non-scrolling row above the
stop lists. If the saved route is absent, show “favorite route not available
at the moment” in both places and allow the user to clear it. With no favorite,
keep the `SL` bar label and hide the section.

## Bar and popup reads

The service reads each cache on startup, on popup open, and after each write, including while closed. Keep network requests out of the widget. If the first snapshot
is pending, show the loading state.

Start each row with **B** for bus, **M** for metro or **J** for Pendeltåg, followed by the line number.
Include Pendeltåg under Metros and in the combined view. Use J in the top bar too.
Use `stopsByArea(snapshot.fetchedAt)` to derive the displayed departures. Preserve
scroll positions by leaving the model untouched when the rows are unchanged.
Show a warning if a refresh fails or the snapshot is older than 45 seconds
when read. Keep available rows visible. Distinguish a failed load from a
successful response with no upcoming departures.

## Stop search

Run SL location lookups through the service independently of departure polling.
Debounce edits by 250 ms. Cancel pending work on edits, Escape, or popup close.
Only the latest query may update the results. Keep stop names in plain text.

Persist up to five regular stops in `stops.json`. Enter adds the highlighted
result. Keep the limit independent of filters and exclude the favorite.
Deleting a regular stop must not clear the favorite or interrupt its updates.

## Trip Planner

Use the shared stop-only search field for both endpoints. Keep selected stops
in memory for the shell session, separate from the saved departure list.
Send a planner POST when both stops are selected. Cancel stale work on edits
or dismissal. Only an explicit favorite action changes the favorite. Keep departure polling independent.
Use Base64-encoded site IDs for both place IDs. Display Stockholm times,
preferring real-time predictions over scheduled times.
