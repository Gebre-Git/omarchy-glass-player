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

## Reproduce locally

Install or refresh the [Omarchy Glass Player](../README.md#install-locally) from
this checkout first. Then run these commands from the repository root on
the matching Hyprland version. This is a session-only native
load. The guarded config include stays inert if Hyprglass is unloaded.

```bash
stage=/tmp/omarchy-glass-stage1
mkdir -p "$stage"
git clone --branch hyprland-0.56 https://github.com/hyprnux/hyprglass "$stage/hyprglass-liquidness"
git -C "$stage/hyprglass-liquidness" checkout --detach 7fc328064c63d9fbaaac8d8204eadf85dcdeae19
git -C "$stage/hyprglass-liquidness" apply "$PWD/prototype/hyprglass-liquidness.patch"
make -C "$stage/hyprglass-liquidness" -j4 HYPRGLASS_VERSION=0.11.0-glass-player

hypr_dir="$HOME/.config/hypr"
install -m644 prototype/live-glass.lua "$hypr_dir/omarchy-glass-player-stage1.lua"
include='if hl.plugin.hyprglass then dofile(os.getenv("HOME") .. "/.config/hypr/omarchy-glass-player-stage1.lua") end -- omarchy-glass-player-stage1'
grep -Fxq "$include" "$hypr_dir/hyprland.lua" || printf '%s\n' "$include" >> "$hypr_dir/hyprland.lua"
# Unload the Stage 3 build first if it is still loaded.
if hyprctl plugin list | grep -q 'Version: 0.11.0$'; then
  hyprctl plugin unload "$stage/hyprglass/hyprglass.so"
fi
hyprctl plugin load "$stage/hyprglass-liquidness/hyprglass.so"
hyprctl reload
hyprctl configerrors
omarchy restart shell
```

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

## Restore

Run from any directory to restore the Step 7 popup, remove the probe's config
include, unload its native renderer, and restart the shell.

```bash
bash ~/Projects/omarchy-glass-player/prototype/restore.sh
```
