import QtQuick
import QtQuick.Controls
import QtTest
import Quickshell
import Quickshell.Io

Item {
  id: root
  required property Item surface
  required property var widget
  property Item firstRow
  TestEvent { id: events }

  function findItem(item, name) {
    if (item.objectName === name) return item
    for (const child of item.children) {
      const match = findItem(child, name)
      if (match) return match
    }
    return null
  }

  IpcHandler {
    id: fixture
    target: "discoveryTest"

    function showPopup(open: bool): bool {
      if (open) widget.open()
      else widget.close()
      return widget.opened
    }

    function choose(sessionId: string): bool {
      if (sessionId) {
        const row = root.findItem(root.surface, sessionId)
        if (!row) return false
        row.choose()
        return widget.selection.selectedId === sessionId && !widget.selection.automatic
      }
      root.findItem(root.surface, "autoMode").clicked()
      return widget.selection.automatic
    }

    function transport(): string {
      const result = { session: widget.selection.selectedId, popupOpen: widget.opened }
      for (const action of ["Previous", "PlayPause", "Next"]) {
        const button = root.findItem(root.surface, "transport" + action)
        result[action] = {
          enabled: button.enabled,
          label: button.Accessible.name,
          tooltip: button.ToolTip.text,
          operation: button.operation,
          held: button.pressed || button.heldKey !== 0,
        }
      }
      return JSON.stringify(result)
    }

    function transportInput(action: string, phase: string, keyboard: bool): bool {
      const button = root.findItem(root.surface, "transport" + action)
      if (!button) return false
      if (keyboard) {
        if (phase !== "release") button.forceActiveFocus()
        if (phase === "press") return events.keyPress(Qt.Key_Space, Qt.NoModifier, 0)
        if (phase === "release") return events.keyRelease(Qt.Key_Space, Qt.NoModifier, 0)
        return events.keyClick(Qt.Key_Space, Qt.NoModifier, 0)
      }
      const x = button.width / 2
      const y = button.height / 2
      if (phase === "press") return events.mousePress(button, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      if (phase === "release") return events.mouseRelease(button, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      return events.mouseClick(button, x, y, Qt.LeftButton, Qt.NoModifier, 0)
    }

    function clickControl(name: string): bool {
      const control = root.findItem(root.surface, name)
      return !!control?.visible && events.mouseClick(control, control.width / 2, control.height / 2,
                                                       Qt.LeftButton, Qt.NoModifier, 0)
    }

    function key(name: string): bool {
      const value = ({ tab: Qt.Key_Tab, right: Qt.Key_Right, escape: Qt.Key_Escape })[name]
      return events.keyClick(value, Qt.NoModifier, 0)
    }

    function appearance(): string {
      const view = root.findItem(root.surface, "playerSessions")
      return JSON.stringify({ mode: view.glassColorMode, tint: view.glassColorChoice,
        transparency: view.transparency, intensity: view.colorIntensity,
        liquidnessAvailable: view.liquidnessAvailable })
    }

    function sections(): string {
      const view = root.findItem(root.surface, "playerSessions")
      const volume = root.findItem(root.surface, "playerVolume")
      const rail = root.findItem(root.surface, "nowPlayingProgress")
      const left = root.findItem(root.surface, "nowPlayingElapsed")
      const right = root.findItem(root.surface, "nowPlayingDuration")
      const railY = rail.mapToItem(null, 0, rail.height / 2).y
      return JSON.stringify({
        chooser: view.chooserOpen, settings: view.settingsOpen, open: widget.opened,
        pinned: !widget.selection.automatic, selected: widget.selection.selectedId,
        volumeFocused: volume.focusControl.activeFocus,
        volumeVisible: volume.visible, volumeAdjustable: volume.adjustable,
        duration: right.text, hitHeight: rail.height,
        timesInline: Math.abs(left.mapToItem(null, 0, left.height / 2).y - railY) < 1
          && Math.abs(right.mapToItem(null, 0, right.height / 2).y - railY) < 1
      })
    }

    function volumeState(): string {
      const view = root.findItem(root.surface, "playerVolume")
      const graph = root.findItem(view, "fixtureVolumeGraph")
      return JSON.stringify({
        id: view.player?.dbusName, actual: view.actual, shown: view.shown,
        backend: view.backend, adjustable: view.adjustable, explanation: view.explanation,
        stream: graph.streamAudio.volume, writes: graph.streamAudio.writes,
        master: graph.masterAudio.volume, masterWrites: graph.masterAudio.writes
      })
    }

    function configureVolume(owners: string, parents: string, hasStream: bool): void {
      const view = root.findItem(root.surface, "playerVolume")
      root.findItem(view, "fixtureVolumeGraph").configure(JSON.parse(owners), JSON.parse(parents), hasStream)
    }

    function volumeInput(phase: string, fraction: real): bool {
      const slider = root.findItem(root.surface, "volumeSlider")
      const x = slider.width * fraction
      const y = slider.height / 2
      if (phase === "press") return events.mousePress(slider, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      if (phase === "move") return events.mouseMove(slider, x, y, 0, Qt.LeftButton, Qt.NoModifier)
      if (phase === "release") return events.mouseRelease(slider, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      return events.mouseClick(slider, x, y, Qt.LeftButton, Qt.NoModifier, 0)
    }

    function queueVolumeThenSwitch(sessionId: string): bool {
      fixture.volumeInput("press", 0.2)
      fixture.volumeInput("move", 0.85)
      const view = root.findItem(root.surface, "playerVolume")
      const queued = view.heldPlayer && view.preview !== view.lastWrite
      return fixture.choose(sessionId) && queued
    }

    function seekInput(phase: string, fraction: real): bool {
      const timeline = root.findItem(root.surface, "nowPlayingProgress")
      const rail = root.findItem(timeline, "seekRail")
      const x = rail.x + rail.width * fraction
      // Exercise the hit area above the rail as well as the timeline mapping.
      const y = Math.min(4, timeline.height / 2)
      if (phase === "escape") return events.keyClick(Qt.Key_Escape, Qt.NoModifier, 0)
      if (phase === "press") return events.mousePress(timeline, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      if (phase === "move") return events.mouseMove(timeline, x, y, 0, Qt.LeftButton, Qt.NoModifier)
      if (phase === "release") return events.mouseRelease(timeline, x, y, Qt.LeftButton, Qt.NoModifier, 0)
      return events.mouseClick(timeline, x, y, Qt.LeftButton, Qt.NoModifier, 0)
    }

    function reopenNowPlaying(): string {
      widget.open()
      return fixture.nowPlaying()
    }

    function nowPlaying(): string {
      const view = root.findItem(root.surface, "nowPlaying")
      const title = root.findItem(view, "nowPlayingTitle")
      const banner = root.findItem(view, "nowPlayingArtwork")
      const image = banner.currentImage
      const progress = root.findItem(view, "nowPlayingProgress")
      return JSON.stringify({
        id: view.player?.dbusName ?? "",
        source: view.sourceName,
        title: title.text, titleIsPlainText: title.textFormat === Text.PlainText,
        artist: root.findItem(view, "nowPlayingArtist").text,
        playing: view.player?.isPlaying ?? false,
        elapsed: view.elapsed,
        time: progress.accessibleLabel,
        elapsedLabel: root.findItem(view, "nowPlayingElapsed").text,
        durationLabel: root.findItem(view, "nowPlayingDuration").text,
        progress: progress.visible ? progress.position : null,
        seekAvailable: progress.seekAvailable,
        preview: progress.preview,
        pending: progress.pending,
        shown: progress.shown,
        art: {
          status: image?.status ?? Image.Null,
          ready: banner.ready,
          owner: image?.modelData.player.dbusName ?? "",
          ratio: image && image.paintedHeight > 0 ? image.paintedWidth / image.paintedHeight : null
        }
      })
    }

    function snapshot(): string {
      const chooser = root.findItem(root.surface, "sourceChooser")
      const rows = chooser.contentItem.children[0].children
      const summary = root.findItem(root.surface, "sourceToggle")
      const result = {
        empty: "", players: {}, summary: summary.visible ? summary.text : "",
        popupOpen: widget.opened, automatic: widget.selection.automatic,
        selectedId: widget.selection.selectedId
      }
      for (const row of rows) {
        if (row.objectName === "emptyState" && widget.opened && !widget.selection.selectedId) {
          result.empty = row.text
        } else if (row.objectName.startsWith("org.mpris.MediaPlayer2.")) {
          const details = { selected: row.selected }
          const content = row.children.find(child => child.objectName === "details")
          for (const label of content.children) {
            if (label.objectName) details[label.objectName] = label.text
            if (label.objectName === "trackTitle") {
              details.titleIsPlainText = label.textFormat === Text.PlainText
            }
          }
          if (row.objectName.endsWith(".First")) {
            if (!root.firstRow) root.firstRow = row
            details.sameRow = root.firstRow === row
          }
          result.players[row.objectName] = details
        }
      }
      return JSON.stringify(result)
    }
  }
}
