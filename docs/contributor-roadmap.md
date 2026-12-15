# Contributor roadmap

Seven proposals for maintainer review. None has been published or assigned. The first two can be completed without a desktop session.

## 1. Add a keyboard reference for both hosts

**Beginner** · `documentation` · `good first issue`

Keyboard instructions are scattered across the README. Add a compact table grouped by control and host, covering Tab, transport activation, volume steps and Escape.

- **Acceptance** — Each row identifies the focused control, key and result. Explain the difference between dismissing a subview and hiding the window. Link to the table from Appearance.
- **Files** — `README.md`, `TransportButton.qml`, `PlayerVolume.qml`, `PlayerPopup.qml`, `standalone/shell.qml`.
- **Dependencies and risks** — No new tools. Check both hosts' handlers so the table promises only supported shortcuts.

## 2. Test percentage normalization at the limits

**Beginner** · `enhancement` · `good first issue`

The color suite checks tint and defaults but does not call `percentage` directly. Add a table of inputs and expected results using the existing Node test harness.

- **Acceptance** — Test negative values, 0, fractional rounding, 100, overflow, NaN, infinity and a numeric string. Verify a distinct fallback for non-finite or non-number input. The color suite passes without production edits.
- **Files** — `tests/glass-colors.mjs`, `GlassColors.js`.
- **Dependencies and risks** — Node.js only. Avoid using the function itself to compute expected values.

## 3. Reveal truncated track and artist names

**Intermediate** · `enhancement`

The title stops at two lines and the artist can be elided. Show the full plain text on hover or keyboard focus when a label is truncated, keeping the card size fixed.

- **Acceptance** — Check both hosts with short, long and missing metadata. Short labels show no hint. Switching tracks clears stale text. The hint does not intercept transport input.
- **Files** — `NowPlaying.qml` (`TrackText`), `tests/TestDriver.qml`.
- **Dependencies and risks** — Use existing Qt controls. Bound long hints to the screen and avoid unnecessary tab stops.

## 4. Make the seek rail keyboard accessible

**Intermediate** · `enhancement` · `accessibility`

The rail exposes an accessible role but handles gestures through a mouse area. Add visible focus, five-second arrow steps and accessible increase/decrease actions through the existing seek logic.

- **Acceptance** — Tab reaches only a seekable rail. Steps clamp to track bounds and respect mirrored direction. Test paused playback, lost capability and source switches. No input reaches a previous player.
- **Files** — `SeekTimeline.qml`, `NowPlaying.qml`, `tests/TestDriver.qml`, `tests/discovery.py`.
- **Dependencies and risks** — Use the private-bus fixtures. Preserve pointer release behavior and guard against duplicate requests during confirmation.

## 5. Preserve keyboard focus when volume becomes unavailable

**Intermediate** · `bug` · `accessibility`

Both offscreen suites log a Qt warning about disabling `activeFocusOnTab` on the focused item during volume scenarios. Isolate the emitting control and move focus to a usable neighbor before removing it from tab navigation.

- **Acceptance** — Focus volume, remove its matched stream and switch to an unsupported source. Verify predictable Tab navigation, no stray volume writes and no focus warning in those scenarios on either host.
- **Files** — `PlayerVolume.qml`, `PlayerSessions.qml`, `tests/VolumeGraph.qml`, `tests/discovery.py`.
- **Dependencies and risks** — Reproduce with the simulated graph first. Avoid stealing focus when the user is elsewhere.

## 6. Offer reduced motion for standalone artwork tint

**Intermediate** · `enhancement` · `accessibility`

The standalone theme returns the requested animation duration unchanged. Provide a persistent standalone preference to apply Auto tint immediately while retaining the current default transition.

- **Acceptance** — With reduced motion enabled, switching between two colorful covers updates hue without interpolation. Restart preserves the choice. Disabling restores the transition. The widget continues to follow shell motion settings.
- **Files** — `standalone/platform/Theme.qml`, `standalone/shell.qml`, `PlayerCard.qml`, `GlassColorPicker.qml`, `i18n/en.json`.
- **Dependencies and risks** — Use existing settings storage. Keep the preference separate from color reset and avoid changing shared timing logic for playback.

## 7. Add a real-time audio frequency visualizer

**Advanced** · `enhancement` · `help wanted`

The volume graph identifies streams for control but supplies no frequency data. Add an optional, default-off spectrum using real samples from the selected playback stream. Match the glass tint and maintain text contrast in both hosts.

- **Requirements** — Review a PipeWire capture and spectrum analysis approach before adding dependencies. Require a unique stream match. Never fall back to a microphone or system mix. Bound sample buffering, analysis rate and repaint frequency. Release capture when hidden, disabled, paused or disconnected.
- **Acceptance** — Low and high test tones peak in different bands. Silence, pause, denied access and ambiguous sources settle to an idle or hidden state without blocking controls. Switching players drops old samples. Compare idle and active CPU use and verify no capture or animation loop remains while inactive.
- **Files** — `VolumeGraph.qml`, `PlayerVolume.qml`, `PlayerCard.qml`, `NowPlaying.qml`, both hosts' settings and `standalone/bundle`.
- **Dependencies and risks** — Real PipeWire playback and a reviewed analysis backend are needed. Check permissions, packaging, privacy, latency and battery use. Keep playback functional without the backend.
