import QtQuick
import "platform" as Host
import "." as Plugin
import "GlassColors.js" as Colors

Item {
  id: root
  required property var selection
  required property bool panelOpen
  required property bool liquidnessAvailable
  property alias view: sessions
  implicitHeight: sessions.implicitHeight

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
    enabled: root.panelOpen && root.glassColorMode === "auto" && root.targetGlassHue.a > 0
    ColorAnimation {
      duration: Host.Theme.style.duration(160)
      easing.type: Easing.OutCubic
    }
  }
  required property int savedColorIntensity
  property int previewColorIntensity: -1
  readonly property int colorIntensity: previewColorIntensity < 0 ? savedColorIntensity : previewColorIntensity
  signal colorIntensityCommitted(int value)

  property int previewLiquidness: -1
  readonly property int liquidness: previewLiquidness < 0 ? savedLiquidness : previewLiquidness
  signal liquidnessCommitted(int value)

  function clearAppearancePreview() {
    previewTransparency = -1
    previewLiquidness = -1
    previewColorIntensity = -1
  }

  Plugin.PlayerSessions {
    id: sessions

    anchors.fill: parent
    selection: root.selection
    panelOpen: root.panelOpen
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
      if (root.panelOpen && root.previewColorIntensity >= 0)
        root.colorIntensityCommitted(root.previewColorIntensity)
      root.previewColorIntensity = -1
    }
    onGlassColorChosen: choice => root.glassColorChosen(choice)
    onLiquidnessPreview: value => root.previewLiquidness = value
    onLiquidnessCommitted: {
      if (root.panelOpen && root.liquidnessAvailable && root.previewLiquidness >= 0)
        root.liquidnessCommitted(root.previewLiquidness)
      root.previewLiquidness = -1
    }
    onTransparencyPreview: value => root.previewTransparency = value
    onTransparencyCommitted: {
      if (root.panelOpen && root.previewTransparency >= 0)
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
