import QtQuick
import qs.Commons
import qs.Ui

Rectangle {
  id: root

  property bool lit: false
  property bool held: false
  property bool keyboardFocus: false

  radius: width / 2
  antialiasing: true
  opacity: enabled ? 1 : 0.42

  gradient: Gradient {
    GradientStop { position: 0; color: root.held ? "#55121922" : root.lit ? "#36e5efff" : "#24e5efff" }
    GradientStop { position: 0.47; color: root.held ? "#45606b7c" : "#220b0f16" }
    GradientStop { position: 1; color: root.lit ? "#41646f80" : "#383e4959" }
  }

  BorderOverlay {
    radius: root.radius
    borderSpec: {
      const colors = [root.lit || root.keyboardFocus ? "#f0f7fbff" : "#c8f7fbff",
                      "#2ceaf3ff", "#00eaf3ff", "#00eaf3ff", "#23eaf3ff", root.keyboardFocus ? "#c2eaf3ff" : "#86eaf3ff"]
      const rim = Border.flat(colors[0], 1)
      rim.gradient = { colors: colors, angle: 90, enabled: true }
      return rim
    }
  }

}
