# Stockholm Traffic

Live SL departures and trip planning for the Omarchy bar. Requires `curl`. No build step.

## Install

- Set the install path from the repository root.

  ```sh
  plugin_dir="$HOME/.config/omarchy/plugins/ohshitnotgood.stockholm-traffic"
  mkdir -p ~/.config/omarchy/plugins
  ```

- **Choose one method** in the same terminal.
  - **Symlink (recommended for development).** Edit your project directly. No copying or rebuilding. Keep the checkout in place.

    ```sh
    ln -sT "$PWD" "$plugin_dir"
    ```

  - **Standalone copy.** Runs independently of your checkout. Recopy after edits.

    ```sh
    mkdir -p "$plugin_dir"
    cp -r manifest.json core ui i18n "$plugin_dir/"
    ```

- Reload plugins and add the widget to the right side of the bar.

  ```sh
  omarchy-shell shell reloadPlugins
  omarchy bar put ohshitnotgood.stockholm-traffic --section right
  ```

## Departures

- Click **SL** or your favorite in the bar. Click again or outside to close.
- Filter buses **B**, metros **M**, and Pendeltåg **J**. **Metros** includes Pendeltåg.
- Click **Add stop** and type a name. Up to ten matches appear after a 250 ms pause.
- Click a match or use ↑/↓ and Enter. Escape cancels.
- Save up to five stops. Each list shows up to seven departures at once. Scroll for more.
- Click the trash icon to remove a stop. Favorites stay active and don’t count toward the limit.

## Trip Planner

- Search **From** and **To** by stop name. Addresses aren’t supported.
- Select both stops to load trips automatically. Click **Refresh** for new options.
- Read each card as `09:45 → 10:00 (15 mins)` in Stockholm time. Each leg appears below.
- The right-hand countdown shows when the first vehicle reaches your stop. If SL omits arrival time, it uses departure time. Live predictions take priority.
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

- One service polls SL at startup and every five seconds, even when closed. It requests each site once per cycle, plus both endpoints of any starred trip. Disable the plugin to stop polling.
- Opening **Departures** reads the cache. Requests for the same site never overlap and time out after four seconds.
- Writes are atomic. Failed refreshes keep the last good data. Warnings flag failures and departure snapshots over 45 seconds old.
- Find local files in `$XDG_CACHE_HOME/omarchy/stockholm-traffic`, normally `~/.cache/omarchy/stockholm-traffic`.
  - `stops.json` — saved stops.
  - `favorite` — one timestamp-free ID prefixed with `departure:` or `trip:`. Older IDs migrate automatically.
  - `departures.json` — shared by Centralen, T-Centralen, and Stockholm City.
  - `departures-<siteId>.json` — other sites.

## Reload after edits

- Symlinks share files instantly, but Omarchy’s watcher can miss changes. Run `omarchy-shell shell reloadPlugins`.
- If old behavior persists or clicking the label does nothing, run `omarchy restart shell` to clear cached QML.

## Adapt to another city

- Create `core/<city>/index.mjs` using the [provider contract](core/PROVIDERS.md). See the [SL adapter](core/stockholm-sl/index.mjs) and [mock ferry provider](tests/provider.mjs).
- Map your API’s stop IDs, searches, departures, trips, local time, and transport modes to the shared models. Choose a unique cache name.
- Switch the provider import in `core/Api.mjs`. The UI, polling, caching, and favorites stay shared.
- Run `node tests/provider.mjs` and reload the plugin.
