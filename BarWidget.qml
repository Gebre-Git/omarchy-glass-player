import QtQuick
import qs.Ui
import "." as Plugin

BarWidget {
  id: root

  moduleName: "io.github.gebre-git.glass-player"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property Plugin.PlayerSelection selection: Plugin.PlayerSelection
  readonly property string displayName: "Omarchy Glass Player"
  readonly property int savedTransparency: {
    const value = setting("transparency", 90)
    return Number.isFinite(value) ? Math.max(0, Math.min(100, Math.round(value))) : 90
  }
  readonly property bool opened: popup.opened
  readonly property bool popoutSwitchClosing: popup.popoutSwitchClosing

  function open() { popup.open() }
  function close() { popup.close() }
  function toggle() { popup.toggle() }
  function closeForPopoutSwitch() { popup.closeForPopoutSwitch() }

  function saveTransparency(value: int) {
    if (value === savedTransparency) return
    const next = Object.assign({}, settings, { transparency: value })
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
    onTransparencyCommitted: value => root.saveTransparency(value)
  }
}
