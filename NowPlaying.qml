import QtQuick
import Quickshell.Services.Mpris
import qs.Commons

Column {
  id: root

  required property MprisPlayer player
  required property string sourceName
  required property color foreground

  objectName: "nowPlaying"
  spacing: Style.space(4)

  Text {
    objectName: "nowPlayingSource"
    width: root.width
    visible: !!root.player
    text: root.sourceName
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Style.fontFamily
    font.pixelSize: Style.fontBaseSize
    elide: Text.ElideRight
  }
}
