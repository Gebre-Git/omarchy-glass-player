# Omarchy Glass Player

One Quickshell player card controls MPRIS media sessions from either a music note beside the Omarchy clock or a standalone Linux window. Both offer source pinning, artwork, transport, seek, player volume and appearance settings.

<p align="center">
  <img src="assets/previews/player-card.svg" alt="Glass player card with artwork, seek bar and playback controls">
</p>

<p align="center">
  <img src="assets/previews/omarchy-desktop.png" alt="Omarchy Glass Player open beneath the desktop clock">
</p>

## Features

**Omarchy clock popup.** Open the player from the music note beside the clock. On supported Hyprland setups with Hyprglass, the popup adds backdrop blur and real-time refraction with adjustable Liquidness.

**Standalone Linux app.** Launch a single-instance window from the applications menu or a custom shortcut. Launching again brings the existing window forward. The window uses tinted glass without compositor refraction.

Both versions share these controls and settings.

- **Media sources.** Follow the most recent MPRIS player to start playback or pin a specific session. If it exits, automatic selection resumes.
- **Now playing.** View cover art, track title, artist or channel, elapsed time and duration. Artwork loads from local files or embedded images without network requests.
- **Playback and seeking.** Play, pause and skip tracks. On seekable tracks, click the timeline or drag to preview a timestamp before releasing to seek.
- **Player volume.** Adjust volume through MPRIS without changing system volume. If native control is unavailable, the player falls back to a uniquely matched PipeWire stream.
- **Appearance.** Adjust transparency and color intensity. Choose a preset, enter a hex color or sample the artwork automatically. Preview changes live, keep settings across launches or reset to defaults.

**Keyboard navigation.** Use Tab and arrow keys to navigate controls, Enter or Space to activate buttons and Escape to dismiss panels.

- [Install the Omarchy plugin](#install-the-omarchy-plugin) for the anchored bar popup.
- [Install the standalone Linux app](#install-the-standalone-linux-app) for an applications-menu entry or keyboard shortcut.

## Install the standalone Linux app

From the repository root, run:

```sh
./standalone/install
"$HOME/.local/bin/omarchy-glass-player"
```

You can also open **Omarchy Glass Player** from the applications menu. In your desktop's custom shortcut settings, enter the absolute path printed by the installer and choose your own key combination. Launching again presents the existing player. Escape closes Settings or Sources first, then hides the window. The window manager's Close action exits the app.

**Requirements.** Use a desktop session with a user D-Bus and Quickshell with its MPRIS and PipeWire modules, Qt 6 Quick Controls, Effects and Shapes, and a Wayland or X11 Qt platform plugin. The launcher and helpers use Bash, `flock`, `busctl` and `ps`. Installation and removal also use Python 3 and standard Unix file utilities. Players need to expose MPRIS. A running PipeWire server enables per-stream volume fallback when the player can be matched uniquely.

**Effects.** Standalone uses a smoked, artwork-tinted surface and keeps Liquidness disabled. The verified Hyprglass configuration targets the clock popup's layer namespace. Optional genuine blur and adjustable refraction for that popup require the matching Hyprland renderer and scoped preset. [Omarchy glass setup](prototype/README.md)

The installation copies its runtime to `$XDG_DATA_HOME/omarchy-glass-player` (normally `~/.local/share/omarchy-glass-player`). You can move or remove the checkout after installation. To uninstall:

```sh
"$HOME/.local/bin/omarchy-glass-player" --uninstall
```

Uninstall preserves `$XDG_CONFIG_HOME/omarchy-glass-player/appearance.ini` (normally under `~/.config`). The clock widget uses its existing Omarchy settings separately.

## Install the Omarchy plugin

### Install from Git

In an Omarchy desktop session, review the repository before installing. Plugins run inside the shell with your user permissions.

```bash
omarchy plugin install https://github.com/Gebre-Git/omarchy-glass-player.git --enable
```

Choose `centerEnd` to place the music note beside the clock. Click the note to open the player. Update a Git installation with `omarchy plugin update io.github.gebre-git.glass-player`.

The plugin uses Quickshell’s MPRIS and PipeWire modules. [Hyprglass](prototype/README.md#install-on-omarchy-46) is optional and installed separately for blur and refraction. The standalone app is also installed separately.

### Manual installation

Use this alternative from the repository root in an Omarchy desktop session. Both methods use the same plugin ID. Back up local changes and remove an existing copy before switching methods.

```bash
plugin_id=io.github.gebre-git.glass-player
plugin_dir="$HOME/.config/omarchy/plugins/$plugin_id"

mkdir -p -- "${plugin_dir%/*}" &&
  mkdir -- "$plugin_dir" &&
  install -m 644 LICENSE manifest.json qmldir BarWidget.qml PlayerPopup.qml GlassPanel.qml \
    PlayerCard.qml PlayerSelection.qml PlayerSessions.qml NowPlaying.qml TransportButton.qml SeekTimeline.qml \
    PlayerVolume.qml VolumeGraph.qml GlassColorPicker.qml GlassColors.js GlassLens.qml "$plugin_dir/" &&
  mkdir -p "$plugin_dir/platform" &&
  install -m 644 platform/* "$plugin_dir/platform/" &&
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

For an existing manual installation, copy `LICENSE` and the listed QML, JavaScript, platform and translation files into the existing plugin directory. Validate the directory, then run `omarchy-shell shell reloadPlugins` to load the updated code. Enabling the widget is only needed on first installation.

## Compatibility

| Environment | Entry point and result |
| --- | --- |
| Omarchy 4.6.0-1, Hyprland 0.57.2, Wayland | Native clock popup opened before and after extraction. Standalone desktop entry launched after checkout relocation. Repeat launch produced one window. Uninstall preserved preferences. |
| Omarchy distro, separate headless Sway 1.12 session, Wayland | Standalone ran with a private bus and no Omarchy shell. Pinned, paused and sought in real Chromium. Repeat launch restored focus. Smoked fallback rendered without Hyprglass. |
| Garuda KDE Plasma, GNOME, X11 | Pending desktop verification. A Garuda Hyprland result should be reported separately from a Garuda KDE result. |

Both tested sessions used Quickshell 0.3.2 (Omarchy build) and Qt 6.12.1. For reproduction steps and the distinction between real PipeWire measurements and fixture results, see the [verification notes](docs/standalone-verification.md).

## Contributors Welcome

Read the [contributor guide](CONTRIBUTING.md) and [license and third-party notices](#license), then browse [open issues](https://github.com/Gebre-Git/omarchy-glass-player/issues), [good first issues](https://github.com/Gebre-Git/omarchy-glass-player/labels/good%20first%20issue), [feature requests](https://github.com/Gebre-Git/omarchy-glass-player/labels/enhancement) and [pull requests](https://github.com/Gebre-Git/omarchy-glass-player/pulls). Please discuss substantial changes in an issue before implementation.

Packaging fixes should install the same shared card through `standalone/bundle`. Include the install, launch and removal commands you tested. For a distro result, include desktop, Wayland/X11, Quickshell version, player, control results and which glass surface rendered. [Garuda test procedure](docs/standalone-verification.md#garuda-compatibility-check)

## Appearance

Open the music note beside the clock and use the gear beside transport to
open **Settings**. Player Volume comes first, followed by Appearance. From
transport, Tab moves to the waveform and then the gear. Space opens the
focused control. Tab from the open gear to volume and use the arrow keys
to adjust it in five-point steps. Escape closes Settings or the source
chooser first, then the popup.

Higher values reveal more of the live backdrop. The slider previews the
change while you drag and saves on release. Keyboard adjustments save as
you make them. If no value has been saved, **90%** uses the Stage 2 look.
With the [Hyprglass layer control installed](prototype/README.md), use
**Liquidness** below Transparency to adjust the rim bend. At 0% the backdrop
still blurs and the edge stays straight. **50%** is the original bend and
100% bends the edge farther. Liquidness previews during a drag and saves on
release, separately from Transparency.

**Glass color** starts in Manual with Neutral selected. Choose Emerald or
enter six RGB hex digits, with an optional leading `#`, and press Enter or
**Apply color**. An invalid entry leaves the current manual color active.

Choose **Auto** to use a hue sampled from the current cover while the popup
is open. Missing, failed, or colorless artwork uses Neutral. The sampler
only uses artwork already loaded for display. It takes a small local
snapshot and discards results from previous tracks. Switching back to
Manual restores the saved swatch or hex. The mode and manual choice save
separately. Loaded Auto hues ease in over a short transition when shell
animations are enabled. Missing artwork falls back to Neutral immediately.

**Color Intensity** starts at **50%**, which matches the Stage 5 tint. Drag to
preview the glass and artwork surround and release to save the strength.
At 0% both Auto and Manual look neutral. Neutral stays neutral at every
setting. Switching modes or swatches keeps the saved intensity.
**Reset Appearance** restores Transparency to 90%, Liquidness to 50%, the
color mode to Manual, the swatch to Neutral, and Color Intensity to 50%.

Compare Neutral and Emerald over a bright page and a dark terminal. The
cover, title, and seek controls should stay sharp and readable. Move a
high-contrast window edge behind the rim to see it bend. Restart the shell
and reopen Appearance to confirm the saved color and slider values.

On the installed popup, Emerald rendered over a bright Chromium page and a
dark Foot terminal and returned after restarting the shell. The sampled
cover pixels matched Neutral, the moving edge still bent with Emerald, and
Transparency and Liquidness kept their saved values. Invalid hex left the
active custom color in place.

With Emerald selected and Transparency fixed at 100%, the live Chromium and
Foot comparisons showed a stronger tint at 50% and 100% than at 0%. The title
and seek thumb stayed readable, sampled cover pixels matched across the
three values, and changing swatches preserved 100% intensity. The 0% preview
matched Neutral while the pointer was held. The saved 100% setting and its
rendered tint returned after a shell restart.

On the installed popup, a controllable MPRIS session supplied the actual
Jazz Noir thumbnail and then a blue cover. The sampled glass pixel changed
from neutral gray to red, then blue. Missing and failed art restored gray,
including after rapid track changes. Sampled cover pixels matched between
Manual and Auto. Switching back to Manual restored saved Emerald. Auto and
the red tint returned after a shell restart. [Just One More Drink — Jazz Noir](https://www.youtube.com/watch?v=7gtIh5dF9Xk)

Run the focused color and reset checks with `node --test tests/glass-colors.mjs`.

### Visual polish verification

The installed popup was compared against Stage 7 at the same scale, with
the same track and diagonal backdrop. The top highlight stayed visible over
the diagonal edge and a busy Chromium page. A long title wrapped to two
lines without moving the seek rail, and a fixture with no duration kept
its elapsed-only display.

The live MPRIS fixture received one seek on release at approximately 1:54,
the Previous, Pause, and Next commands, and the expected pointer and
keyboard volume changes. Pinning and returning to Auto kept the source
chooser label in sync. Reset restored all five appearance defaults and
added zero playback, seek, or volume commands to the fixture log.

### Glass control refinement

A same-scale comparison on the installed desktop used a 150 × 83 Chromium
thumbnail, the same 540 logical px popup width, a 1.25 display scale, and
the same diagonal backdrop. The square tile filled to its corners. Both
timestamps aligned with the 7 px rail, which transmitted the light/dark
edge. The 94 px button showed its top and bottom reflections on the
stationary backdrop. The title and controls remained readable on a busy
Chromium page. Auto tint still sampled the original artwork.

A controllable MPRIS session recorded zero commands when opening Sources,
pinning the session, or opening Settings. Keyboard volume moved the fixture
from 62% to 67%, and a pointer drag finished at 68%. The inline rail sent
one seek on release to 89.411 seconds. Previous, Pause, Next, and Play each
sent one command. Escape closed Settings and then the popup. Reset
Appearance restored the five defaults without adding media commands.

The focused private-bus command is `python tests/discovery.py --refinement`.
On the tested Quickshell build its offscreen IPC target was unavailable, so
the interactions above were verified on the installed popup using the same
MPRIS fixture.

## Now Playing

The view reads the selected session's title, artist or channel, source, and
artwork. Long titles wrap to two lines inside a fixed-height header. The square
tile uses a centered cover crop and rounded corners. The Auto sampler reads the
uncropped artwork. Artwork uses local file URLs or supported inline images,
with a same-size fallback while loading or when unavailable. The plugin makes no
network requests for artwork.

Elapsed time and duration are displayed as `m:ss` or `h:mm:ss`. A known positive
duration and a usable position show elapsed and total time on the rail’s centerline.
With zero or missing duration, the popup displays the elapsed time alone when
available. The counter updates while the open popup follows a playing track.
A pause freezes it, and a seek or reopening reads the current Quickshell
position. [Quickshell MPRIS properties](https://quickshell.org/docs/v0.3.0/types/Quickshell.Services.Mpris/MprisPlayer/)

## Playback controls

The buttons below the timeline are **Previous**, **Play/Pause**, and **Next**.
The center button shows Pause while the source reports Playing and Play while
it reports Paused or Stopped. Use the arrow keys to move between the transport
buttons and Space or Enter to activate one.

The controls target the session shown in Now Playing. Auto follows the latest
observed playback start, and pinning keeps the exact chosen session as the
target. Opening the popup, pinning a source, and selecting Auto only change the
view. A pending press is canceled if its source or action changes before release.

Previous and Next are enabled independently from the player's MPRIS
capabilities. A playlist boundary or the player's own queue support can make
either button unavailable. The player determines how skipping behaves. Play
and Pause depend on the corresponding playback capability.

With `mpv` and `mpv-mpris` installed, start two local tracks in one mpv instance.

```bash
mpv --no-video --script=/usr/lib/mpv-mpris/mpris.so -- track-a.flac track-b.flac
```

Open the music-note popup and select mpv if needed. Activate Next to advance to
track B, then Previous to return to track A. Use the center button to pause and
resume. Leave another player open and check that its playback state stays the
same.

## Seek within a track

With a usable position, a finite positive duration, and MPRIS seek capability,
the timeline has a draggable thumb. Click the rail or drag to preview a
timestamp. Elapsed time follows the pointer until release, when the plugin sends
one seek. The total duration stays fixed to the right of the timeline. Paused playback stays paused. Known-duration
tracks without seeking keep their read-only progress. Missing or zero duration
leaves the elapsed time visible when the player supplies a position.

Changing the session or track, losing seek capability, pressing Escape, or
closing the popup cancels the preview without sending a seek. The plugin uses
an absolute position in seconds when the session exposes a track ID and a
relative seek otherwise. It reconciles the preview with the player's update,
or reads the MPRIS Position once if confirmation is delayed. The preview clears
within 1.5 seconds when a seek goes unconfirmed.

## Player volume

The first slider in Settings reads the volume for the session shown in Now Playing. The
percentage follows adjustments and external changes. You can adjust from
0% through 100%. Higher values reported by a player are preserved until you
adjust the slider.

The popup prefers MPRIS. If that control is unavailable or a readback shows
that the player ignored a meaningful adjustment, the next gesture uses the
player's PipeWire playback stream when exactly one stream belongs to exactly
one session. This match uses D-Bus owner PIDs and PipeWire process IDs, including
a stream-producing child process. Shared or missing matches leave the slider
unavailable, with the reason in its tooltip. The slider never writes to the
default output device.

The first adjustment applies immediately, intermediate writes are coalesced,
and release delivers the final value. A source, backend, or popup change drops
queued writes. One gesture uses one backend. A native readback reports what the
player accepted, including rounded values. Opening the popup and choosing a
source only read volume.

## Player selection

- Auto follows the latest observed playback start, including a newly discovered
  player that's already playing. Tracking continues while the popup is closed.
  The selected player keeps its selection when paused. Changes to track
  metadata, artwork, position, and volume leave the selection alone.
- Open the waveform chooser and click a row to pin that exact D-Bus session. The chooser shows either
  “Auto follows …” or “Pinned …” and marks the chosen row. Click **Auto** to
  return to the choice kept up to date in the background. Selection only changes
  what the plugin follows.
- If the selected player exits, the plugin clears any pin and favors the
  most recently observed playing session. If none are playing it uses the first
  D-Bus name in lexicographic order. When the last session exits the selection
  clears. A returning player starts fresh, even if it reuses the same name.
- At startup, already-playing sessions with no known start order tie-break by
  D-Bus name, with the same name order as the fallback when nothing is playing.
  When Quickshell starts with an empty model, the first 250 ms allow its
  initial asynchronous discovery to settle. Observed playback transitions
  take priority during that window.

## Validate

Run from the repository root. These commands were checked against the installed
Omarchy 4.6.0-1 plugin contract, Quickshell 0.3.2, and Qt 6 tools. The temporary `qs` import root
lets standalone `qmllint` resolve the shell modules.

```bash
omarchy plugin validate .
(
  set -eu
  lint_imports=$(mktemp -d)
  trap 'unlink "$lint_imports/qs"; rmdir -- "$lint_imports"' EXIT
  ln -s "${OMARCHY_PATH:-/usr/share/omarchy}/shell" "$lint_imports/qs"
  /usr/lib/qt6/bin/qmllint -W 0 -I "$lint_imports" \
    "$PWD"/*.qml "$PWD"/platform/*.qml
)
```

To lint the standalone host with its own platform adapter, run:

```bash
(
  set -eu
  runtime=$(mktemp -d)
  trap 'rm -rf -- "$runtime"' EXIT
  standalone/bundle "$runtime"
  /usr/lib/qt6/bin/qmllint -W 0 "$runtime"/*.qml "$runtime"/platform/*.qml
)
```

The manifest uses the bar-widget entry point described in the
[Omarchy plugin development guide](https://plugins.omarchy.org/develop.html).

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

## Verify discovery, selection, and Now Playing

Run the fixture check from the repository root with Quickshell, `dbus-run-session`,
`python-dbus`, and `python-gobject` installed.

```bash
python tests/discovery.py
```

The test launches the production widget, popup logic, and diagnostic list
offscreen on a private D-Bus session, with a stand-in for the popup window.
The fixtures cover discovery and removal, duplicate names, startup ties,
automatic handoff while the popup is closed, pinning, and recovery when
sessions exit. Now Playing fixtures exercise paused source switches, an
in-flight artwork request, missing artwork and duration, zero position,
hour-long tracks, pause/resume, external seeks, and an immediate position read
on reopen. The read-only scenarios record zero playback, seek, or volume
commands. Transport scenarios use Qt mouse and keyboard events on the popup's
actual buttons and check the exact method, recipient, and call count. Seek
fixtures use the actual slider to verify preview, release, absolute and relative
units, rounded or ignored requests, and cancellation. They also check that
seeking sends no playback or volume commands. Volume fixtures drive the actual
slider with D-Bus players and a stand-in PipeWire graph. They check rounded and
ignored writes, ambiguous stream ownership, and cancellation before a queued
write can spill into another session.

On the desktop, start a YouTube playlist in Chromium, a music file in Telegram
Desktop, or a local track in mpv with the `mpv-mpris` plugin. Leave the popup
open while starting or closing a player. Change a track or pause in the player
and watch the same D-Bus row update. With every MPRIS session closed, the popup
shows “No media sessions available”.

On Omarchy 4.5.0-3 with Quickshell 0.3.2, the live popup followed Chromium,
then followed Telegram when Telegram started while the popup was closed.
To repeat that check, play Chromium, close the popup, start music in Telegram,
and reopen it. Click the Chromium row, pause and resume the music in Telegram,
and confirm Chromium remains pinned. Click **Auto** to follow Telegram again.

### Step 4 live desktop observations

| App | Metadata and timing supplied | Popup display |
| --- | --- | --- |
| Chromium | Lofi Girl's three-hour study video, 10803.801 s duration, local thumbnail | Wide artwork, title and channel, progressing clock with total `3:00:03` |
| Telegram Desktop | “Port Antonio” by J. Cole, inline JPEG, paused at 39.883 s with duration 0 | Cover, title and artist, elapsed-only `0:39` |
| mpv with `mpv-mpris` | Local FLAC tagged “Glass Player Local Test” by “Fixture Artist”, paused at 0 s with duration 75 s, no artwork | Fallback banner and `0:00 / 1:15` with `1:15` remaining |

The paused-source switch was verified by pinning the Chromium video, then
clicking the paused Telegram row. The title, cover, source, and timestamp
changed together. This used the real Omarchy popup.

### Step 5 live desktop observations

Verified on Omarchy 4.5.0-3 with Quickshell 0.3.2. The table records the
capabilities for the sessions and queue positions used in this run.

| App | Enabled controls | Actions verified in the popup |
| --- | --- | --- |
| Chromium playing a video playlist | Previous, Play/Pause, Next | Pause stopped playback and Play resumed it. |
| Telegram Desktop playing a music file | Previous and Play/Pause. Next was disabled. | Play resumed the file and Pause paused it. Chromium stayed playing. |
| mpv with `mpv-mpris` and two local tracks | Play/Pause throughout. Next on track A, Previous on track B. | Next advanced from A to B, Previous returned to A, and Pause and Play worked. Telegram remained paused at the same position. |

Manifest validation and QML lint passed. The separate isolated D-Bus suite
passed 81 checks, including exact command counts, disabled controls, and
cancellation on both pointer and keyboard release.

### Step 6 live desktop observations

| App | Preview and player result |
| --- | --- |
| Chromium | On the 4:58 video “Beat It”, the forward preview showed `2:15` and the backward preview showed `0:59`. The running player reported 136.55 s and 60.65 s about 0.9 s after the respective releases. The bus trace recorded one absolute seek per release, both to Chromium. |
| mpv with `mpv-mpris` | The local 3:00 FLAC started paused at `0:00`. A drag to `1:00` landed at 60.247 s, and mpv remained paused. It received no seek while Chromium was being tested. |
| Telegram Desktop | Live verification pending. Telegram exposed no MPRIS media session. Play a music file, reopen the popup, and select Telegram. Check for elapsed-only timing at zero duration, or drag the slider if the track reports a positive duration and supports seeking. |

### Step 7 live desktop observations

The Bluetooth master output was 20% throughout the two-player adjustments.
The tested Chrome and mpv levels were restored afterward.

| Selected player | Backend | Before → after → restored | Other readings during the adjustment |
| --- | --- | --- | --- |
| Chromium test video | PipeWire playback stream after an ignored native write | 100% → 60% → 100% | Native Chromium kept reporting 100%. The other Chromium stream stayed at 100%, mpv at 48%, and master at 20%. |
| mpv with `mpv-mpris` | MPRIS | 48% → 72% → 48% | Both Chromium streams stayed at 100%, and master stayed at 20%. |
| Telegram Desktop | Pending | Telegram was running without an MPRIS media session | Play a music file and select Telegram. Verify its volume, then check for elapsed-only timing at zero duration or try a seek with a positive duration and seek support. |

“Reported” means that Quickshell received a positive capability flag for the
current session state. “Unsupported” means the action or property is unavailable
for that session. “Unknown” means the API did not establish a value, such as
when the track metadata has no duration. Position shows the latest sample
provided by Quickshell. Player volume is the MPRIS value.

## Remove

From the desktop session, disable the widget and remove the local copy.
Omarchy deletes a Git installation, including local changes, and moves a
manual installation to a hidden backup. Back up any edits first. These
commands leave the standalone app and optional Hyprglass setup in place.

```bash
omarchy plugin disable io.github.gebre-git.glass-player
omarchy plugin remove io.github.gebre-git.glass-player
```

## License

Original Omarchy Glass Player code for the widget and standalone app is available under the [MIT License](LICENSE). Third-party material retains its own terms. See the [redistribution notes](docs/licensing.md), including the BSD-3-Clause notice for Hyprglass.
