pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import qs.Commons as Commons

Column {
  id: root

  required property string choice
  required property color foreground
  readonly property list<Item> focusItems: [neutral, emerald]
  signal chosen(string choice)

  objectName: "glassColorPicker"
  spacing: Commons.Style.space(6)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  component Swatch: RadioButton {
    id: swatch
    required property color sampleColor
    implicitWidth: Commons.Style.space(104)
    implicitHeight: Commons.Style.space(30)
    padding: Commons.Style.space(7)
    spacing: Commons.Style.space(6)
    focusPolicy: Qt.StrongFocus
    Accessible.name: text

    indicator: Rectangle {
      x: swatch.leftPadding
      y: (swatch.height - height) / 2
      width: Commons.Style.space(13)
      height: width
      radius: width / 2
      color: swatch.sampleColor
      border.color: root.foreground
      border.width: 1
    }
    contentItem: Text {
      leftPadding: swatch.indicator.width + swatch.spacing
      verticalAlignment: Text.AlignVCenter
      text: swatch.text
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: root.foreground
      font.family: Commons.Style.fontFamily
      font.pixelSize: Commons.Style.fontBaseSize
    }
    background: Rectangle {
      radius: Commons.Style.cornerRadius
      color: swatch.checked || swatch.hovered ? "#32ffffff" : "transparent"
      border.width: swatch.activeFocus || swatch.checked ? 1 : 0
      border.color: root.foreground
    }
  }

  Text {
    text: strings.t("appearance.color")
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Commons.Style.fontFamily
    font.pixelSize: Commons.Style.fontBaseSize
  }

  Row {
    spacing: root.spacing

    Swatch {
      id: neutral
      objectName: "glassColorNeutral"
      text: strings.t("appearance.neutral")
      sampleColor: "#8b8b8b"
      checked: root.choice === "neutral"
      onClicked: root.chosen("neutral")
    }
    Swatch {
      id: emerald
      objectName: "glassColorEmerald"
      text: strings.t("appearance.emerald")
      sampleColor: "#34d399"
      checked: root.choice === "emerald"
      onClicked: root.chosen("emerald")
    }
  }
}
