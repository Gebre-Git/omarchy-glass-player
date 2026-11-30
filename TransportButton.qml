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

  property MprisPlayer pressedPlayer: null
  property string pressedOperation: ""
  property int heldKey: 0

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

  function arm() {
    if (!enabled || !player) return
    pressedPlayer = player
    pressedOperation = operation
  }

  function cancelActivation() {
    pressedPlayer = null
    pressedOperation = ""
  }

  function finishActivation() {
    const target = pressedPlayer
    const action = pressedOperation
    cancelActivation()
    if (enabled && target && target === player && action === operation) {
      activated(target, action)
    }
  }

  function isActivationKey(key: int): bool {
    return key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter
  }

  // Even if a capability or action comes back before release, this press
  // belonged to the control as it was before the change.
  onPlayerChanged: cancelActivation()
  onOperationChanged: cancelActivation()
  onEnabledChanged: if (!enabled) cancelActivation()
  onActiveFocusChanged: {
    if (!activeFocus) {
      heldKey = 0
      cancelActivation()
    }
  }

  onPressed: if (!heldKey) arm()
  onClicked: if (!heldKey) finishActivation()
  onCanceled: cancelActivation()

  Keys.onPressed: function(event) {
    if (!root.isActivationKey(event.key)) return
    event.accepted = true
    if (event.isAutoRepeat || root.heldKey || root.pressed) return
    root.heldKey = event.key
    root.arm()
  }
  Keys.onReleased: function(event) {
    if (!root.isActivationKey(event.key)) return
    event.accepted = true
    if (event.isAutoRepeat || root.heldKey !== event.key) return
    root.heldKey = 0
    root.finishActivation()
  }

  background: Rectangle {
    radius: Style.cornerRadius
    border.width: root.activeFocus ? 1 : 0
    border.color: Style.focusBorderFor(root.foreground, Commons.Color.accent)
    color: !root.enabled ? "transparent"
      : (root.pressed || root.heldKey !== 0) ? Style.pressedFillFor(root.foreground, Commons.Color.accent)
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
