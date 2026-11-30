pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons

Column {
  id: root

  required property MprisPlayer player
  required property bool active
  required property string sourceName
  required property color foreground

  readonly property string artworkUrl: active && player ? localArtwork(player.trackArtUrl) : ""
  readonly property string artistName: player ? player.trackArtist.trim() || player.trackAlbumArtist.trim() : ""

  objectName: "nowPlaying"
  spacing: Style.space(4)

  function localArtwork(url: string): string {
    if (url.length <= 4096 && url.startsWith("file:///")) return url
    if (url.length <= 4 * 1024 * 1024 && /^data:image\/(?:jpeg|png|webp|gif|avif);base64,/i.test(url)) return url
    return ""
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
        visible: status === Image.Ready && modelData.player === root.player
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
}
