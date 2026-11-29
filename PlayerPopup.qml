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
    contentWidth: fittedContentWidth(Style.space(540))
    contentHeight: fittedContentHeight(sessions.implicitHeight, Style.space(440))

    PanelKeyCatcher {
      id: keys

      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) {
        const hostBar = root.bar as PluginBarApi
        if (hostBar) hostBar.switchPanelFrom(root.hostWidget, direction)
      }

      PlayerSessions {
        id: sessions

        anchors.fill: parent
        title: root.title
        foreground: root.barForeground
      }
    }
  }
}
