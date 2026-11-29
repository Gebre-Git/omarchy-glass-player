# Omarchy Glass Player

Omarchy Glass Player adds a music-note button and a theme-native popup to the
Omarchy Quattro bar. Click the note to open it, then click it again, press
Escape, or click outside to dismiss it.

Phase 1, Step 2 shows one diagnostic row per MPRIS session through Quickshell's
native model. The D-Bus name identifies sessions that share a display name.
Playback and metadata changes update the existing rows while the popup is open.
Source selection, playback controls, sliders, and audio-stream volume fallback
are planned for later steps.

## Validate

Run from the repository root. These commands were checked against the installed
Omarchy 4.5.0-3 plugin contract, Quickshell 0.3.2, and Qt 6 tools. The temporary `qs` import root
lets standalone `qmllint` resolve the shell modules.

```bash
omarchy plugin validate .
(
  set -eu
  lint_imports=$(mktemp -d)
  trap 'unlink "$lint_imports/qs"; rmdir -- "$lint_imports"' EXIT
  ln -s "${OMARCHY_PATH:-/usr/share/omarchy}/shell" "$lint_imports/qs"
  /usr/lib/qt6/bin/qmllint -W 0 -I "$lint_imports" \
    BarWidget.qml PlayerPopup.qml PlayerSessions.qml
)
```

The manifest uses the bar-widget entry point described in the
[Omarchy plugin development guide](https://plugins.omarchy.org/develop.html).

## Install locally

Run from the repository root in a terminal inside your Omarchy desktop session.

```bash
plugin_id=io.github.gebre-git.glass-player
plugin_dir="$HOME/.config/omarchy/plugins/$plugin_id"

mkdir -p -- "${plugin_dir%/*}" &&
  mkdir -- "$plugin_dir" &&
  install -m 644 manifest.json BarWidget.qml PlayerPopup.qml PlayerSessions.qml "$plugin_dir/" &&
  install -D -m 644 i18n/en.json "$plugin_dir/i18n/en.json" &&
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

To refresh your local copy, rerun both `install` commands, `omarchy plugin validate`,
and `omarchy-shell shell rescanPlugins`. If the open popup still shows stale
content after those steps, run `omarchy restart shell`.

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

## Verify discovery

Run the fixture check from the repository root with Quickshell, `dbus-run-session`,
`python-dbus`, and `python-gobject` installed.

```bash
python tests/discovery.py
```

The test launches the production diagnostic list offscreen on a private D-Bus
session. It covers an empty bus, late and pre-existing players, duplicate names,
in-place updates, paused position zero, muted volume zero, and removal back to
the empty state.

On the desktop, start a YouTube playlist in Chromium, a music file in Telegram
Desktop, or a local track in mpv with the `mpv-mpris` plugin. Leave the popup
open while starting or closing a player. Change a track or pause in the player
and watch the same D-Bus row update. With every MPRIS session closed, the popup
shows “No media sessions available”.

“Reported” means that Quickshell received a positive capability flag for the
current session state. “Unsupported” means the action or property is unavailable
for that session. “Unknown” means the API did not establish a value, such as
when the track metadata has no duration. Position shows the latest sample
provided by Quickshell. Player volume is the MPRIS value. The popup issues no
playback or volume commands.

## Remove

From the desktop session, disable the widget and remove the local copy. For
an installation made with the commands above, Omarchy moves the installed
folder to a hidden backup.

```bash
omarchy plugin disable io.github.gebre-git.glass-player
omarchy plugin remove io.github.gebre-git.glass-player
```
