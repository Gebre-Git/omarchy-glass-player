# Omarchy 4.6 glass regression

On Omarchy 4.6.0-1, Hyprland 0.57.2 (11cbc6c), the installed Stage 8 player
opened with the expected namespace. The guarded Lua include and preset still
existed. Only hyprbars was loaded, the Hyprglass status command returned
`unknown request`, and configerrors was empty. Stage 8 loaded a 0.56 binary
into one session from /tmp. That directory was gone and nothing installed or
loaded the renderer for the new session. No old binary was force-loaded.

Open page.html in a maximized browser, then run:

```sh
omarchy-shell shell summon io.github.gebre-git.glass-player '{}'
hyprctl layers -j | jq '.. | objects | .namespace? // empty'
hyprctl plugin list
hyprctl hyprglass status
hyprctl configerrors
```

The [before capture](before.png) shows the webpage's sharp glyphs continuing
behind the transport controls on layer `omarchy-glass-player-stage1`.

## After the fix

The installed build reported `0.57-glass-player: active`, version check
`match`, shaders `ready`, windows off, layers on, popups and subsurfaces off.
Hyprglass calls Wayland child popups “popups”. This player is itself a layer.
The patched command returned `ok` for the player's namespace.
Config reload loaded the library from the persistent user path with zero
config errors. A full logout/login remains pending because it ends the user's
active desktop session. After login, rerun the checks above, open Appearance
and confirm the saved Liquidness is available.

Compare these installed-popup captures. Each pair moves the stripe 32 CSS px.
The external text remains crisp, its copy under the card is blurred, and the
player title and transport labels remain sharp at both strengths.

| Liquidness | Initial edge | Moved edge |
|---|---|---|
| 0% | [Initial](strength-0-offset-0.png) | [Moved](strength-0-offset-32.png) |
| 50% | [Initial](strength-1-offset-0.png) | [Moved](strength-1-offset-32.png) |

At capture row 382 near the bottom rim, the moved stripe's left edge was at
x=566 at 0% and x=574 at 50% (first grayscale level below 42 in x=480..679).
At row 358 the same edge stayed at x=578 at both strengths. Repeating the
motion increased the blur-pass counter from 2828 to 2832 at 0% and from 2832
to 2836 at 50%.

To repeat, open the fixture with the URL fragment `#motion` for a continuous
sweep. For matched stills remove that fragment and set the stripe offset in
the test page's browser console with
`document.querySelector("#stripes").style.backgroundPositionX = "32px"`
(or `"0px"`). Keep the popup in place and set the runtime strength to
0 or 1 with `hyprctl hyprglass layer-refraction omarchy-glass-player-stage1 VALUE`.
The runtime comparison leaves the saved shell settings alone. Close and reopen
the popup afterward to reapply the saved value.

Appearance showed Transparency 78%, Liquidness 75%, manual neutral color
and Color Intensity 50% after restoring the runtime strength. The Stage 8
widget files were not redeployed. Manifest validation and QML lint with the
installed Omarchy import root passed.
