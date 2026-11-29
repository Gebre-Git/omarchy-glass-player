import QtQuick
import Quickshell
import Quickshell.Io
import "." as Plugin

ShellRoot {
  id: root

  property Item firstRow

  Plugin.PlayerSessions {
    id: sessions
    title: "Omarchy Glass Player"
    foreground: "white"
    selection: Plugin.PlayerSelection
    width: 540
    height: 440
  }

  IpcHandler {
    target: "discoveryTest"

    function snapshot(): string {
      const rows = sessions.contentItem.children[0].children
      const result = { empty: "", players: {} }
      for (const row of rows) {
        if (row.objectName === "emptyState" && row.visible) {
          result.empty = row.text
        } else if (row.objectName.startsWith("org.mpris.MediaPlayer2.")) {
          const details = {}
          const content = row.children.find(child => child.objectName === "details")
          for (const label of content.children) {
            if (label.objectName) details[label.objectName] = label.text
            if (label.objectName === "trackTitle") {
              details.titleIsPlainText = label.textFormat === Text.PlainText
            }
          }
          if (row.objectName.endsWith(".First")) {
            if (!root.firstRow) root.firstRow = row
            details.sameRow = root.firstRow === row
          }
          result.players[row.objectName] = details
        }
      }
      return JSON.stringify(result)
    }
  }
}
