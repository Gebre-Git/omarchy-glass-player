import QtQuick
import qs.Commons
import qs.Ui

Panel {
  id: root

  required property Item anchorItem
  required property Item hostWidget
  required property string title

  manageIpc: false

  KeyboardPanel {
    id: panel

    anchorItem: root.anchorItem
    owner: root.hostWidget
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: keys
    contentWidth: fittedContentWidth(label.implicitWidth + Style.space(12))
    contentHeight: fittedContentHeight(label.implicitHeight + Style.space(8))

    PanelKeyCatcher {
      id: keys

      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        const hostBar = root.bar as PluginBarApi
        if (hostBar) hostBar.switchPanelFrom(root.hostWidget, direction)
      }

      Text {
        id: label

        anchors.centerIn: parent
        text: root.title
        textFormat: Text.PlainText
        color: root.barForeground
        font.family: Style.fontFamily
        font.pixelSize: Style.fontBaseSize
      }
    }
  }
}
