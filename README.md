# Stockholm Traffic

Click **SL** or the favorite journey in the Omarchy bar to open the popup. Click the label again or anywhere outside the popup to close it.

## Search stops

Click **Add stop** and type a name. After a 250 ms pause, the widget sends the query to SL’s location lookup service and shows up to ten matches. Scroll to see more than five. Use ↑ and ↓ to highlight a result, then press Enter to add it. Clicking a result also adds it. Escape cancels the search.

Save up to five stops. Use the trash button beside a stop name to remove it. Favorites stay separate and do not count toward the limit. The list is stored in `stops.json` beside the departure cache.

## Favorite route

Click ☆ to follow the next departure on that route. Selecting another route replaces the previous favorite across all filters and monitors. Click ★ to clear it.

The bar shows the line, destination, and remaining time (e.g. `T11 Akalla · 2 mins` for a metro or `B65 Hornsberg · 3 mins` for a bus) even with the popup closed. The popup shows the same journey in a separate, non-scrolling **Favorite** section above the stops. Quick filters only affect the stop lists. If the saved route is missing, both surfaces show “favorite route not available at the moment”. Clearing the favorite restores the `SL` bar label.

The extensionless `favorite` file beside `departures.json` holds one route ID, or is empty when cleared. The ID includes the departure stop, destination, transport type, track, and line. Only the next matching departure is starred. Older favorites are migrated automatically when loaded.

## Background updates

While the plugin is enabled, one shared service uses `curl` to fetch each distinct SL site at startup and every 5 seconds, whether the popup is open or closed. Disable the plugin to stop background requests.

The cache directory is `$XDG_CACHE_HOME/omarchy/stockholm-traffic` (normally under `~/.cache`). Centralen, T-Centralen and Stockholm City share the original `departures.json`. Other sites use `departures-<siteId>.json`. Each successful response atomically replaces its own snapshot. Opening the popup reads this file without sending a request. The widget reloads it after each successful write and groups buses (**B**), metros (**M**) and Pendeltåg (**J**) by stop area, excluding cancelled trips. The **Metros** filter includes Pendeltåg. Failed requests leave the previous file intact.

Requests time out after 4 seconds and never overlap for the same site. Times reflect the last successful fetch. The popup flags cached times after a failed refresh or when it reads a snapshot older than 45 seconds.

Omarchy loads the QML directly, so there is no build step.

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
cp -r manifest.json BarWidget.qml Service.qml Departures.mjs StopSearch.mjs i18n "$plugin_dir/"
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
