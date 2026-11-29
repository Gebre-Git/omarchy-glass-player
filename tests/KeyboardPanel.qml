// Window stand-in for offscreen tests. The bar, popup controller, and
// diagnostic list are loaded from the plugin itself.
import QtQuick

Item {
  required property Item anchorItem
  required property QtObject bar
  property var owner
  property bool open
  property bool centerOnBar
  property Item focusTarget
  property int contentWidth
  property int contentHeight

  width: contentWidth
  height: contentHeight
  visible: open

  function fittedContentWidth(value) { return value }
  function fittedContentHeight(value, cap) { return Math.min(value, cap) }
}
