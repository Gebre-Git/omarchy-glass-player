import QtQuick
import qs.Ui

BarWidget {
  id: root

  moduleName: "io.github.gebre-git.glass-player"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string displayName: "Omarchy Glass Player"
  readonly property bool opened: popup.opened
  readonly property bool popoutSwitchClosing: popup.popoutSwitchClosing

  function open() { popup.open() }
  function close() { popup.close() }
  function toggle() { popup.toggle() }
  function closeForPopoutSwitch() { popup.closeForPopoutSwitch() }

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

  PlayerPopup {
    id: popup

    moduleName: root.moduleName
    bar: root.bar
    anchorItem: button
    hostWidget: root
    title: root.displayName
  }
}
