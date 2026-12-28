# Stockholm Traffic

Click **SL** or the favorite journey in the Omarchy bar to open the popup. Click the label again or anywhere outside the popup to close it.

## Trip Planner

Choose **Trip Planner** and select a stop in each of the **From** and **To** fields. Click a suggestion or use the arrow keys and Enter. The planner automatically sends both stop IDs to SL once both selections are valid. It only searches stops, so addresses are excluded.

Each journey shows departure and arrival in Stockholm time, total duration, and individual legs. The number in parentheses is the trip duration. The right-hand countdown shows minutes until the first vehicle reaches your boarding stop, using departure time if SL omits the pickup arrival. Live times take precedence over scheduled times. Select **Refresh** to request new options. The fields stay in memory when you close the popup. Reopening the planner refreshes the trip without changing saved stops, favorites, or background polling.

## Search stops

Click **Add stop** and type a name. After a 250 ms pause, the widget sends the query to SL’s location lookup service and shows up to ten matches. Scroll to see more than five. Use ↑ and ↓ to highlight a result, then press Enter to add it. Clicking a result also adds it. Escape cancels the search.

Save up to five stops. Use the trash button beside a stop name to remove it. Favorites stay separate and do not count toward the limit. The list is stored in `stops.json` beside the departure cache.

## Favorite departure or trip

Click ☆ on a departure or a Trip Planner card. One favorite is shared across both modes and all monitors. Click ★ to clear it.

Starring any trip marks all options from the chosen origin to the chosen destination. The reverse direction is a separate favorite. The bar and Favorite card follow the earliest upcoming boarding across all lines and transfers, for example `★ B527 Väsjöbacken → Sollentuna station · 2 mins`. The countdown shows whole minutes until the first vehicle departs. The card keeps Stockholm departure and arrival times.

While a trip is starred, the shared service sends its two stop IDs to SL’s planner every five seconds, including with the popup closed. It skips overlapping requests. A failed refresh keeps the last known trip with a warning. A successful refresh without a match shows the unavailable message.

For a favorite departure, the bar shows the line, starting stop, destination, and remaining time (e.g. `T11 T-Centralen → Akalla · 2 mins` for a metro or `B65 Centralen → Hornsberg · 3 mins` for a bus) even with the popup closed. The popup shows the same journey in a separate, non-scrolling **Favorite** section above the stops. Quick filters only affect the stop lists. If the saved route is missing, both surfaces show “favorite route not available at the moment”. Clearing the favorite restores the `SL` bar label.

The extensionless `favorite` file beside `departures.json` holds a single ID. The `departure:` prefix identifies a route by stop, destination, mode, track, and line. The `trip:` prefix identifies the origin and destination site IDs in that order. Neither stores a timestamp. Existing favorite IDs migrate automatically.

## Background updates

While the plugin is enabled, one shared service uses `curl` to fetch each distinct SL site at startup and every 5 seconds, whether the popup is open or closed. Disable the plugin to stop background requests.

The cache directory is `$XDG_CACHE_HOME/omarchy/stockholm-traffic` (normally under `~/.cache`). Centralen, T-Centralen and Stockholm City share the original `departures.json`. Other sites use `departures-<siteId>.json`. Each successful response atomically replaces its own snapshot. Opening the popup reads this file without sending a request. The widget reloads it after each successful write and groups buses (**B**), metros (**M**) and Pendeltåg (**J**) by stop area, excluding cancelled trips. The **Metros** filter includes Pendeltåg. Failed requests leave the previous file intact.

Departure requests time out after 4 seconds and never overlap for the same site. Times reflect the last successful fetch. The popup flags cached times after a failed refresh or when it reads a snapshot older than 45 seconds.

Omarchy loads the QML directly, so there is no build step.

## Adapting to another city

Implement the [provider contract](core/PROVIDERS.md) in a new folder under `core/` and select it in `core/Api.mjs`. The [Stockholm SL adapter](core/stockholm-sl/index.mjs) is the reference. The [mock provider test](tests/provider.mjs) shows a smaller example with ferry services and short station codes.

## Install

From the repository root, link your checkout into Omarchy's plugin directory and add the widget to the right side of the bar.

```sh
mkdir -p ~/.config/omarchy/plugins
ln -sT "$PWD" ~/.config/omarchy/plugins/ohshitnotgood.stockholm-traffic
omarchy-shell shell reloadPlugins
omarchy bar put ohshitnotgood.stockholm-traffic --section right
```

For a standalone installation, replace the `ln` command with the following commands.

```sh
plugin_dir="$HOME/.config/omarchy/plugins/ohshitnotgood.stockholm-traffic"
mkdir -p "$plugin_dir"
cp -r manifest.json core ui i18n "$plugin_dir/"
```

## Reload during development

With a symlinked installation, edit files directly in your checkout. No copying is needed. Omarchy's file watcher can miss changes inside a symlinked directory.

If you installed a standalone copy, repeat the copy commands above after each edit. Omarchy watches the installed files.

If changes don't appear, force Omarchy to reload all plugins without restarting the shell.

```sh
omarchy-shell shell reloadPlugins
```

### The label appears but clicking it does nothing

During development with a symlinked checkout, Omarchy kept running the old QML after the popup was added. Restarting the shell loaded the updated click handler and fixed the popup. If a plugin reload leaves the widget unchanged, restart the entire Omarchy shell.

```sh
omarchy restart shell
```
