# omarchy-bus-schedule

Live transit departures and trip planning for the Omarchy bar. The active provider sets the bar label, transport modes, and local time zone.

The plugin uses `curl`. The install commands use `jq` to read the plugin ID from the manifest. No build step is required.

## Install

Run `make install` from the repository root. It links this checkout into
`~/.config/omarchy/plugins/`, reloads plugins, and adds the widget to the right
side of the bar. Existing widget positions are preserved.

Keep the checkout in place. If you move it, rerun `make install` to repair the
broken link. The command leaves existing copies and links to other checkouts alone.

### Standalone copy

To run independently of the checkout, use these commands instead. Use an empty
destination for the first install and recopy after edits.

```sh
plugin_id="$(jq -r '.id' manifest.json)"
plugin_dir="$HOME/.config/omarchy/plugins/$plugin_id"
mkdir -p "$plugin_dir"
cp -r manifest.json core ui i18n "$plugin_dir/"
omarchy-shell shell reloadPlugins
omarchy bar put "$plugin_id" --section right
```

## Departures

- Click the provider label or your favorite in the bar. Click again or outside to close.
- Use the filters to narrow departures by transport mode. The default provider groups commuter trains **J** with metros **M** and lists buses **B** separately.
- Click **Add stop** and type a name. Up to ten matches appear after a 250 ms pause.
- Click a match or use ↑/↓ and Enter. Escape cancels.
- Save up to five stops. Each list shows up to seven departures at once. Scroll for more.
- Click the trash icon to remove a stop. Favorites stay active and don’t count toward the limit.

## Trip Planner

- Search **From** and **To** by stop name. Addresses aren’t supported.
- Select both stops to load trips automatically. Click **Refresh** for new options.
- Read each card as `09:45 → 10:00 (15 mins)` in the provider’s local time. Each leg appears below.
- The right-hand countdown shows when the first vehicle reaches your stop. If the provider omits arrival time, it uses departure time. Live predictions take priority.
- Selections last until the shell restarts. Reopening refreshes results.

## Favorites

- Click ☆ on a departure or **Mark trip as favorite** beside the Upcoming trips heading. Click the same control again to clear it.
- One favorite is shared across modes and monitors. A new choice replaces the old one.
- **Departure** follows the next service matching the stop, destination, transport type, track, and line. Only the next matching row is starred.
  - `T11 T-Centralen → Akalla · 2 mins`
- **Trip** marks every option from A to B, including transfers. B to A is separate. The bar follows the earliest upcoming boarding across all lines.
  - `★ B527 Väsjöbacken → Sollentuna station · 2 mins`
- The bar counts down to the first departure. Filters never hide the **Favorite** section.
- If no match is available, the bar shows a placeholder and keeps your favorite saved.

## Background updates and storage

- One service polls the active provider at startup and every five seconds, even when closed. Stops at the same site share a request. The service also refreshes any starred trip. Disable the plugin to stop polling.
- Opening **Departures** reads the cache. Requests for the same site never overlap. Each departure attempt times out after four seconds.
- Writes are atomic. Failed refreshes keep the last good data. Warnings flag failures and departure snapshots over 45 seconds old.
- Each provider stores its files in `$XDG_CACHE_HOME/omarchy/<cacheName>/`. If `XDG_CACHE_HOME` is unset or empty, the base directory defaults to `~/.cache`. Find `cacheName` in the provider module imported by [core/Api.mjs](core/Api.mjs).
  - `stops.json` — saved stops.
  - `favorite` — one timestamp-free ID prefixed with `departure:` or `trip:`. Older IDs migrate automatically.
  - `departures.json` — departures for the provider’s primary site.
  - `departures-<siteId>.json` — other sites.

## Retries and error logs

Departures, stop searches, and trips retry once after 300 ms if the request fails,
the response cannot be parsed, or there are no usable results. A second valid
empty result shows the usual no-results message. Closing a search or planner
cancels its pending retry.

Run `make logs` to open the active provider’s log folder in your file manager.
This uses `deno` and `xdg-open` and creates the folder if it doesn’t exist yet.

Network errors, missing response bodies, and parsing failures go to
`$XDG_STATE_HOME/omarchy/<cacheName>/logs/errors.log`. The default base directory
is `~/.local/state`. Entries include the time, operation, applicable site IDs,
attempt number, and HTTP status when available. Successful requests and valid
empty results stay out of the log. The log rotates at 64 KiB and keeps one backup.

## Development

- Run `make lint` to check the plugin and tests. On Arch, install `make`, `deno`, and `qt6-declarative`. No Node.js dependencies are needed for linting.
  - `make lint-js` runs `deno lint` on the JavaScript modules in `core/` and `tests/`.
  - `make lint-qml` runs Qt’s `qmllint` against the installed Omarchy shell imports and checks plugin JavaScript for Qt syntax compatibility.

- Run `bash tests/network.sh` to exercise retries, cancellation, cache preservation, and logging with a simulated provider response in headless Quickshell.
- Symlinks share files instantly, but Omarchy’s watcher can miss changes. Run `omarchy-shell shell reloadPlugins`.
- If old behavior persists or clicking the label does nothing, run `make reload` (equivalent to `omarchy restart shell`) to clear cached QML.

## Adapt to another city

- Create `core/<city>/index.mjs` using the [provider contract](core/PROVIDERS.md). See the [mock ferry provider](tests/provider.mjs) for an offline example.
- Map your API’s stop IDs, searches, departures, trips, local time, and transport modes to the shared models. Choose a unique cache name.
- Switch the provider import in `core/Api.mjs`. The UI, polling, caching, and favorites stay shared.
- Run `node tests/provider.mjs` and reload the plugin.
