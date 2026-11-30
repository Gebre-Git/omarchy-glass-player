import QtQuick
import Quickshell
import Quickshell.Io
import "." as Plugin

ShellRoot {
  id: root

  property Item firstRow

  Plugin.BarWidget {
    id: widget
    Component.onCompleted: open()
  }

  function findItem(item, name) {
    if (item.objectName === name) return item
    for (const child of item.children) {
      const match = findItem(child, name)
      if (match) return match
    }
    return null
  }

  IpcHandler {
    id: fixture
    target: "discoveryTest"

    function showPopup(open: bool): bool {
      if (open) widget.open()
      else widget.close()
      return widget.opened
    }

    function choose(sessionId: string): bool {
      if (sessionId) {
        const row = root.findItem(widget, sessionId)
        if (!row) return false
        row.choose()
        return widget.selection.selectedId === sessionId && !widget.selection.automatic
      }
      root.findItem(widget, "autoMode").clicked()
      return widget.selection.automatic
    }

    function reopenNowPlaying(): string {
      widget.open()
      return fixture.nowPlaying()
    }

    function nowPlaying(): string {
      const view = root.findItem(widget, "nowPlaying")
      const title = root.findItem(view, "nowPlayingTitle")
      const banner = root.findItem(view, "nowPlayingArtwork")
      const image = banner.currentImage
      const progress = root.findItem(view, "nowPlayingProgress")
      return JSON.stringify({
        id: view.player?.dbusName ?? "",
        source: root.findItem(view, "nowPlayingSource").text,
        title: title.text, titleIsPlainText: title.textFormat === Text.PlainText,
        artist: root.findItem(view, "nowPlayingArtist").text,
        playing: view.player?.isPlaying ?? false,
        elapsed: view.elapsed,
        time: root.findItem(view, "nowPlayingTime").text,
        progress: progress.visible ? progress.position : null,
        art: {
          status: image?.status ?? Image.Null,
          ready: banner.ready,
          owner: image?.modelData.player.dbusName ?? "",
          ratio: image && image.paintedHeight > 0 ? image.paintedWidth / image.paintedHeight : null
        }
      })
    }

    function snapshot(): string {
      const sessions = root.findItem(widget, "playerSessions")
      const rows = sessions.contentItem.children[0].children
      const result = {
        empty: "", players: {}, summary: "",
        popupOpen: widget.opened, automatic: widget.selection.automatic,
        selectedId: widget.selection.selectedId
      }
      for (const row of rows) {
        if (row.objectName === "emptyState" && row.visible) {
          result.empty = row.text
        } else if (row.objectName === "selectionSummary" && row.visible) {
          result.summary = row.text
        } else if (row.objectName.startsWith("org.mpris.MediaPlayer2.")) {
          const details = { selected: row.selected }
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
