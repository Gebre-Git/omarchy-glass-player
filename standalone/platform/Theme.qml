pragma Singleton
import QtQuick

QtObject {
  id: theme
  readonly property QtObject style: theme
  readonly property color accent: "#b5cfea"
  readonly property string fontFamily: "sans-serif"
  readonly property int fontBaseSize: 14
  readonly property int cornerRadius: 8
  function space(px: real): int { return Math.round(px) }
  function duration(ms: int): int { return ms }
  function selectedFillFor(foreground: color, accent: color): color { return Qt.alpha(accent, 0.18) }
  function hoverFillFor(foreground: color, accent: color): color { return Qt.alpha(foreground, 0.12) }
  function focusFillFor(foreground: color, accent: color): color { return Qt.alpha(accent, 0.25) }
  function formatNumber(value: real, digits: int): string { return value.toLocaleString(Qt.locale(), "f", digits) }
}
