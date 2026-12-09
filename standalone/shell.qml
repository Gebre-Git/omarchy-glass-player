//@ pragma AppId io.github.gebre-git.glass-player
import QtQuick
import Quickshell
import QtCore
import QtQuick.Controls
import Quickshell.Io
import "." as Player
import "GlassColors.js" as Colors

ShellRoot {
  id: root
  // Packaged QML is updated as a unit. Keep one engine generation until exit.
  Component.onCompleted: Quickshell.watchFiles = false
  readonly property alias playerWindow: window
  readonly property var defaults: Colors.appearanceDefaults()
  Settings {
    id: prefs
    location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/omarchy-glass-player/appearance.ini"
    // Group only persisted preferences in Settings.
    property int transparency: root.defaults.transparency
    property int liquidness: root.defaults.liquidness
    property int colorIntensity: root.defaults.colorIntensity
    property string glassColor: root.defaults.glassColor
    property string glassColorMode: root.defaults.glassColorMode
    function reset() {
      for (const key of Object.keys(root.defaults)) prefs[key] = root.defaults[key]
    }
  }

  IpcHandler {
    target: "glassPlayer"
    function present(): bool {
      window.minimized = false
      window.visible = true
      const nativeWindow = card.Window.window
      if (nativeWindow) {
        nativeWindow.raise()
        nativeWindow.requestActivate()
        if (!nativeWindow.active) presentFallback.restart()
      }
      return true
    }
  }

  // A Wayland shortcut started without an activation token can be denied
  // focus. Remap the same window once if the ordinary request was declined.
  Timer {
    id: presentFallback
    interval: 150
    onTriggered: {
      if (window.visible && !card.Window.window?.active) {
        window.visible = false
        Qt.callLater(() => { window.visible = true })
      }
    }
  }

  FloatingWindow {
    id: window
    title: "Omarchy Glass Player"
    implicitWidth: 608
    implicitHeight: card.implicitHeight + 68
    minimumSize: Qt.size(440, Math.min(implicitHeight, 320))
    // A normal toplevel cannot use the clock popup's layer-refraction endpoint.
    // Keep enough smoke for legibility even without compositor backdrop blur.
    color: {
      const base = Qt.rgba(0.12, 0.13, 0.15, 0.98 - card.transparency * 0.0015)
      const hue = card.glassHue
      const strength = Colors.glassTintAmount(card.colorIntensity, Math.max(hue.r, hue.g, hue.b), 0.08)
      return Qt.tint(base, Qt.alpha(hue, hue.a * strength))
    }
    visible: true
    onClosed: Qt.quit()

    Flickable {
      id: viewport
      anchors.fill: parent
      clip: true
      contentWidth: width
      contentHeight: card.implicitHeight + 68
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentHeight > height
      ScrollBar.vertical: ScrollBar {}

      Player.PlayerCard {
        id: card
        x: 34
        y: 34
        width: viewport.width - 68
        height: implicitHeight
        selection: Player.PlayerSelection
        panelOpen: window.visible && !window.minimized
        liquidnessAvailable: false
        savedTransparency: Colors.percentage(prefs.transparency, root.defaults.transparency)
        savedLiquidness: Colors.percentage(prefs.liquidness, root.defaults.liquidness)
        savedColorIntensity: Colors.percentage(prefs.colorIntensity, root.defaults.colorIntensity)
        glassColorChoice: Colors.savedChoice(prefs.glassColor)
        glassColorMode: Colors.savedMode(prefs.glassColorMode)
        onTransparencyCommitted: value => prefs.transparency = value
        onLiquidnessCommitted: value => prefs.liquidness = value
        onColorIntensityCommitted: value => prefs.colorIntensity = value
        onGlassColorChosen: choice => prefs.glassColor = Colors.savedChoice(choice)
        onGlassColorModeChosen: mode => prefs.glassColorMode = Colors.savedMode(mode)
        onAppearanceReset: prefs.reset()
        focus: true
        Keys.onEscapePressed: {
          if (!view.closeSettings() && !view.dismissChooser()) window.visible = false
        }
      }
    }
  }
}
