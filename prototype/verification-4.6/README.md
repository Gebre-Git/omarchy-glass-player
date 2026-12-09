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
