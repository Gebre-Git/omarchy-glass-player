import QtQuick
import qs.Commons
import qs.Ui
import "." as Plugin

Panel {
  id: root

  required property Item anchorItem
  required property Item hostWidget
  required property string title
  // Quattro can load the widget and popup through different QML URLs.
  // Pass the widget's selection instance across that boundary.
  required property var selection

  manageIpc: false

  KeyboardPanel {
    id: panel

    anchorItem: root.anchorItem
    owner: root.hostWidget
    bar: root.bar
    open: root.opened
    centerOnBar: false
    focusTarget: sessions.transportFocus ?? keys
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

      Plugin.PlayerSessions {
        id: sessions

        anchors.fill: parent
        title: root.title
        selection: root.selection
        panelOpen: root.opened
        foreground: root.barForeground
      }
    }
  }
}
