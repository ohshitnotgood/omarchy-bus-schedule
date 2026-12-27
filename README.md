# Stockholm Traffic

A minimal Omarchy bar widget with a static label and tooltip. It makes no network requests. Omarchy loads the QML directly, so there is no build step.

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

## Edit

Change the widget in `BarWidget.qml` and its text in `i18n/en.json`. If you installed a copy, copy the files again after editing. Run `omarchy-shell shell reloadPlugins` if changes don't appear automatically.
