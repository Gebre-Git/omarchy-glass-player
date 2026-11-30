pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs.Commons

Column {
  id: root

  required property MprisPlayer player
  required property string sourceName
  required property color foreground

  readonly property string artistName: player ? player.trackArtist.trim() || player.trackAlbumArtist.trim() : ""

  objectName: "nowPlaying"
  spacing: Style.space(4)

  Translations {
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
