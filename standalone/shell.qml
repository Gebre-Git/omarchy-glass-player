//@ pragma ApplicationId io.github.gebre-git.glass-player
import QtQuick
import Quickshell
import Quickshell.Io
import "." as Player
import "GlassColors.js" as Colors

ShellRoot {
  IpcHandler {
    target: "glassPlayer"
    function show(): bool {
      window.minimized = false
      window.visible = true
      const nativeWindow = card.Window.window
      if (nativeWindow) {
        nativeWindow.raise()
        nativeWindow.requestActivate()
      }
      return true
    }
  }

  FloatingWindow {
    id: window
    title: "Omarchy Glass Player"
    implicitWidth: 608
    implicitHeight: card.implicitHeight + 68
    minimumSize: Qt.size(440, Math.min(implicitHeight, 320))
    color: "#27292d"
    visible: true
    onClosed: Qt.quit()

    Player.PlayerCard {
      id: card
      anchors.fill: parent
      anchors.margins: 34
      selection: Player.PlayerSelection
      panelOpen: window.visible && !window.minimized
      liquidnessAvailable: false
      readonly property var defaults: Colors.appearanceDefaults()
      savedTransparency: defaults.transparency
      savedLiquidness: defaults.liquidness
      savedColorIntensity: defaults.colorIntensity
      glassColorChoice: defaults.glassColor
      glassColorMode: defaults.glassColorMode
      focus: true
      Keys.onEscapePressed: {
        if (!view.closeSettings() && !view.dismissChooser()) Qt.quit()
      }
    }
  }
}
