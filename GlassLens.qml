import QtQuick
import "platform" as Host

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

  Host.LensRim {
    radius: root.radius
    lit: root.lit
    keyboardFocus: root.keyboardFocus
  }
}
