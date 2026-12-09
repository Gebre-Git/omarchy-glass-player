import QtQuick
import QtQuick.Shapes

Shape {
  id: rim
  required property real radius
  required property bool lit
  required property bool keyboardFocus
  anchors.fill: parent
  ShapePath {
    strokeWidth: 1
    strokeColor: "transparent"
    fillRule: ShapePath.OddEvenFill
    fillGradient: LinearGradient {
      y2: rim.height
      GradientStop { position: 0; color: rim.keyboardFocus || rim.lit ? "white" : "#c8f7fbff" }
      GradientStop { position: 0.4; color: "transparent" }
      GradientStop { position: 0.65; color: "transparent" }
      GradientStop { position: 1; color: "#86eaf3ff" }
    }
    PathAngleArc { centerX: rim.radius; centerY: rim.radius; radiusX: rim.radius; radiusY: rim.radius; sweepAngle: 360 }
    PathAngleArc { centerX: rim.radius; centerY: rim.radius; radiusX: Math.max(0, rim.radius-1); radiusY: radiusX; sweepAngle: 360 }
  }
}
