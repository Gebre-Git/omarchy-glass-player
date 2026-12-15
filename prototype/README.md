# Live glass popup

This probe uses Hyprglass in the compositor to sample the already rendered
desktop behind the actual player popup. Only the
`omarchy-glass-player-stage1` layer is selected. The rounded card uses a
single translucent fill for the contour mask. Hyprglass applies live backdrop
blur, neutral tint, and rim refraction within that contour. The shell draws
the artwork, text, and controls over the glass.

The original zero-blur probe ran on Omarchy 4.5.0-3, Quickshell 0.3.2, and
Hyprland 0.56.2. The native
renderer was built from the Hyprglass
[0.56 source at 7fc3280](https://github.com/hyprnux/hyprglass/tree/7fc328064c63d9fbaaac8d8204eadf85dcdeae19).
It checked its installed ABI match before rendering. The track and elapsed
time continued updating through the test, and Escape still dismissed the
popup.

[Hyprglass licensing and redistribution notice](../docs/licensing.md#third-party-notice-for-hyprglass)

## See the refraction

1. Put a high-contrast floating window partly behind the music-note popup.
   A white diagonal stripe on black is especially easy to see.
2. Open the music-note popup. Start a **Super + left-drag** from an exposed
   part of the window and slide the contrast edge through the rounded rim.
3. Look for the edge to kink inside the rim and move with the window. Compare
   it with the center, where the line stays aligned.

With blur enabled, Hyprglass recorded both blur passes and contour rebuilds
while a light-dark test edge moved behind the popup. At one row near the rim,
temporarily disabling refraction moved the edge by 6 capture pixels. Restoring
refraction brought it back to the same position.

## Install on Omarchy 4.6

Tested with the installed Hyprland 0.57.2 development headers. Install the
[Stage 8 player](../README.md#install-the-omarchy-plugin) if it is not already installed.
From this repository root, build the pinned stable 0.57 source with the
per-namespace runtime patch. Run these steps before loading the native plugin.

```bash
set -e
src=$(mktemp -d)
git clone --single-branch --branch hyprland-0.57 https://github.com/hyprnux/hyprglass "$src"
git -C "$src" checkout --detach 309fffbbbbaac5f1c32791594d4e6e2d73d4ceca
git -C "$src" apply "$PWD/prototype/hyprglass-liquidness-0.57.patch"
make -C "$src" -j2 HYPRGLASS_VERSION=0.57-glass-player
install -Dm755 "$src/hyprglass.so" "$HOME/.local/lib/omarchy-glass-player/hyprglass.so"
install -Dm644 "$src/LICENSE" "$HOME/.local/lib/omarchy-glass-player/LICENSE.hyprglass"
install -Dm644 LICENSE "$HOME/.local/lib/omarchy-glass-player/LICENSE.glass-player"
install -m644 prototype/live-glass.lua "$HOME/.config/hypr/omarchy-glass-player-stage1.lua"
```

In `~/.config/hypr/hyprland.lua`, replace the old guarded player include
(or append this line once on a new install):

```lua
dofile(os.getenv("HOME") .. "/.config/hypr/omarchy-glass-player-stage1.lua") -- omarchy-glass-player-stage1
```

The included file loads the durable library before registering the Stage 8
preset. Window and subsurface glass stay off. The layer whitelist contains
only the player. Run `hyprctl reload`, `hyprctl configerrors`, then
`hyprctl hyprglass status`. Expect an empty error list, active status,
a version match and ready shaders. Reopen the player so it sends its saved
Liquidness. Rebuild against matching headers after a compositor upgrade.

See the [4.6 diagnosis and replacement captures](verification-4.6/README.md).
The [original 0.56 setup](https://github.com/Gebre-Git/omarchy-glass-player/blob/ee45f4a/prototype/README.md)
used a session-only load.

## Appearance verification

On the installed popup with Chromium active, clicking the gear and dragging
Transparency from 92% to 27% produced zero MPRIS Volume writes. The Chromium
volume, PipeWire playback stream, and default output readings stayed the same.
The lower value previewed while the pointer was held. The shell's saved value
changed on release.

After restarting the shell, the slider picked up from 27%. The Right key moved
it to 28%. Tab and Enter could open Appearance from the transport row.
Escape from the slider folded Appearance back into the player, and a second
Escape dismissed the popup. At 100%, the live backdrop still blurred and
the moving test edge still bent at the rim.

To repeat the write check, run this while clicking the gear and dragging
Transparency. No matching method calls should appear:

```bash
dbus-monitor --session "type='method_call',interface='org.freedesktop.DBus.Properties',member='Set',path='/org/mpris/MediaPlayer2',arg0='org.mpris.MediaPlayer2.Player',arg1='Volume'"
```

Compare the player's MPRIS Volume and the PipeWire stream and output volumes
before and after the adjustment. Restart the shell and reopen Appearance to
check the saved percentage.

## Liquidness verification

The pinned build uses per-layer presets at config load. The patch adds a
runtime command for explicitly configured layer namespaces. The popup sends
only its own namespace and a refraction strength from 0 to 2:

```bash
hyprctl hyprglass layer-refraction omarchy-glass-player-stage1 1
```

Hold Transparency fixed. With a diagonal edge crossing the same corner,
compare Liquidness at **0%**, **50%**, and **100%** while dragging. In the live
test at 100% Transparency, the edge moved 0, 9, and 12 capture pixels at
one row near the corner. Hyprglass still recorded blur passes at 0%. The
last value reached settings on release and the same corner rendered after a
shell restart, even after resetting the runtime strength before restarting.
The compositor-wide strength and player and default-output volume readings
stayed the same. The D-Bus monitor recorded zero MPRIS volume writes.

## Roll back the 4.6 renderer

Close the player. Remove only the line ending in
`-- omarchy-glass-player-stage1` from `~/.config/hypr/hyprland.lua`.
Run `hyprctl reload`. If `hyprctl plugin list` still lists the
`0.57-glass-player` build, run:

```bash
hyprctl plugin unload "$HOME/.local/lib/omarchy-glass-player/hyprglass.so"
```

Check `hyprctl configerrors` and the plugin list. The local binary, its two
accompanying license files and the included Lua file can then be removed. The installed Stage 8 QML and saved
appearance values continue to work with the original translucent fallback.
To restore the exact Stage 8 include for use on its old compositor, recover
`prototype/live-glass.lua` and its guarded include from commit `ee45f4a`.
The older `restore.sh` procedure targets the historical Step 7 QML rollback.
