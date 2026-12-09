# Standalone port verification

The verified starting revision is `9ca55458ba5bac7b1185d5785aaae62f00a0e6ba`. It contains the refined Stage 8 controls and the Omarchy 4.6 renderer repair.

## Clock popup baseline

On Omarchy / Hyprland / Wayland, the music note beside the clock toggles BarWidget.qml. The widget owns the selection and shell settings. PlayerPopup.qml anchors a KeyboardPanel to it. The patched Hyprglass renderer targets the layer namespace `omarchy-glass-player-stage1`. The media sessions themselves come from Quickshell's MPRIS service.

Open the note (or run `omarchy-shell shell summon io.github.gebre-git.glass-player '{}'`), start a disposable MPRIS session and check that Auto shows its title. Press Pause and inspect the receiving session, then close the popup. On the starting revision the installed panel displayed the silent fixture's “Track one” and delivered one Pause to org.mpris.MediaPlayer2.GlassVerification.

The starting revision's `python tests/discovery.py --refinement` failed before its first assertion on this installation of Quickshell 0.3.2. The process logged “Configuration Loaded” but its offscreen IPC returned “Target not found”.
