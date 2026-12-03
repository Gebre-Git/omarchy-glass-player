# Stage 1 live glass probe

This probe uses Hyprglass in the compositor to sample the already rendered
desktop behind the actual player popup. Only the
`omarchy-glass-player-stage1` layer is selected. The rounded card uses a
lightly tinted transparent fill for the contour mask. The preset keeps the
center undistorted and sets blur to zero so the rim displacement is visible.

Verified with Omarchy 4.5.0-3, Quickshell 0.3.2, and Hyprland 0.56.2. The native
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

I moved a black-and-white test window 80 logical pixels behind the open popup.
At one sampled row, the shader moved the stripe boundary 6 capture pixels,
then the bent boundary followed the window. At a row below the rim the
boundary was unchanged when the shader was toggled. Hyprglass counted
contour draws and zero blur passes. These were still captures.

## Reproduce locally

Run these from the repository root on the matching Hyprland version with
the Omarchy Glass Player already installed. This is a session-only native
load. The guarded config include stays inert if Hyprglass is unloaded.

```bash
stage=/tmp/omarchy-glass-stage1
mkdir -p "$stage"
git clone --branch hyprland-0.56 https://github.com/hyprnux/hyprglass "$stage/hyprglass"
git -C "$stage/hyprglass" checkout --detach 7fc328064c63d9fbaaac8d8204eadf85dcdeae19
make -C "$stage/hyprglass" -j4

plugin_dir="$HOME/.config/omarchy/plugins/io.github.gebre-git.glass-player"
hypr_dir="$HOME/.config/hypr"
install -m644 PlayerPopup.qml "$plugin_dir/"
install -m644 prototype/live-glass.lua "$hypr_dir/omarchy-glass-player-stage1.lua"
include='if hl.plugin.hyprglass then dofile(os.getenv("HOME") .. "/.config/hypr/omarchy-glass-player-stage1.lua") end -- omarchy-glass-player-stage1'
grep -Fxq "$include" "$hypr_dir/hyprland.lua" || printf '%s\n' "$include" >> "$hypr_dir/hyprland.lua"
hyprctl plugin load "$stage/hyprglass/hyprglass.so"
hyprctl reload
hyprctl configerrors
omarchy restart shell
```

## Restore

Run from any directory to restore the Step 7 popup, remove the probe's config
include, unload its native renderer, and restart the shell.

```bash
bash ~/Projects/omarchy-glass-player/prototype/restore.sh
```
