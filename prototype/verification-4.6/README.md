# Omarchy 4.6 glass regression

## Original diagnosis

On Omarchy 4.6.0-1 and Hyprland 0.57.2 (11cbc6c), the Stage 8 popup opened
on `omarchy-glass-player-stage1` but the session-only 0.56 binary was gone.
Only hyprbars was loaded. Hyprglass status returned `unknown request` and
the compositor reported no config errors. The [persistent 0.57 setup](../README.md#install-on-omarchy-46)
restored layer rendering on config reload. A full logout/login was not tested.

The original run recorded an 8-pixel rim displacement and restored 78%
transparency and 75% Liquidness. Its screenshots contained third-party
artwork and have been replaced. The measurements below belong to a new run.

## Replacement captures

Captured on Omarchy 4.6.0-1, Hyprland 0.57.2 (11cbc6c), with the installed
Stage 8 clock popup and Hyprglass `0.57-glass-player`. The plugin reported
a version match and ready shaders. The display ran at 2240 × 1400 and
125% scale. Transparency stayed at the installed 100%, with Manual Neutral
and 50% Color Intensity. A temporary MPRIS fixture was paused at 3:18 of
3:56 with the [original Orbital Tide cover](cover.svg).

The [baseline](before.png) shows sharp backdrop text through the controls.
For this capture Hyprglass remained loaded with layer rendering temporarily
disabled. This reproduces the visual symptom without recreating the original
missing-library failure.

With layers enabled, text behind the card blurs while the foreground stays
sharp. Each row moves the stripe 32 CSS pixels to the right.

| Runtime strength | Initial edge | Moved edge |
| --- | --- | --- |
| 0 (0% Liquidness) | [Initial](strength-0-offset-0.png) | [Moved](strength-0-offset-32.png) |
| 1 (50% Liquidness) | [Initial](strength-1-offset-0.png) | [Moved](strength-1-offset-32.png) |

In the 987 × 462 captures, the moved edge at row 382 shifts from x=512
to x=521 as strength increases. At row 358 it stays at x=525. For each
row, take the first 8-bit grayscale value below 42 in x=430..679, counting
from zero. The Hyprglass blur-pass counter rose from 3190 to 3216 during
the first pair and from 3220 to 3222 during the second. These are cumulative
compositor readings. Runtime strength was restored to 1.36 (68% Liquidness)
and layers were left enabled. No saved appearance settings changed.

## Repeat the comparison

1. Render the [SVG](cover.svg) locally with `rsvg-convert cover.svg -o /tmp/orbital-tide.png`
   from this directory. Use that PNG as the MPRIS `mpris:artUrl` via a local
   file URI. The capture used the [fixture](../../tests/discovery.py) with
   title “Orbital Tide — Glass Player Sessions” and artist “Signal Study”.
2. Open [the backdrop](page.html) in Chromium filling the workspace. Open
   the clock popup and verify the namespace and renderer state.

   ```sh
   omarchy-shell shell summon io.github.gebre-git.glass-player '{}'
   hyprctl layers -j | jq '.. | objects | .namespace? // empty'
   hyprctl plugin list
   hyprctl hyprglass status
   hyprctl configerrors
   ```

3. For the baseline only, on the project's layer-only preset, run
   `hyprctl eval 'hl.plugin.hyprglass.config({ layers = { enabled = false } })'`.
   Confirm layers are off, capture the popup, then immediately restore them
   with `hyprctl eval 'hl.plugin.hyprglass.config({ layers = { enabled = true } })'`.
4. Keep the popup and crop fixed. Run
   `hyprctl hyprglass layer-refraction omarchy-glass-player-stage1 0`,
   then repeat with `1`. For each strength, set
   `document.querySelector("#stripes").style.backgroundPositionX` to
   `"0px"` and `"32px"` in the page. The capture run automated this change
   every three seconds in a temporary page copy. Check `hyprctl hyprglass stats`
   after each still. Use the URL fragment `#motion` for a continuous sweep.
5. Restore the prior runtime strength or reopen the popup to reapply the
   saved value. Different scaling, placement or transparency can change
   the measured coordinates.
