# Contributing to Omarchy Glass Player

Start with the [open issues](https://github.com/Gebre-Git/omarchy-glass-player/issues) or filter for [good first issues](https://github.com/Gebre-Git/omarchy-glass-player/labels/good%20first%20issue). Search closed issues and open pull requests too. Comment with your approach on an unassigned issue and ask the maintainer to confirm assignment. Discuss substantial changes before coding.

For a [bug or feature request](https://github.com/Gebre-Git/omarchy-glass-player/issues/new/choose), identify the clock popup or standalone window. For bugs, give reproducible steps, versions, player and expected versus actual results. Redact personal details from logs and images. For features, explain the problem, desired behavior and alternatives.

## Run locally

Fork the repository, clone your fork and branch from an up-to-date upstream `main`. Run commands from the checkout root. Quickshell loads QML directly. There is no application compilation step.

- Use Linux, Git, Bash, a desktop session with user D-Bus, an MPRIS player, Quickshell (`qs` with MPRIS and PipeWire), Qt 6 Quick Controls, Effects and Shapes, and `busctl`. A running PipeWire server enables stream volume fallback.
- For [standalone installation](README.md#install-the-standalone-linux-app), add Python 3, `flock`, `ps`, standard Unix utilities and a Qt Wayland or X11 plugin. Run `./standalone/install` after edits and launch `"$HOME/.local/bin/omarchy-glass-player"`. Updating stops the installed instance.
- For the [Omarchy widget](README.md#install-the-omarchy-plugin), use an Omarchy shell session and `jq`. Follow the first-install or update instructions there. The installer steps copy files, so refresh the installed copy after edits. Hyprglass is optional and specific to the popup.

## Find the right component

| Area | Files |
| --- | --- |
| Widget and anchored panel | `manifest.json`, `BarWidget.qml`, `PlayerPopup.qml`, `GlassPanel.qml`, `platform/` |
| Standalone window and packaging | `standalone/shell.qml`, `standalone/platform/`, `standalone/bundle`, `standalone/install` |
| Shared card and sources | `PlayerCard.qml`, `PlayerSessions.qml`, `PlayerSelection.qml` |
| Metadata, controls and routing | `NowPlaying.qml`, `TransportButton.qml`, `SeekTimeline.qml`, `PlayerVolume.qml`, `VolumeGraph.qml` |
| Appearance and strings | `GlassLens.qml`, `GlassColorPicker.qml`, `GlassColors.js`, `i18n/en.json` |

Keep host differences in the adapters. For new shared files, check `qmldir`, both install paths and the staging list in `tests/discovery.py`. Match nearby formatting, use two spaces in QML, camelCase names, typed properties and signals, and translation keys for visible text.

Preserve contrast on bright and dark backgrounds, focus indicators, keyboard navigation and the smoked fallback. Respect theme animation durations. Stop unnecessary work when hidden and discard stale results after track or player changes. Keep controls scoped to the selected player and leave master volume untouched.

## Verify changes

Use Node.js with the built-in test runner, Python 3 with `python-dbus` and `python-gobject`, and `dbus-run-session`. The widget suite also needs Omarchy shell modules under `$OMARCHY_PATH/shell` (default `/usr/share/omarchy/shell`).

```sh
node --test tests/glass-colors.mjs
python tests/discovery.py --standalone
python tests/discovery.py
git diff --check
```

Run both hosts for shared changes. The Python suites use a private bus, offscreen QML and a simulated volume graph. Run the applicable [manifest and Qt 6 qmllint checks](README.md#validate). For window, audio or rendering changes, also check the affected desktop with a real player using the [verification notes](docs/standalone-verification.md). Report any skipped checks.

## Submit a pull request

Use a descriptive branch name and focused commits such as `fix: guard pending artwork when the selected player exits`. Add regression coverage where practical. Review the full diff for unrelated changes, push to your fork and open a pull request against `main`. Link the issue, describe trade-offs, list checks and results, and include before/after screenshots for UI changes.

If you used AI, disclose the tool and what it contributed in the pull request. Review and understand every change, verify sources and reuse permissions, and run the checks yourself. Keep private logs and credentials out of prompts and submissions.
