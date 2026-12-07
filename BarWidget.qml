import QtQuick
import qs.Ui
import "." as Plugin
import "GlassColors.js" as Colors

BarWidget {
  id: root

  moduleName: "io.github.gebre-git.glass-player"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property Plugin.PlayerSelection selection: Plugin.PlayerSelection
  readonly property string displayName: "Omarchy Glass Player"
  readonly property int savedTransparency: appearanceValue("transparency", 90)
  readonly property int savedLiquidness: appearanceValue("liquidness", 50)
  readonly property int savedColorIntensity: appearanceValue("colorIntensity", 50)
  readonly property string savedGlassColorMode: Colors.savedMode(setting("glassColorMode", "manual"))
  readonly property string savedGlassColor: Colors.savedChoice(setting("glassColor", "neutral"))
  readonly property bool opened: popup.opened
  readonly property bool popoutSwitchClosing: popup.popoutSwitchClosing

  function open() { popup.open() }
  function close() { popup.close() }
  function toggle() { popup.toggle() }
  function closeForPopoutSwitch() { popup.closeForPopoutSwitch() }

  function appearanceValue(name: string, fallback: int): int {
    const value = setting(name, fallback)
    return Number.isFinite(value) ? Math.max(0, Math.min(100, Math.round(value))) : fallback
  }

  function saveAppearance(name: string, value: var, previous: var) {
    if (value === previous) return
    const next = Object.assign({}, settings, { [name]: value })
    if ((bar as PluginBarApi)?.shell?.updateEntryInline(moduleName, next)) settings = next
  }

  BarIconButton {
    id: button

    anchors.fill: parent
    bar: root.bar
    text: "♪"
    tooltipText: root.displayName
    pressFeedbackButtons: Qt.LeftButton

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.toggle()
    }
  }

  Plugin.PlayerPopup {
    id: popup

    moduleName: root.moduleName
    bar: root.bar
    anchorItem: button
    hostWidget: root
    title: root.displayName
    selection: root.selection
    savedTransparency: root.savedTransparency
    savedLiquidness: root.savedLiquidness
    glassColorChoice: root.savedGlassColor
    glassColorMode: root.savedGlassColorMode
    onGlassColorModeChosen: mode => root.saveAppearance("glassColorMode", mode, root.savedGlassColorMode)
    savedColorIntensity: root.savedColorIntensity
    onColorIntensityCommitted: value => root.saveAppearance("colorIntensity", value, root.savedColorIntensity)
    onTransparencyCommitted: value => root.saveAppearance("transparency", value, root.savedTransparency)
    onLiquidnessCommitted: value => root.saveAppearance("liquidness", value, root.savedLiquidness)
    onGlassColorChosen: choice => root.saveAppearance("glassColor", choice, root.savedGlassColor)
  }
}
