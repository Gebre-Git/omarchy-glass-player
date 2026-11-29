# Omarchy Glass Player

Step 1 adds a music-note button and a small, theme-native popup to the Omarchy
Quattro bar. The popup displays “Omarchy Glass Player”. Click the note to open
it, then click it again, press Escape, or click outside to dismiss it.

Media discovery, playback controls, sliders, and liquid-glass styling are
planned for later steps.

## Validate

Run from the repository root. These commands were checked against the installed
Omarchy 4.5.0-3 plugin contract and Qt 6 tools. The temporary `qs` import root
lets standalone `qmllint` resolve the shell modules.

```bash
omarchy plugin validate .
(
  set -eu
  lint_imports=$(mktemp -d)
  trap 'rm -f -- "$lint_imports/qs"; rmdir -- "$lint_imports"' EXIT
  ln -s "${OMARCHY_PATH:-/usr/share/omarchy}/shell" "$lint_imports/qs"
  /usr/lib/qt6/bin/qmllint -W 0 -I "$lint_imports" BarWidget.qml PlayerPopup.qml
)
```

The manifest uses the bar-widget entry point described in the
[Omarchy plugin development guide](https://plugins.omarchy.org/develop.html).

## Install locally

Run from the repository root in a terminal inside your Omarchy desktop session.
The copy and manifest validation were tested in an isolated directory. Rescan,
enable, and desktop verification require access to the running shell.

```bash
plugin_id=io.github.gebre-git.glass-player
plugin_dir="$HOME/.config/omarchy/plugins/$plugin_id"

mkdir -p -- "${plugin_dir%/*}" &&
  mkdir -- "$plugin_dir" &&
  install -m 644 manifest.json BarWidget.qml PlayerPopup.qml "$plugin_dir/" &&
  omarchy plugin validate "$plugin_dir" &&
  omarchy-shell shell rescanPlugins
```

Confirm the plugin appears in the list, then enable it in the first slot
of `centerEnd`. This places it beside the clock and preserves the order of
existing widgets.

```bash
omarchy plugin list --json | jq --arg id "$plugin_id" '.[] | select(.id == $id)'
omarchy plugin enable "$plugin_id" --section centerEnd --index 0
omarchy plugin list --json | jq --arg id "$plugin_id" '.[] | select(.id == $id) | {id, enabled}'
```

To refresh a local copy after editing the source, rerun the `install`,
`validate`, and `rescanPlugins` commands above.

## Verify on the desktop

Hover over the music note next to the clock and check that its tooltip reads
“Omarchy Glass Player”. Click the note and look for the matching title in a
popup anchored to the note. Click the same note again and confirm the popup
closes. Repeat the two clicks. Open it again to check Escape, then reopen it
and click outside to check outside dismissal.

After enabling the widget and exercising the popup, inspect the shell log for
messages about the plugin or its QML files.

```bash
qs log -p "${OMARCHY_PATH:-/usr/share/omarchy}/shell" -t 100
```

## Remove

From the desktop session, disable the widget and remove the local copy. For
an installation made with the commands above, Omarchy moves the installed
folder to a hidden backup.

```bash
omarchy plugin disable io.github.gebre-git.glass-player
omarchy plugin remove io.github.gebre-git.glass-player
```
