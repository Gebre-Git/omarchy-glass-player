import QtQuick
import "." as Player

Player.Standalone {
  id: app
  Binding { target: app.playerWindow; property: "implicitHeight"; value: 800 }
  Player.TestDriver {
    id: driver
    parent: app.playerWindow.contentItem
    surface: parent
    widget: QtObject {
      readonly property var selection: driver.findItem(driver.surface, "playerSessions").selection
      readonly property bool opened: app.playerWindow.visible
      function open() { app.playerWindow.visible = true }
      function close() { app.playerWindow.visible = false }
    }
  }
}
