pragma ComponentBehavior: Bound

import QtQuick
import "platform" as Host
import QtQuick.Effects
import Quickshell.Services.Mpris
import "." as Plugin
import "GlassColors.js" as Colors

Column {
  id: root

  required property MprisPlayer player
  required property bool active
  required property bool sampleArtwork
  required property string sourceName
  required property color foreground
  required property color glassHue
  required property int colorIntensity
  property alias sourceSlot: sourceRow
  property alias settingsSlot: settingsTarget

  readonly property bool transportPlaying: player?.isPlaying ?? false
  readonly property bool canPlay: player?.canPlay ?? false
  readonly property bool canPause: player?.canPause ?? false
  readonly property bool canPrevious: player?.canGoPrevious ?? false
  readonly property bool canNext: player?.canGoNext ?? false
  readonly property Item transportFocus: playPause.enabled ? playPause
    : previous.enabled ? previous : next.enabled ? next : null
  readonly property bool canTogglePlayback: transportPlaying ? canPause : canPlay

  readonly property string artworkUrl: active && player ? localArtwork(player.trackArtUrl) : ""
  // New snapshots invalidate pending samples even if a player reuses its URL.
  readonly property var artworkRequest: artworkUrl && player ? {
    player: player, track: player.uniqueId, url: artworkUrl
  } : null
  readonly property string sampledArtworkHue: Colors.currentArtworkHue(artworkRequest,
    banner.ready ? banner.currentImage.hueResult : null)
  readonly property string artistName: player ? player.trackArtist.trim() || player.trackAlbumArtist.trim() : ""

  readonly property real duration: player?.lengthSupported && Number.isFinite(player.length) && player.length > 0
    ? player.length : NaN
  property real elapsed: NaN
  property bool waitingForPosition: false
  readonly property bool hasDuration: Number.isFinite(duration)
  readonly property bool hasElapsed: Number.isFinite(elapsed)

  objectName: "nowPlaying"
  spacing: Host.Theme.style.space(4)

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
      timeline.positionUpdated()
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

  Host.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  component TrackText: Text {
    width: parent.width
    textFormat: Text.PlainText
    color: root.foreground
    font.family: "sans-serif"
    font.pixelSize: Host.Theme.style.fontBaseSize
    elide: Text.ElideRight
  }

  component CoverImage: Image {
    id: cover

    required property var modelData
    property var hueResult: null

    anchors.fill: parent
    source: modelData.url
    visible: status === Image.Ready && !!root.artworkRequest
      && modelData.player === root.artworkRequest.player
      && modelData.track === root.artworkRequest.track && modelData.url === root.artworkRequest.url
    asynchronous: true
    retainWhileLoading: false
    cache: false
    fillMode: Image.PreserveAspectFit
    sourceSize: Qt.size(width * 2, height * 2)

    Canvas {
      id: sampler

      width: 32
      height: 32
      opacity: 0

      property var grabResult: null
      property bool grabbing: false
      readonly property bool readyToSample: available && root.sampleArtwork
        && cover === banner.currentImage && cover.visible && !cover.hueResult

      onReadyToSampleChanged: if (readyToSample) beginSample()
      onImageLoaded: readSample()

      function beginSample() {
        if (grabbing || grabResult) return
        const request = root.artworkRequest
        grabbing = true
        if (!cover.grabToImage(result => {
          grabbing = false
          if (!readyToSample || request !== root.artworkRequest) return
          grabResult = result
          loadImage(result.url)
          readSample()
        }, Qt.size(width, height))) {
          grabbing = false
        }
      }

      function readSample() {
        if (!grabResult) return
        const url = grabResult.url
        if (readyToSample && isImageLoaded(url)) {
          const pixels = getContext("2d").createImageData(String(url)).data
          cover.hueResult = { request: root.artworkRequest, hue: Colors.artworkHue(pixels) }
        } else if (readyToSample && isImageLoading(url)) {
          return
        }
        unloadImage(url)
        grabResult = null
      }
    }
  }

  Item {
    id: hero

    width: root.width
    height: Host.Theme.style.space(102)

    Item {
      id: sourceRow
      anchors.top: parent.top
      anchors.right: parent.right
      width: Host.Theme.style.space(46)
      height: width
    }

    Rectangle {
      id: banner

      objectName: "nowPlayingArtwork"
      property CoverImage currentImage: null
      readonly property bool ready: currentImage?.visible ?? false

      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: Host.Theme.style.space(102)
      height: width
      radius: Host.Theme.style.space(13)
      visible: !!root.player
      clip: true
      color: {
        const hue = root.glassHue
        const base = Host.Theme.style.selectedFillFor(root.foreground, Host.Theme.accent)
        const tint = 0.44 * root.colorIntensity / 100 * hue.a
        return Qt.tint(base, Qt.rgba(hue.r, hue.g, hue.b, tint))
      }

      Text {
        anchors.centerIn: parent
        visible: !banner.ready
        text: "♪"
        textFormat: Text.PlainText
        color: "#adc0cf"
        font.family: "sans-serif"
        font.pixelSize: Host.Theme.style.space(34)
        Accessible.name: strings.t("nowPlaying.noArtwork")
      }

      Rectangle {
        id: tileMask

        anchors.fill: parent
        radius: banner.radius
        visible: false
        color: "white"
        antialiasing: true
        layer.enabled: true
      }

      ShaderEffectSource {
        anchors.fill: parent
        sourceItem: banner.currentImage
        hideSource: true
        visible: banner.ready
        sourceRect: {
          const image = banner.currentImage
          if (!image) return Qt.rect(0, 0, 0, 0)
          const edge = Math.min(image.paintedWidth, image.paintedHeight)
          return Qt.rect((image.width - edge) / 2, (image.height - edge) / 2, edge, edge)
        }

        // Crop the displayed texture while leaving the original image
        // available to the artwork sampler.
        layer.enabled: visible
        layer.effect: MultiEffect {
          autoPaddingEnabled: false
          maskEnabled: true
          maskSource: tileMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 1
        }
      }

      Repeater {
        model: root.artworkRequest ? [root.artworkRequest] : []
        delegate: CoverImage {}

        onItemAdded: function(index, item) { banner.currentImage = item as CoverImage }
        onItemRemoved: function(index, item) {
          if (banner.currentImage === item) banner.currentImage = null
        }
      }
    }

    Column {
      anchors.verticalCenter: parent.verticalCenter
      anchors.left: banner.visible ? banner.right : hero.left
      anchors.leftMargin: banner.visible ? Host.Theme.style.space(20) : 0
      anchors.right: sourceRow.left
      anchors.rightMargin: Host.Theme.style.space(8)
      spacing: Host.Theme.style.space(4)

      TrackText {
        objectName: "nowPlayingTitle"
        text: root.player
          ? root.player.trackTitle.trim() || strings.t("nowPlaying.unknownTitle")
          : strings.t("nowPlaying.noPlayer")
        font.pixelSize: Host.Theme.style.space(23)
        font.weight: Font.DemiBold
        lineHeightMode: Text.FixedHeight
        lineHeight: Host.Theme.style.space(24)
        wrapMode: Text.Wrap
        maximumLineCount: 2
      }

      TrackText {
        objectName: "nowPlayingArtist"
        visible: root.artistName !== ""
        text: root.artistName
        color: "#d0d0d0"
        font.pixelSize: Host.Theme.style.space(15)
      }
    }
  }

  Item {
    width: root.width
    implicitHeight: timeline.visible ? timeline.implicitHeight : elapsedLabel.implicitHeight
    visible: root.hasElapsed || root.hasDuration

    readonly property int timeWidth: Host.Theme.style.space(63)
    readonly property int gap: Host.Theme.style.space(8)

    TrackText {
      id: elapsedLabel
      objectName: "nowPlayingElapsed"
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: timeline.visible ? parent.timeWidth : parent.width
      horizontalAlignment: timeline.visible ? Text.AlignRight : Text.AlignLeft
      font.pixelSize: Host.Theme.style.space(14)
      font.features: ({ tnum: 1 })
      text: root.hasElapsed
        ? root.formatTime(root.hasDuration ? timeline.shown : root.elapsed)
        : strings.t("nowPlaying.durationOnly").arg(root.formatTime(root.duration))
    }

    TrackText {
      id: durationLabel
      objectName: "nowPlayingDuration"
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: parent.timeWidth
      horizontalAlignment: Text.AlignLeft
      font.pixelSize: Host.Theme.style.space(14)
      font.features: ({ tnum: 1 })
      visible: timeline.hasProgress
      text: root.hasDuration ? root.formatTime(root.duration) : ""
    }

    Plugin.SeekTimeline {
      id: timeline
      anchors.left: elapsedLabel.right
      anchors.right: durationLabel.left
      anchors.leftMargin: parent.gap
      anchors.rightMargin: parent.gap
      anchors.verticalCenter: parent.verticalCenter
      player: root.player
      panelOpen: root.active
      elapsed: root.elapsed
      duration: root.duration
      foreground: root.foreground
      accessibleLabel: hasProgress
        ? strings.t("nowPlaying.timeline").arg(elapsedLabel.text)
          .arg(durationLabel.text).arg(root.formatTime(remaining))
        : elapsedLabel.text
    }
  }

  Item {
    width: root.width
    implicitHeight: Math.max(root.player ? controls.implicitHeight : 0, settingsTarget.height)

    Item {
      id: settingsTarget
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Host.Theme.style.space(44)
      height: width
    }

    Row {
      id: controls
      anchors.centerIn: parent
      spacing: Host.Theme.style.space(16)
      visible: !!root.player
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true

      Plugin.TransportButton {
        id: previous

        anchors.verticalCenter: parent.verticalCenter
        KeyNavigation.right: playPause
        objectName: "transportPrevious"
        player: root.player
        foreground: root.foreground
        enabled: root.active && root.canPrevious
        operation: "previous"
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
        text: strings.t(root.transportPlaying ? "transport.pause" : "transport.play")
        KeyNavigation.left: previous
        KeyNavigation.right: next
        onActivated: function(target, operation) { root.sendTransport(target, operation) }
      }

      Plugin.TransportButton {
        id: next

        anchors.verticalCenter: parent.verticalCenter
        KeyNavigation.left: playPause
        objectName: "transportNext"
        player: root.player
        foreground: root.foreground
        enabled: root.active && root.canNext
        operation: "next"
        text: strings.t("transport.next")
        onActivated: function(target, operation) { root.sendTransport(target, operation) }
      }
    }
  }
}
