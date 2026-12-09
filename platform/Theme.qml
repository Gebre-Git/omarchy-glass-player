pragma Singleton
import QtQuick
import qs.Commons as Shell

QtObject {
  readonly property var style: Shell.Style
  readonly property color accent: Shell.Color.accent
  function formatNumber(value: real, digits: int): string { return Shell.I18n.formatNumber(value, digits) }
}
