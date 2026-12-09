// Window stand-in for offscreen tests. The bar, popup controller, and
// diagnostic list are loaded from the plugin itself.
import QtQuick

Item {
  required property string glassNamespace
  required property Item anchorItem
  required property QtObject bar
  property var owner
  property bool open
  property bool centerOnBar
  property Item focusTarget
  property var borderSpec
  property int padding
  property int contentWidth
  property int contentHeight

  width: contentWidth
  height: contentHeight
  visible: open
  onOpenChanged: if (open) Qt.callLater(() => focusTarget?.forceActiveFocus())

  // Match the native card's input shield so a click on disabled content
  // cannot reach the bar icon behind the stand-in.
  MouseArea { anchors.fill: parent }

  function fittedContentWidth(value) { return value }
  function fittedContentHeight(value, cap) { return cap > 0 ? Math.min(value, cap) : value }
}
