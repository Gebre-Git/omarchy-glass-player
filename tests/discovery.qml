import "." as Test
import QtQuick
import Quickshell

ShellRoot {
  Window {
    width: 640
    height: 560
    visible: true
    Loader {
      id: widgetLoader
      anchors.fill: parent
      source: "BarWidget.qml"
      onLoaded: item.open()
    }
    Test.TestDriver { surface: widgetLoader.item; widget: widgetLoader.item }
  }
}
