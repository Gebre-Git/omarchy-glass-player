import QtQuick
import QtQuick.Controls
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons

AbstractButton {
  id: root

  required property MprisPlayer player
  required property string operation
  required property string glyph
  required property color foreground

  signal activated(MprisPlayer target, string operation)

  implicitWidth: Style.space(42)
  implicitHeight: Style.space(34)
  padding: 0
  hoverEnabled: true
  focusPolicy: Qt.ClickFocus

  Accessible.name: text
  ToolTip.text: text
  ToolTip.delay: 400
  ToolTip.visible: hovered && enabled

  onClicked: {
    if (enabled && player) activated(player, operation)
  }

  background: Rectangle {
    radius: Style.cornerRadius
    border.width: root.activeFocus ? 1 : 0
    border.color: Style.focusBorderFor(root.foreground, Commons.Color.accent)
    color: !root.enabled ? "transparent"
      : root.pressed ? Style.pressedFillFor(root.foreground, Commons.Color.accent)
      : root.hovered || root.activeFocus ? Style.hoverFillFor(root.foreground, Commons.Color.accent)
      : Style.selectedFillFor(root.foreground, Commons.Color.accent)
  }

  contentItem: Text {
    text: root.glyph
    textFormat: Text.PlainText
    color: root.foreground
    opacity: root.enabled ? 1 : 0.35
    font.family: Style.fontFamily
    font.pixelSize: Style.space(18)
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
  }
}
