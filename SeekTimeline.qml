import QtQuick
import "platform" as Host
import Quickshell.Io
import Quickshell.Services.Mpris

Item {
  id: root

  required property MprisPlayer player
  required property bool panelOpen
  required property real elapsed
  required property real duration
  required property color foreground
  required property string accessibleLabel

  readonly property bool hasProgress: Number.isFinite(elapsed) && Number.isFinite(duration) && duration > 0
  readonly property bool seekAvailable: panelOpen && hasProgress
                                         && !!player?.canSeek && !!player?.positionSupported
  readonly property var track: player?.uniqueId
  readonly property bool mirrored: LayoutMirroring.enabled
  readonly property real reported: Math.max(0, elapsed + correction)
  readonly property real shown: Number.isFinite(preview) ? preview
    : Number.isFinite(pending) ? pending : reported
  readonly property real remaining: hasProgress ? Math.max(0, Math.floor(duration) - Math.floor(shown)) : NaN
  readonly property real position: hasProgress ? Math.max(0, Math.min(1, shown / duration)) : 0

  property MprisPlayer pressedPlayer: null
  property var pressedTrack
  property real preview: NaN
  property real pending: NaN
  property real correction: 0
  property real beforeSeek: 0
  property double issuedAt: 0
  property int request: 0
  property bool issuingAbsoluteSeek: false

  objectName: "nowPlayingProgress"
  visible: hasProgress
  implicitHeight: seekAvailable ? Host.Theme.style.space(44) : Host.Theme.style.space(12)

  function targetAt(x: real): real {
    const fraction = Math.max(0, Math.min(1, (x - trackBar.x) / Math.max(1, trackBar.width)))
    return (mirrored ? 1 - fraction : fraction) * duration
  }

  function cancelGesture() {
    pressedPlayer = null
    preview = NaN
  }

  function clearPending() {
    pending = NaN
    request++
    confirmDelay.stop()
    confirmationDeadline.stop()
    probe.running = false
  }

  function resetContext() {
    cancelGesture()
    clearPending()
    correction = 0
  }

  onPlayerChanged: resetContext()
  onTrackChanged: resetContext()
  onPanelOpenChanged: if (!panelOpen) resetContext()
  onSeekAvailableChanged: if (!seekAvailable) cancelGesture()

  function startGesture(x: real) {
    if (!seekAvailable) return
    pressedPlayer = player
    pressedTrack = track
    preview = targetAt(x)
  }

  function releaseGesture(x: real) {
    const target = pressedPlayer
    const valid = seekAvailable && target && target === player && pressedTrack === track
    if (!valid) {
      cancelGesture()
      return
    }

    const seconds = targetAt(x)
    clearPending()
    beforeSeek = Math.max(0, target.position + correction)
    issuedAt = Date.now()
    pending = seconds
    cancelGesture()
    if (target.metadata["mpris:trackid"]) {
      // SetPosition targets the track. Quickshell updates its cache during
      // this assignment, so that notification cannot confirm the seek.
      issuingAbsoluteSeek = true
      target.position = seconds
      issuingAbsoluteSeek = false
    } else {
      target.seek(seconds - beforeSeek)
    }
    confirmDelay.restart()
    confirmationDeadline.restart()
  }

  function positionUpdated() {
    if (issuingAbsoluteSeek) return
    if (!Number.isFinite(pending)) {
      correction = 0
      return
    }

    const advance = player?.isPlaying ? (Date.now() - issuedAt) * player.rate / 1000 : 0
    if (Math.abs(elapsed - (beforeSeek + advance)) > 0.75) {
      correction = 0
      clearPending()
    }
  }

  Timer {
    id: confirmDelay
    interval: 750
    onTriggered: {
      const name = root.player?.dbusName ?? ""
      if (!/^org\.mpris\.MediaPlayer2\.[A-Za-z0-9_.-]+$/.test(name)) {
        root.clearPending()
        return
      }
      probe.ticket = root.request
      probe.command = ["busctl", "--user", "--timeout=500ms", "--json=short", "get-property",
                       name, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Position"]
      probe.running = true
    }
  }

  Timer {
    id: confirmationDeadline
    interval: 1500
    onTriggered: root.clearPending()
  }

  Process {
    id: probe
    property int ticket: -1
    stdout: StdioCollector { id: reply }
    onExited: function(exitCode) {
      if (ticket !== root.request) return
      if (exitCode === 0) {
        try {
          const value = JSON.parse(reply.text)
          if (value.type === "x" && Number.isFinite(value.data) && value.data >= 0 && Number.isFinite(root.elapsed)) {
            root.correction = value.data / 1000000 - root.elapsed
          }
        } catch (error) {
          // Keep the native position when the read returns an invalid response.
        }
      }
      root.clearPending()
    }
  }

  Accessible.role: seekAvailable ? Accessible.Slider : Accessible.ProgressBar
  Accessible.name: accessibleLabel

  Rectangle {
    id: trackBar
    objectName: "seekRail"
    anchors.verticalCenter: parent.verticalCenter
    x: root.seekAvailable ? thumb.width / 2 : 0
    width: Math.max(0, parent.width - x * 2)
    height: Host.Theme.style.space(7)
    radius: height / 2
    color: "#66f1f4f9"

    Rectangle {
      x: root.mirrored ? parent.width - width : 0
      width: parent.width * root.position
      height: parent.height
      radius: height / 2
      color: "#c7f5f7fc"
    }
  }

  Rectangle {
    id: thumb
    visible: root.seekAvailable
    width: Host.Theme.style.space(22)
    height: width
    radius: width / 2
    x: trackBar.x + trackBar.width * (root.mirrored ? 1 - root.position : root.position) - width / 2
    anchors.verticalCenter: parent.verticalCenter
    border.width: 1
    border.color: "#aee5edf8"
    gradient: Gradient {
      GradientStop { position: 0; color: pointer.pressed ? "#e28b98a8" : "#e1717d8c" }
      GradientStop { position: 1; color: pointer.pressed ? "#e4363c47" : "#e1232830" }
    }
  }

  MouseArea {
    id: pointer
    anchors.fill: parent
    enabled: root.seekAvailable
    preventStealing: true
    cursorShape: Qt.PointingHandCursor
    onPressed: function(mouse) { root.startGesture(mouse.x) }
    onPositionChanged: function(mouse) {
      if (root.pressedPlayer) root.preview = root.targetAt(mouse.x)
    }
    onReleased: function(mouse) { root.releaseGesture(mouse.x) }
    onCanceled: root.cancelGesture()
  }
}
