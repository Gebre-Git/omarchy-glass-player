pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell.Services.Mpris
import qs.Commons

AbstractButton {
  id: root

  required property MprisPlayer player
  required property string operation
  required property color foreground

  readonly property bool primary: operation === "play" || operation === "pause"
  readonly property bool backward: operation === "previous"

  property MprisPlayer pressedPlayer: null
  property string pressedOperation: ""
  property int heldKey: 0

  signal activated(MprisPlayer target, string operation)

  implicitWidth: Style.space(primary ? 54 : 42)
  implicitHeight: implicitWidth
  padding: 0
  hoverEnabled: true
  focusPolicy: Qt.ClickFocus

  Accessible.role: Accessible.Button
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
    radius: width / 2
    border.width: root.activeFocus ? 2 : root.primary && root.enabled ? 1 : 0
    border.color: root.activeFocus ? root.foreground : "#55ffffff"
    color: !root.enabled ? "transparent"
      : (root.pressed || root.heldKey !== 0) ? "#60ffffff"
      : root.hovered || root.activeFocus ? "#42ffffff"
      : root.primary ? "#27ffffff" : "transparent"
  }

  contentItem: Item {
    opacity: root.enabled ? root.primary || root.hovered || root.activeFocus ? 1 : 0.78 : 0.3

    Item {
      id: icon

      anchors.centerIn: parent
      width: Style.space(root.primary ? 21 : 17)
      height: width

      Shape {
        anchors.fill: parent
        visible: root.operation !== "pause"
        antialiasing: true

        ShapePath {
          strokeWidth: -1
          fillColor: root.foreground
          startX: icon.width * (root.backward ? 0.87 : 0.23)
          startY: icon.height * 0.12
          PathLine { x: icon.width * (root.backward ? 0.28 : 0.87); y: icon.height * 0.5 }
          PathLine { x: icon.width * (root.backward ? 0.87 : 0.23); y: icon.height * 0.88 }
        }
      }

      Rectangle {
        visible: !root.primary
        x: root.backward ? icon.width * 0.13 : icon.width * 0.87 - width
        y: icon.height * 0.12
        width: Style.space(2)
        height: icon.height * 0.76
        radius: width / 2
        color: root.foreground
      }

      Repeater {
        model: root.operation === "pause" ? 2 : 0

        Rectangle {
          required property int index
          x: icon.width * (0.22 + index * 0.35)
          y: icon.height * 0.13
          width: icon.width * 0.20
          height: icon.height * 0.74
          radius: Style.space(1)
          color: root.foreground
        }
      }
    }
  }
}
