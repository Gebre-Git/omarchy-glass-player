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

  required property int savedTransparency
  required property int savedLiquidness
  property int previewTransparency: -1
  readonly property int transparency: previewTransparency < 0 ? savedTransparency : previewTransparency
  signal transparencyCommitted(int value)

  required property string glassColorChoice
  required property string glassColorMode
  signal glassColorModeChosen(string mode)
  signal glassColorChosen(string choice)
  readonly property color targetGlassHue: Colors.effectiveHue(glassColorMode, glassColorChoice,
    sessions.sampledArtworkHue)
  property color glassHue: targetGlassHue
  signal appearanceReset()

  Behavior on glassHue {
    enabled: root.opened && root.glassColorMode === "auto" && root.targetGlassHue.a > 0
    ColorAnimation {
      duration: Style.duration(160)
      easing.type: Easing.OutCubic
    }
  }
  required property int savedColorIntensity
  property int previewColorIntensity: -1
  readonly property int colorIntensity: previewColorIntensity < 0 ? savedColorIntensity : previewColorIntensity
  signal colorIntensityCommitted(int value)

  readonly property string glassNamespace: "omarchy-glass-player-stage1"
  property int previewLiquidness: -1
  readonly property int liquidness: previewLiquidness < 0 ? savedLiquidness : previewLiquidness
  signal liquidnessCommitted(int value)
  property bool liquidnessAvailable: false
  property int attemptedLiquidness: -1

  function queueRefraction() {
    if (opened && liquidness !== attemptedLiquidness && !refractionProcess.running && !refractionDelay.running)
      refractionDelay.start()
  }

  onLiquidnessChanged: queueRefraction()
  onOpenedChanged: {
    if (opened) {
      attemptedLiquidness = -1
      queueRefraction()
    } else {
      refractionDelay.stop()
      clearAppearancePreview()
    }
  }

  function clearAppearancePreview() {
    previewTransparency = -1
    previewLiquidness = -1
    previewColorIntensity = -1
  }

  manageIpc: false

  // Keep at most one command in flight. When it completes, use the newest
  // slider value instead of sending every intermediate pointer position.
  Timer {
    id: refractionDelay
    interval: 40
    onTriggered: {
      refractionProcess.requested = root.liquidness
      refractionProcess.command = ["hyprctl", "hyprglass", "layer-refraction",
                                   root.glassNamespace, String(root.liquidness / 50)]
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
        const alpha = minimumAlpha + (100 - root.transparency) * 0.004
        const hue = root.glassHue
        const peakChannel = Math.max(hue.r, hue.g, hue.b)
        const amount = Colors.glassTintAmount(root.colorIntensity, peakChannel, minimumAlpha)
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
    focusTarget: sessions.initialFocus
    contentWidth: fittedContentWidth(Style.space(540))
    contentHeight: fittedContentHeight(sessions.implicitHeight)

    PanelKeyCatcher {
      id: keys

      anchors.fill: parent
      Accessible.name: root.title
      onCloseRequested: {
        if (!sessions.closeSettings() && !sessions.dismissChooser()) root.close()
      }
      onTabRequested: function(direction) {
        if (sessions.navigateAppearance(direction)) return
        const hostBar = root.bar as PluginBarApi
        if (hostBar) hostBar.switchPanelFrom(root.hostWidget, direction)
      }

      Plugin.PlayerSessions {
        id: sessions

        anchors.fill: parent
        selection: root.selection
        panelOpen: root.opened
        transparency: root.transparency
        liquidness: root.liquidness
        liquidnessAvailable: root.liquidnessAvailable
        glassColorChoice: root.glassColorChoice
        glassColorMode: root.glassColorMode
        onGlassColorModeChosen: mode => root.glassColorModeChosen(mode)
        glassHue: root.glassHue
        colorIntensity: root.colorIntensity
        onColorIntensityPreview: value => root.previewColorIntensity = value
        onColorIntensityCommitted: {
          if (root.opened && root.previewColorIntensity >= 0)
            root.colorIntensityCommitted(root.previewColorIntensity)
          root.previewColorIntensity = -1
        }
        onGlassColorChosen: choice => root.glassColorChosen(choice)
        onLiquidnessPreview: value => root.previewLiquidness = value
        onLiquidnessCommitted: {
          if (root.opened && root.liquidnessAvailable && root.previewLiquidness >= 0)
            root.liquidnessCommitted(root.previewLiquidness)
          root.previewLiquidness = -1
        }
        onTransparencyPreview: value => root.previewTransparency = value
        onTransparencyCommitted: {
          if (root.opened && root.previewTransparency >= 0)
            root.transparencyCommitted(root.previewTransparency)
          root.previewTransparency = -1
        }
        onSettingsOpenChanged: if (!settingsOpen) root.clearAppearancePreview()
        onAppearanceReset: {
          root.clearAppearancePreview()
          root.appearanceReset()
        }
        foreground: "#f5f5f5"
      }
    }
  }
}
