import QtQuick
import QtQuick.Controls

Button {
  id: button
  property color foreground: "white"
  property bool focusable: true
  property bool selected: false
  property bool bordered: false
  property alias fontFamily: button.font.family
  focusPolicy: focusable ? Qt.StrongFocus : Qt.NoFocus
  palette.buttonText: foreground
  palette.button: selected ? "#475567" : "#32383e"
  background: Rectangle {
    color: button.hovered ? "#444d56" : button.palette.button
    radius: 6
    border.width: button.activeFocus || button.bordered ? 1 : 0
    border.color: button.activeFocus ? "white" : "#717981"
  }
}
