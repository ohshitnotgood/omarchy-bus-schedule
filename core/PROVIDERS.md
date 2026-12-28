# Adding a transit provider

Create `core/<city>/index.mjs` and change the provider import in [Api.mjs](Api.mjs).
The module exports below are the interface checked by [Transit.mjs](Transit.mjs).
Use [the SL adapter](stockholm-sl/index.mjs) as a reference or start from the
[offline example](../tests/provider.mjs). The manifest ID identifies the installed
plugin. Leave it unchanged when swapping providers in this checkout.

## Calls from the shared service

| Method on `api` | Result |
| --- | --- |
| `getPlaceId(siteId)`, `getSiteId(placeId)` | Convert between the stable stop key and the planner's wire ID. Identity functions work when they match. |
| `searchStops(query)`, `getDepartures(siteId)`, `planTrip(from, to)` | Command argument array for an asynchronous Quickshell Process. Both planner arguments are site IDs. |
| `readHits(text)`, `readDepartures(text)`, `readTrips(text)` | Search results, JSON-compatible cache payload, or trip options. |
| `getAreas({ departures, fetchedAt })` | Stop groups from a cached payload and its Unix timestamp in milliseconds. |

## Class exports

Export these six constructors, using aliases if the city calls them something else.
The last column lists the corresponding public names from `Api.mjs`.

| Provider export | Required behavior | Public alias |
| --- | --- | --- |
| `SearchRequest(query)` | `command()` returns argv | `StopSearchRequest` |
| `SearchResponse(text)` | `.hits` contains stops | `StopSearchResponse` |
| `DeparturesRequest(siteId)` | `command()` returns argv | `DepartureRequest` |
| `DeparturesResponse(textOrPayload)` | `.departures` is cacheable. `stopsByArea(fetchedAt)` returns groups. | `DepartureResponse` |
| `JourneyRequest(fromPlaceId, toPlaceId)` | `command()` receives the converted IDs through the constructor | `TripRequest` |
| `JourneyResponse(text)` | `.trips` contains journey options | `TripResponse` |

Use fixed HTTPS endpoints, bounded timeouts and response sizes, and separate
arguments for user input. Avoid shell interpolation. Throw on invalid payloads
so failed requests preserve the last good cache. Return empty arrays for valid
empty results. Keep network and parsing work out of the UI.

## Normalized values

- Stops have `{ siteId, name, area? }`. Use stable string IDs of 1–128 letters,
  digits, underscores or hyphens. Map arbitrary external keys to safe local IDs.
  The optional area selects one group by name within a shared site.
- Groups have `{ name, departures }`. Each departure has `{ routeId, mode, line,
  destination, track, minutes, nextForRoute }`. Use whole minutes and an empty
  string for a missing track. Mark only the earliest row per stable route ID.
- Trips have `{ start, end, minutes, legs }`. Supply local clock strings and total
  travel minutes. Each leg has `{ from, to, line, walk, direction, platform, start,
  end, departureMs, arrivalMs }`. Use Unix milliseconds for boarding departure
  and pickup arrival, or null if unavailable. The shared code handles trip IDs,
  countdowns, and choosing the next journey.
- Validate fields and limit collections before returning them. The SL adapter
  caps search results and journeys at ten each. Use plain text for all names.

## Settings and policies

Export `city`, `title`, `shortName`, and a unique lowercase `cacheName` using
letters, digits and hyphens. Optionally set `primarySite` for the legacy
`departures.json` filename. Export `filters` as an array of `{ mode, label }`
or `{ mode, key }` for existing translation keys. An empty mode means all.

Implement `validSiteId(id)`, `validStop(stop)`, `defaults()` (up to five stops),
`stopChoices(hit)` (normally `[hit]`), `routeBelongsToStop(routeId, stop)`,
`matchesMode(row, filter)`, and `linePrefix(mode)`. Only the provider should
know the city's time zone, transit categories, and API encoding.

Run `node tests/provider.mjs` to check the interface and example adapter.
