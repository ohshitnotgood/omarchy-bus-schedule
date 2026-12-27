# Stockholm Traffic

Click **Stockholm Traffic** in the Omarchy bar to open the popup. Click the label again or anywhere outside the popup to close it.

The popup shows the first five stops from the sample data in `BarWidget.qml`. Departure times are static. The widget makes no network requests. Omarchy loads the QML directly, so there is no build step.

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
cp -r manifest.json BarWidget.qml i18n "$plugin_dir/"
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
