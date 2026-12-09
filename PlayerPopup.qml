import QtQuick
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Ui
import "." as Plugin
import "GlassColors.js" as Colors

Panel {
  id: root

  required property Item anchorItem
  required property Item hostWidget
  required property string title
  // Quattro can load the widget and popup through different QML URLs.
  // Pass the widget's selection instance across that boundary.
  required property var selection

  property alias savedTransparency: card.savedTransparency
  property alias savedLiquidness: card.savedLiquidness
  property alias glassColorChoice: card.glassColorChoice
  property alias glassColorMode: card.glassColorMode
  property alias savedColorIntensity: card.savedColorIntensity
  signal transparencyCommitted(int value)
  signal glassColorModeChosen(string mode)
  signal glassColorChosen(string choice)
  signal appearanceReset()
  signal colorIntensityCommitted(int value)
  signal liquidnessCommitted(int value)
  readonly property string glassNamespace: "omarchy-glass-player-stage1"
  property bool liquidnessAvailable: false
  property int attemptedLiquidness: -1

  function queueRefraction() {
    if (opened && card.liquidness !== attemptedLiquidness && !refractionProcess.running && !refractionDelay.running)
      refractionDelay.start()
  }

  onOpenedChanged: {
    if (opened) {
      attemptedLiquidness = -1
      queueRefraction()
    } else {
      refractionDelay.stop()
      card.clearAppearancePreview()
    }
  }

  manageIpc: false

  // Keep at most one command in flight. When it completes, use the newest
  // slider value instead of sending every intermediate pointer position.
  Timer {
    id: refractionDelay
    interval: 40
    onTriggered: {
      refractionProcess.requested = card.liquidness
      refractionProcess.command = ["hyprctl", "hyprglass", "layer-refraction",
                                   root.glassNamespace, String(card.liquidness / 50)]
      refractionProcess.running = true
    }
  }

  Process {
    id: refractionProcess
    property int requested: -1
    stdout: StdioCollector { id: reply }
    onExited: function(exitCode) {
      root.liquidnessAvailable = exitCode === 0 && reply.text.trim() === "ok"
      root.attemptedLiquidness = requested
      root.queueRefraction()
    }
  }

  KeyboardPanel {
    id: panel

    WlrLayershell.namespace: root.glassNamespace

    // This Omarchy build parents the key catcher to the card's content holder.
    readonly property BorderSurface glassCard: keys.parent?.parent as BorderSurface

    // Hyprglass traces this fill and composites the blurred, tinted
    // backdrop behind the card's sharp QML content.
    property Binding glassFill: Binding {
      target: panel.glassCard
      property: "color"
      value: {
        const minimumAlpha = 0.08
        const alpha = minimumAlpha + (100 - card.transparency) * 0.004
        const hue = card.glassHue
        const peakChannel = Math.max(hue.r, hue.g, hue.b)
        const amount = Colors.glassTintAmount(card.colorIntensity, peakChannel, minimumAlpha)
        const tint = amount * hue.a / alpha
        return Qt.rgba(hue.r * tint, hue.g * tint, hue.b * tint, alpha)
      }
    }

    property Binding glassRounding: Binding {
      target: panel.glassCard
      property: "radius"
      value: Style.space(22)
    }

    borderSpec: {
      const highlights = ["#b8f4f8ff", "#53e6eeff", "#20becce0"]
      const rim = Border.flat(highlights[0], 1)
      rim.gradient = { colors: highlights, angle: 90, enabled: true }
      return rim
    }

    padding: Style.space(34)
    anchorItem: root.anchorItem
    owner: root.hostWidget
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: card.view.initialFocus
    contentWidth: fittedContentWidth(Style.space(540))
    contentHeight: fittedContentHeight(card.view.implicitHeight)

    PanelKeyCatcher {
      id: keys

      anchors.fill: parent
      Accessible.name: root.title
      onCloseRequested: {
        if (!card.view.closeSettings() && !card.view.dismissChooser()) root.close()
      }
      onTabRequested: function(direction) {
        if (card.view.navigateAppearance(direction)) return
        const hostBar = root.bar as PluginBarApi
        if (hostBar) hostBar.switchPanelFrom(root.hostWidget, direction)
      }

      Plugin.PlayerCard {
        id: card
        anchors.fill: parent
        selection: root.selection
        panelOpen: root.opened
        liquidnessAvailable: root.liquidnessAvailable
        onLiquidnessChanged: root.queueRefraction()
        onAppearanceReset: root.appearanceReset()
        onGlassColorChosen: choice => root.glassColorChosen(choice)
        onGlassColorModeChosen: mode => root.glassColorModeChosen(mode)
        onColorIntensityCommitted: value => root.colorIntensityCommitted(value)
        onTransparencyCommitted: value => root.transparencyCommitted(value)
        onLiquidnessCommitted: value => root.liquidnessCommitted(value)
      }
    }
  }
}
