# Standalone port verification

The verified starting revision is `9ca55458ba5bac7b1185d5785aaae62f00a0e6ba`. It contains the refined Stage 8 controls and the Omarchy 4.6 renderer repair.

## Clock popup baseline

On Omarchy / Hyprland / Wayland, the music note beside the clock toggles BarWidget.qml. The widget owns the selection and shell settings. PlayerPopup.qml anchors a KeyboardPanel to it. The patched Hyprglass renderer targets the layer namespace `omarchy-glass-player-stage1`. The media sessions themselves come from Quickshell's MPRIS service.

Open the note (or run `omarchy-shell shell summon io.github.gebre-git.glass-player '{}'`), start a disposable MPRIS session and check that Auto shows its title. Press Pause and inspect the receiving session, then close the popup. On the starting revision the installed panel displayed the silent fixture's “Track one” and delivered one Pause to org.mpris.MediaPlayer2.GlassVerification.

The starting revision's `python tests/discovery.py --refinement` failed before its first assertion on this installation of Quickshell 0.3.2. The process logged “Configuration Loaded” but its offscreen IPC returned “Target not found”.

## Window effects

The standalone shell creates an ordinary Wayland/X11 toplevel with application ID `io.github.gebre-git.glass-player`. The installed Hyprglass build's runtime refraction command accepts an explicitly configured **layer namespace**. Its installed preset disables window decoration effects. A toplevel app ID cannot match the popup layer rule. Consequently the standalone card uses a smoked, artwork-tinted Qt surface, reports Liquidness unavailable, and makes no Hyprglass calls. Scoped adjustable window refraction would require a renderer endpoint for this specific toplevel. The Omarchy host still uses the original namespace and command.

## Standalone and plugin checks

On Omarchy 4.6 with Quickshell 0.3.2, both the extracted plugin and the restored original mapped the clock layer. The original installation and shell.json matched their pre-test hashes. On Hyprland the standalone launcher mapped one toplevel with class `io.github.gebre-git.glass-player`. Hyprglass reported layers active and windows disabled.

A separate Sway 1.12 Wayland session ran on a headless output with a private session bus, without an Omarchy shell or a Hyprglass renderer. A real Chromium instance played a one-minute local WAV there. The installed window's source chooser pinned Chromium, Pause changed its reported state to Paused, and a click on the rail moved its reported position to 18.064 seconds while paused. Repeat launch restored focus from another application. Sway counted one window for the player app ID.

For a separate volume check the Sway test used the real PipeWire server, the same card, and a Qt input driver. Chromium ignored a native write and still reported 100%. The card then matched node 45 to Chromium's audio child. The next gesture changed that stream from 100% to 61%, with the master at 70% throughout. The stream was restored to 100%. A separate fixture on the bus reported zero volume. The private-bus suite separately rejected a stream claimed by two sessions.

The suite now loads the widget through the shell's dynamic component boundary and substitutes only the native panel window for the offscreen test. The same Qt input driver exercises both hosts. From the repo run:

```sh
python tests/discovery.py
python tests/discovery.py --standalone
node tests/glass-colors.mjs
```

Both hosts passed the source, transport, artwork, timing, seek, and volume scenarios. Standalone tests also changed the saved color and mode, restarted the app, and checked the restored values and zero media commands. The disposable mpv test on this machine lacked the mpv-mpris module. The installed-window pause/seek result above is from Chromium.

## Garuda compatibility check

Garuda KDE, GNOME and X11 are unverified. Record the output of the following in the desktop session being tested:

```sh
cat /etc/os-release
printf '%s %s\n' "$XDG_CURRENT_DESKTOP" "$XDG_SESSION_TYPE"
qs --version
```

From a clean checkout run `./standalone/install`, move the checkout, and launch **Omarchy Glass Player** from the applications menu. Play a local file in an MPRIS-enabled app, pin it in Sources, pause and seek. Check the player's own position. Open another window, run `"$HOME/.local/bin/omarchy-glass-player"`, and check the original player returns. Set Emerald, close and relaunch, and check Settings. Finally run `"$HOME/.local/bin/omarchy-glass-player" --uninstall`. Report the desktop and display protocol along with the distro and whether the smoked fallback was readable.

The final packaging check installed from a clean clone, moved the clone, validated the installed desktop entry, and launched it with `gio launch` followed by the shortcut command. Hyprland counted one matching window. Uninstall removed the command, desktop entry and runtime; the appearance file's SHA-256 fingerprint stayed the same.

### Quickshell shutdown regression

On December 9, PID 299686 dumped core during the installed player's uninstall check. Its attached log records a completed configuration reload at 18:32:55 and an IPC exit request at 18:34:37 EAT. The first fault frame is Qt 6.12.1's QInputMethod::commit during focus clearing and QQuickItem destruction. The stack does not identify a specific text field.

To reproduce on the original standalone revision, launch a disposable copy of the bundle on Hyprland, modify its shell.qml, allow Quickshell to reload, then run `qs kill -p "$bundle"`. This reproduced SIGSEGV. Launch, present and window-manager close, and IPC shutdown without a reload, exited cleanly in comparison runs.

The installed standalone disables QML file watching. Its installer waits for the previous player process to exit before changing installed files. On the fixed build, two file-change/IPC shutdown runs and a file-change/window-manager close all exited with status 0. A live upgrade from the previous release candidate, repeat launch and uninstall passed with the same appearance-file hash.
