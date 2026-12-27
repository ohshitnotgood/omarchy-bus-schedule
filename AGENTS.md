# Stockholm Traffic

Preserve the following behavior when changing the Omarchy plugin.

## Background fetching

`Service.qml` owns one polling timer shared by all bar widgets across monitors.
Use `DepartureRequest` in `Departures.mjs` to fetch SL site `9091001001001080`.

| Event or state | Fetch schedule |
| --- | --- |
| Service starts | Fetch once as soon as the cache directory is ready |
| All popups closed | Every 30 seconds |
| At least one popup open | Every 5 seconds |

Opening or closing a popup changes the interval without triggering an immediate
request. Track open popups across monitors and return to 30 seconds only when
the last one closes. Keep the four-second request timeout. Skip a cycle if a
request or cache write is still in progress.

## Cache writes

Store the snapshot at `$XDG_CACHE_HOME/omarchy/stockholm-traffic/departures.json`.
Use `~/.cache` when `XDG_CACHE_HOME` is unset or empty.

- Validate each response with `DepartureResponse` before writing.
- Atomically replace the file on every successful cycle, even when departures
  are unchanged. Store `fetchedAt` as Unix time in milliseconds and `departures`
  as the full SL response array.
- Emit `cacheUpdated` only after the write succeeds. On failure, retain the last
  good snapshot and let the next scheduled cycle retry.

## Popup reads

`BarWidget.qml` reads the cache when the popup opens and reloads it on
`cacheUpdated`. Keep network requests out of the widget. If the first snapshot
is pending, show the loading state.

Start each row with **B** for bus or **M** for metro, followed by the line number.
Use `stopsByArea(snapshot.fetchedAt)` to derive the displayed departures. Preserve
scroll positions by leaving the model untouched when the rows are unchanged.
Show a warning if a refresh fails or the snapshot is older than 45 seconds
when read. Keep available rows visible. Distinguish a failed load from a
successful response with no upcoming buses or metros.
