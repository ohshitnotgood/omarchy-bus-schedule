# Stockholm Traffic

Click **Stockholm Traffic** in the Omarchy bar to open the popup. Click the label again or anywhere outside the popup to close it.

## Background updates

While the plugin is enabled, one shared service uses `curl` to fetch SL site `9091001001001080` at startup and every 30 seconds. While any timetable is open, the interval is 5 seconds. Disable the plugin to stop background requests.

Each successful cycle atomically replaces `$XDG_CACHE_HOME/omarchy/stockholm-traffic/departures.json` (normally under `~/.cache`). Opening the popup reads this file without sending a request. The popup reloads it after each successful write and groups buses (**B**) and metros (**M**) by stop area, excluding cancelled trips. Failed requests leave the previous file intact.

Requests time out after 4 seconds and never overlap. Times reflect the last successful fetch. The popup flags cached times after a failed refresh or when it reads a snapshot older than 45 seconds.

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
cp -r manifest.json BarWidget.qml Service.qml Departures.mjs i18n "$plugin_dir/"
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
