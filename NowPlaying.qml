pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import "." as Plugin

Column {
  id: root

  required property MprisPlayer player
  required property bool active
  required property string sourceName
  required property color foreground

  readonly property bool transportPlaying: player?.isPlaying ?? false
  readonly property bool canPlay: player?.canPlay ?? false
  readonly property bool canPause: player?.canPause ?? false
  readonly property bool canPrevious: player?.canGoPrevious ?? false
  readonly property bool canNext: player?.canGoNext ?? false
  readonly property Item transportFocus: playPause.enabled ? playPause
    : previous.enabled ? previous : next.enabled ? next : null
  readonly property bool canTogglePlayback: transportPlaying ? canPause : canPlay

  readonly property string artworkUrl: active && player ? localArtwork(player.trackArtUrl) : ""
  readonly property string artistName: player ? player.trackArtist.trim() || player.trackAlbumArtist.trim() : ""

  readonly property real duration: player?.lengthSupported && Number.isFinite(player.length) && player.length > 0
    ? player.length : NaN
  property real elapsed: NaN
  property bool waitingForPosition: false
  readonly property bool hasDuration: Number.isFinite(duration)
  readonly property bool hasElapsed: Number.isFinite(elapsed)

  objectName: "nowPlaying"
  spacing: Style.space(4)

  function sendTransport(target: MprisPlayer, operation: string) {
    switch (operation) {
    case "play": target.play(); break
    case "pause": target.pause(); break
    case "previous": target.previous(); break
    case "next": target.next(); break
    }
  }

  function localArtwork(url: string): string {
    if (url.length <= 4096 && url.startsWith("file:///")) return url
    if (url.length <= 4 * 1024 * 1024 && /^data:image\/(?:jpeg|png|webp|gif|avif);base64,/i.test(url)) return url
    return ""
  }

  function refreshPosition() {
    // Quickshell computes the current position whenever its getter is read.
    const position = active && player?.positionSupported && !waitingForPosition ? player.position : NaN
    elapsed = Number.isFinite(position) && position >= 0 ? position : NaN
  }

  function resetPosition() {
    waitingForPosition = false
    refreshPosition()
  }

  onPlayerChanged: resetPosition()
  onActiveChanged: resetPosition()
  Component.onCompleted: refreshPosition()

  Connections {
    target: root.active ? root.player : null

    function onPositionChanged() {
      root.waitingForPosition = false
      root.refreshPosition()
    }
    function onPositionSupportedChanged() { root.refreshPosition() }
    function onPlaybackStateChanged() { root.refreshPosition() }
    function onPostTrackChanged() {
      // Do not display the previous track's position while Quickshell asks
      // for a fresh sample for this track.
      root.waitingForPosition = true
      root.refreshPosition()
    }
  }

  Timer {
    interval: 250
    repeat: true
    running: root.active && !!root.player?.isPlaying && !!root.player.positionSupported
             && !root.waitingForPosition
    onTriggered: root.refreshPosition()
  }

  function formatTime(seconds: real): string {
    const total = Math.floor(seconds)
    const hours = Math.floor(total / 3600)
    const minutes = Math.floor(total / 60) % 60
    const remainder = String(total % 60).padStart(2, "0")
    return hours > 0 ? hours + ":" + String(minutes).padStart(2, "0") + ":" + remainder
                     : minutes + ":" + remainder
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  component TrackText: Text {
    width: root.width
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Style.fontFamily
    font.pixelSize: Style.fontBaseSize
    elide: Text.ElideRight
  }

  Rectangle {
    id: banner

    objectName: "nowPlayingArtwork"
    property Image currentImage: null
    readonly property bool ready: currentImage?.visible ?? false

    width: root.width
    height: Style.space(112)
    visible: !!root.player
    clip: true
    color: Style.selectedFillFor(root.foreground, Commons.Color.accent)

    TrackText {
      anchors.centerIn: parent
      horizontalAlignment: Text.AlignHCenter
      visible: !banner.ready
      text: strings.t("nowPlaying.noArtwork")
    }

    Repeater {
      // Each request belongs to a player and track, even if the new track
      // publishes the same file URL. Old delegates cannot paint new tracks.
      model: root.artworkUrl ? [{
        player: root.player, track: root.player.uniqueId, url: root.artworkUrl
      }] : []

      delegate: Image {
        required property var modelData

        anchors.fill: parent
        source: modelData.url
        visible: status === Image.Ready && !!root.player && modelData.player === root.player
                 && modelData.track === root.player.uniqueId && modelData.url === root.artworkUrl
        asynchronous: true
        retainWhileLoading: false
        cache: false
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(width * 2, height * 2)
      }

      onItemAdded: function(index, item) { banner.currentImage = item as Image }
      onItemRemoved: function(index, item) {
        if (banner.currentImage === item) banner.currentImage = null
      }
    }
  }

  TrackText {
    objectName: "nowPlayingTitle"
    text: root.player
      ? root.player.trackTitle.trim() || strings.t("nowPlaying.unknownTitle")
      : strings.t("nowPlaying.noPlayer")
    font.pixelSize: Style.fontBaseSize + Style.space(3)
    font.bold: true
    wrapMode: Text.Wrap
    maximumLineCount: 2
  }

  TrackText {
    objectName: "nowPlayingArtist"
    visible: root.artistName !== ""
    text: root.artistName
  }

  TrackText {
    objectName: "nowPlayingSource"
    visible: !!root.player
    text: root.sourceName
  }

  TrackText {
    objectName: "nowPlayingTime"
    visible: root.hasElapsed || root.hasDuration
    text: {
      if (!root.hasElapsed) return root.hasDuration
        ? strings.t("nowPlaying.durationOnly").arg(root.formatTime(root.duration)) : ""
      if (!root.hasDuration) return root.formatTime(root.elapsed)
      const remaining = Math.max(0, Math.floor(root.duration) - Math.floor(root.elapsed))
      return strings.t("nowPlaying.timeline")
        .arg(root.formatTime(root.elapsed)).arg(root.formatTime(root.duration)).arg(root.formatTime(remaining))
    }
  }

  ProgressBar {
    id: progress

    objectName: "nowPlayingProgress"
    width: root.width
    padding: 0
    visible: root.hasElapsed && root.hasDuration
    to: root.hasDuration ? root.duration : 1
    value: visible ? Math.min(root.elapsed, to) : 0

    background: Rectangle {
      implicitHeight: Style.space(5)
      radius: height / 2
      color: Style.selectedFillFor(root.foreground, Commons.Color.accent)
    }

    contentItem: Item {
      Rectangle {
        x: progress.mirrored ? parent.width - width : 0
        width: parent.width * progress.position
        height: parent.height
        radius: height / 2
        color: Commons.Color.accent
      }
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    spacing: Style.space(6)
    visible: !!root.player
    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true

    Plugin.TransportButton {
      id: previous

      objectName: "transportPrevious"
      player: root.player
      foreground: root.foreground
      enabled: root.active && root.canPrevious
      operation: "previous"
      glyph: "⏮︎"
      text: strings.t("transport.previous")
      onActivated: function(target, operation) { root.sendTransport(target, operation) }
    }

    Plugin.TransportButton {
      id: playPause

      objectName: "transportPlayPause"
      player: root.player
      foreground: root.foreground
      enabled: root.active && root.canTogglePlayback
      operation: root.transportPlaying ? "pause" : "play"
      glyph: root.transportPlaying ? "⏸︎" : "▶︎"
      text: strings.t(root.transportPlaying ? "transport.pause" : "transport.play")
      KeyNavigation.left: previous
      KeyNavigation.right: next
      onActivated: function(target, operation) { root.sendTransport(target, operation) }
    }

    Plugin.TransportButton {
      id: next

      objectName: "transportNext"
      player: root.player
      foreground: root.foreground
      enabled: root.active && root.canNext
      operation: "next"
      glyph: "⏭︎"
      text: strings.t("transport.next")
      onActivated: function(target, operation) { root.sendTransport(target, operation) }
    }
  }
}
