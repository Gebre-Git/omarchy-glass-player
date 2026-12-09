import QtQuick
import "platform" as Host
import QtQuick.Controls
import Quickshell.Io
import Quickshell.Services.Mpris
import "." as Plugin

Column {
  id: root

  required property MprisPlayer player
  required property bool panelOpen
  required property color foreground

  readonly property string nativeService: player?.dbusName ?? ""
  readonly property bool nativeUsable: {
    return !!player?.canControl && !!player.volumeSupported && validVolume(player.volume)
      && !evidence.ignored.has(player)
  }
  readonly property var route: findStream()
  readonly property string backend: nativeUsable ? "mpris" : route.node ? "stream" : ""
  readonly property var stream: backend === "stream" ? route.node : null
  readonly property real actual: {
    if (stream) return stream.audio.volume
    if (!player?.volumeSupported) return NaN
    const reading = evidence.readbacks.get(player)
    return reading && reading.cached === player.volume ? reading.value : player.volume
  }
  readonly property real shown: Number.isFinite(preview) ? preview : actual
  readonly property Item focusControl: control
  readonly property string label: strings.t("volume.label")
  readonly property string explanation: backend === "mpris" ? strings.t("volume.native")
    : backend === "stream" ? strings.t("volume.stream")
    : route.ambiguous ? strings.t("volume.ambiguous") : strings.t("volume.unavailable")
  readonly property bool adjustable: panelOpen && backend !== "" && validVolume(actual)

  property var evidence: ({ ignored: new WeakSet(), readbacks: new WeakMap() })
  property bool writingNative: false
  property MprisPlayer heldPlayer: null
  property string heldBackend: ""
  property var heldStream: null
  property real preview: NaN
  property real lastWrite: NaN
  property real original: NaN
  property var confirmation: null
  property int generation: 0

  objectName: "playerVolume"
  visible: !!player
  spacing: Host.Theme.style.space(2)

  Host.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  Plugin.VolumeGraph {
    id: graph
    active: root.panelOpen && !!root.player && !root.nativeUsable
  }

  function publishEvidence() {
    // The weak collections do not notify bindings when their contents change.
    evidence = { ignored: evidence.ignored, readbacks: evidence.readbacks }
  }

  function validVolume(value: real): bool {
    return Number.isFinite(value) && value >= 0
  }

  function findStream(): var {
    if (!graph.active || !graph.owners || !graph.parents || !graph.owners[nativeService])
      return { node: null, ambiguous: false }

    const owners = Object.entries(graph.owners)
    if (owners.some(entry => !entry[1]) || graph.sessions.some(session => !graph.owners[session.dbusName])
        || graph.streams.some(node => !node.ready || !node.properties["application.process.id"]))
      return { node: null, ambiguous: false }

    const matches = []
    let ambiguous = false
    for (const node of graph.streams) {
      if (!node.isStream || !node.isSink || !node.audio
          || node.properties["media.class"] !== "Stream/Output/Audio") continue

      // Chromium publishes audio from a child process. Accept ancestry only
      // when no other MPRIS session can claim that same playback stream.
      const lineage = new Set()
      let pid = Number(node.properties["application.process.id"])
      while (pid > 1 && !lineage.has(pid)) {
        lineage.add(pid)
        pid = graph.parents[pid]
      }
      const claimants = owners.filter(entry => lineage.has(entry[1]))
      if (!claimants.some(entry => entry[0] === nativeService)) continue
      if (claimants.length === 1) matches.push(node)
      else ambiguous = true
    }
    ambiguous = ambiguous || matches.length > 1
    return { node: !ambiguous && matches.length === 1 ? matches[0] : null, ambiguous }
  }

  function cancelGesture() {
    throttle.stop()
    heldPlayer = null
    heldBackend = ""
    heldStream = null
    if (Number.isFinite(preview)) preview = NaN
  }

  function cancelConfirmation() {
    generation++
    confirmation = null
    confirmDelay.stop()
    probe.running = false
  }

  function resetContext() {
    cancelGesture()
    cancelConfirmation()
  }

  onPlayerChanged: resetContext()
  onBackendChanged: if (heldPlayer) cancelGesture()
  onStreamChanged: if (heldPlayer) cancelGesture()
  onAdjustableChanged: if (!adjustable && heldPlayer) cancelGesture()
  onPanelOpenChanged: if (!panelOpen) cancelGesture()

  Connections {
    target: root.player
    function onVolumeChanged() {
      if (!root.writingNative && root.evidence.readbacks.delete(root.player)) root.publishEvidence()
    }
  }

  function valueAt(x: real): real {
    const fraction = Math.max(0, Math.min(1, (x - rail.x) / Math.max(1, rail.width)))
    return Math.round((control.mirrored ? 1 - fraction : fraction) * 100) / 100
  }

  function stepVolume(delta: real) {
    if (!adjustable || heldPlayer) return
    const current = Math.min(1, actual)
    const level = Math.max(0, Math.min(1, current + delta))
    if (level === current) return
    const x = rail.x + rail.width * (control.mirrored ? 1 - level : level)
    startGesture(x)
    releaseGesture(x)
  }

  function startGesture(x: real) {
    if (!adjustable) return
    cancelConfirmation()
    heldPlayer = player
    heldBackend = backend
    heldStream = stream
    original = actual
    lastWrite = NaN
    updateGesture(x)
  }

  function updateGesture(x: real) {
    if (!heldPlayer) return
    preview = valueAt(x)
    if (!throttle.running) flush()
  }

  function flush() {
    if (!adjustable || !heldPlayer || heldPlayer !== player || heldBackend !== backend
        || heldStream !== stream || !Number.isFinite(preview) || preview === lastWrite) return
    lastWrite = preview
    if (heldBackend === "mpris") {
      writingNative = true
      heldPlayer.volume = preview
      writingNative = false
    } else {
      heldStream.audio.volume = preview
    }
    throttle.restart()
  }

  function releaseGesture(x: real) {
    if (!heldPlayer) return
    preview = valueAt(x)
    flush()
    if (heldPlayer === player && heldBackend === "mpris" && Number.isFinite(lastWrite)) {
      confirmation = { player: player, original: original, requested: lastWrite }
      confirmDelay.restart()
    }
    cancelGesture()
  }

  Timer {
    id: throttle
    interval: 60
    onTriggered: root.flush()
  }

  Timer {
    id: confirmDelay
    interval: 180
    onTriggered: {
      const name = root.nativeService
      if (!root.confirmation || !/^org\.mpris\.MediaPlayer2\.[A-Za-z0-9_.-]+$/.test(name)) return
      if (probe.running) {
        restart()
        return
      }
      probe.ticket = root.generation
      // The native setter changes its local cache before the app replies.
      probe.command = ["busctl", "--user", "--timeout=500ms", "--json=short", "get-property",
                       name, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Volume"]
      probe.running = true
    }
  }

  Process {
    id: probe
    property int ticket: -1
    stdout: StdioCollector { id: reply }
    onExited: function(exitCode) {
      const check = root.confirmation
      if (ticket !== root.generation || !check || check.player !== root.player) return
      root.confirmation = null
      if (exitCode !== 0) return
      try {
        const result = JSON.parse(reply.text)
        if (result.type !== "d" || !root.validVolume(result.data)) return
        root.evidence.readbacks.set(check.player, { cached: check.player.volume, value: result.data })
        if (Math.abs(check.requested - check.original) >= 0.05
            && Math.abs(result.data - check.original) < 0.005) root.evidence.ignored.add(check.player)
        root.publishEvidence()
      } catch (error) {
        // Keep the native reading when the authoritative read is unavailable.
      }
    }
  }

  Text {
    width: parent.width
    color: "#d0d0d0"
    font.family: "sans-serif"
    font.pixelSize: Host.Theme.style.space(12)
    textFormat: Text.PlainText
    text: root.validVolume(root.shown)
      ? strings.t("volume.percent").arg(root.label).arg(Math.round(root.shown * 100))
      : root.label
  }

  Item {
    id: control
    objectName: "volumeSlider"
    readonly property bool mirrored: LayoutMirroring.enabled
    readonly property real fraction: root.validVolume(root.shown) ? Math.min(1, root.shown) : 0

    width: parent.width
    height: Host.Theme.style.space(26)
    activeFocusOnTab: root.adjustable
    Keys.onLeftPressed: root.stepVolume(control.mirrored ? 0.05 : -0.05)
    Keys.onRightPressed: root.stepVolume(control.mirrored ? -0.05 : 0.05)
    Keys.onDownPressed: root.stepVolume(-0.05)
    Keys.onUpPressed: root.stepVolume(0.05)
    Accessible.role: Accessible.Slider
    Accessible.name: root.label
    Accessible.description: root.explanation
    Accessible.onIncreaseAction: root.stepVolume(0.05)
    Accessible.onDecreaseAction: root.stepVolume(-0.05)
    ToolTip.text: root.explanation
    ToolTip.visible: hover.hovered
    ToolTip.delay: 400

    HoverHandler { id: hover }

    Rectangle {
      id: rail
      x: Host.Theme.style.space(6)
      width: Math.max(0, parent.width - x * 2)
      anchors.verticalCenter: parent.verticalCenter
      height: Host.Theme.style.space(3)
      radius: height / 2
      color: "#65b0b0b0"

      Rectangle {
        x: control.mirrored ? parent.width - width : 0
        width: parent.width * control.fraction
        height: parent.height
        radius: height / 2
        color: "#c1c7cd"
        opacity: root.adjustable ? 1 : 0.35
      }
    }

    Rectangle {
      id: thumb
      width: Host.Theme.style.space(control.activeFocus || hover.hovered ? 12 : 9)
      height: width
      radius: width / 2
      x: rail.x + rail.width * (control.mirrored ? 1 - control.fraction : control.fraction) - width / 2
      anchors.verticalCenter: parent.verticalCenter
      color: "#c1c7cd"
      opacity: root.adjustable ? 1 : 0.35
      border.width: control.activeFocus ? 2 : 0
      border.color: "#ffffff"
    }

    MouseArea {
      anchors.fill: parent
      enabled: root.adjustable
      preventStealing: true
      cursorShape: Qt.PointingHandCursor
      onPressed: function(mouse) {
        control.forceActiveFocus()
        root.startGesture(mouse.x)
      }
      onPositionChanged: function(mouse) { root.updateGesture(mouse.x) }
      onReleased: function(mouse) { root.releaseGesture(mouse.x) }
      onCanceled: root.cancelGesture()
    }
  }
}
