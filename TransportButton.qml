pragma ComponentBehavior: Bound

import QtQuick
import "platform" as Host
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell.Services.Mpris
import "." as Plugin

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

  implicitWidth: Host.Theme.style.space(primary ? 94 : 48)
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

  background: Item {
    Plugin.GlassLens {
      anchors.fill: parent
      visible: root.primary
      lit: root.hovered
      held: root.pressed || root.heldKey !== 0
      keyboardFocus: root.activeFocus
    }

    Rectangle {
      anchors.fill: parent
      visible: !root.primary && root.enabled
      radius: width / 2
      border.width: root.activeFocus ? 1 : 0
      border.color: root.foreground
      color: root.pressed || root.heldKey !== 0 ? "#40ffffff"
        : root.hovered || root.activeFocus ? "#25ffffff" : "transparent"
    }
  }

  contentItem: Item {
    opacity: root.enabled ? 1 : 0.3

    Row {
      anchors.centerIn: parent
      spacing: Host.Theme.style.space(root.primary ? 7 : 2)

      Repeater {
        model: root.primary ? root.operation === "pause" ? 0 : 1 : 2

        Shape {
          id: triangle

          width: Host.Theme.style.space(root.primary ? 29 : 15)
          height: Host.Theme.style.space(root.primary ? 34 : 19)
          preferredRendererType: Shape.CurveRenderer
          transform: Scale { origin.x: triangle.width / 2; xScale: root.backward ? -1 : 1 }

          ShapePath {
            strokeWidth: -1
            fillColor: root.foreground
            startX: triangle.width * 0.22
            startY: triangle.height * 0.09
            PathLine { x: triangle.width * 0.88; y: triangle.height * 0.43 }
            PathQuad {
              controlX: triangle.width * 1.02; controlY: triangle.height * 0.5
              x: triangle.width * 0.88; y: triangle.height * 0.57
            }
            PathLine { x: triangle.width * 0.22; y: triangle.height * 0.91 }
            PathQuad {
              controlX: triangle.width * 0.05; controlY: triangle.height
              x: triangle.width * 0.05; y: triangle.height * 0.82
            }
            PathLine { x: triangle.width * 0.05; y: triangle.height * 0.18 }
            PathQuad {
              controlX: triangle.width * 0.05; controlY: 0
              x: triangle.width * 0.22; y: triangle.height * 0.09
            }
          }
        }
      }

      Repeater {
        model: root.operation === "pause" ? 2 : 0

        Rectangle {
          width: Host.Theme.style.space(7)
          height: Host.Theme.style.space(29)
          radius: width / 2
          color: root.foreground
        }
      }
    }
  }
}
