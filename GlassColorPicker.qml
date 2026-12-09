pragma ComponentBehavior: Bound

import QtQuick
import "platform" as Host
import QtQuick.Controls
import "GlassColors.js" as Colors

Column {
  id: root

  required property string choice
  required property string mode
  required property color foreground
  readonly property bool isManual: mode === "manual"
  readonly property list<Item> focusItems: isManual
    ? [manualMode, autoMode, neutral, emerald, hexField, applyButton] : [manualMode, autoMode]
  property bool invalidHex: false
  signal chosen(string choice)
  signal modeChosen(string mode)

  onChoiceChanged: invalidHex = false
  onModeChanged: invalidHex = false

  function resetDraft() {
    invalidHex = false
    hexField.clear()
  }

  function submitCustom() {
    const hex = Colors.customHex(hexField.text)
    invalidHex = hex === ""
    if (isManual && !invalidHex) chosen(hex)
  }

  objectName: "glassColorPicker"
  spacing: Host.Theme.style.space(6)

  Host.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  component Swatch: RadioButton {
    id: swatch
    required property color sampleColor
    implicitWidth: Host.Theme.style.space(104)
    implicitHeight: Host.Theme.style.space(30)
    padding: Host.Theme.style.space(7)
    spacing: Host.Theme.style.space(6)
    focusPolicy: Qt.StrongFocus
    Accessible.name: text

    indicator: Rectangle {
      x: swatch.mirrored ? swatch.width - swatch.rightPadding - width : swatch.leftPadding
      y: (swatch.height - height) / 2
      width: Host.Theme.style.space(13)
      height: width
      radius: width / 2
      color: swatch.sampleColor
      border.color: root.foreground
      border.width: 1
    }
    contentItem: Text {
      leftPadding: swatch.mirrored ? 0 : swatch.indicator.width + swatch.spacing
      rightPadding: swatch.mirrored ? swatch.indicator.width + swatch.spacing : 0
      verticalAlignment: Text.AlignVCenter
      text: swatch.text
      textFormat: Text.PlainText
      elide: Text.ElideRight
      color: root.foreground
      font.family: Host.Theme.style.fontFamily
      font.pixelSize: Host.Theme.style.fontBaseSize
    }
    background: Rectangle {
      radius: Host.Theme.style.cornerRadius
      color: swatch.checked || swatch.hovered ? "#32ffffff" : "transparent"
      border.width: swatch.activeFocus || swatch.checked ? 1 : 0
      border.color: root.foreground
    }
  }

  Text {
    text: strings.t("appearance.color")
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Host.Theme.style.fontFamily
    font.pixelSize: Host.Theme.style.fontBaseSize
  }

  Row {
    spacing: root.spacing

    Swatch {
      id: manualMode
      objectName: "glassColorManualMode"
      text: strings.t("appearance.colorManual")
      sampleColor: "transparent"
      checked: root.isManual
      onClicked: root.modeChosen("manual")
    }
    Swatch {
      id: autoMode
      objectName: "glassColorAutoMode"
      text: strings.t("appearance.colorAuto")
      sampleColor: "transparent"
      checked: !root.isManual
      onClicked: root.modeChosen("auto")
    }
  }

  Row {
    visible: root.isManual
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
      sampleColor: Colors.hue("emerald")
      checked: root.choice === "emerald"
      onClicked: root.chosen("emerald")
    }
  }

  Row {
    visible: root.isManual
    width: parent.width
    spacing: root.spacing

    TextField {
      id: hexField
      objectName: "glassColorHex"
      width: Host.Theme.style.space(135)
      height: applyButton.height
      maximumLength: 64
      text: root.choice.startsWith("#") ? root.choice : ""
      placeholderText: "#RRGGBB"
      placeholderTextColor: "#bdbdbd"
      color: root.foreground
      font.family: Host.Theme.style.fontFamily
      font.pixelSize: Host.Theme.style.fontBaseSize
      Accessible.name: strings.t("appearance.customHex")
      Accessible.description: root.invalidHex ? errorLabel.text : ""
      inputMethodHints: Qt.ImhNoPredictiveText
      onTextEdited: root.invalidHex = false
      onAccepted: root.submitCustom()

      background: Rectangle {
        color: "#2b2b2b"
        radius: Host.Theme.style.cornerRadius
        border.width: 1
        border.color: root.invalidHex ? "#ffb4ab" : hexField.activeFocus ? root.foreground : "#878787"
      }
    }

    Host.ActionButton {
      id: applyButton
      objectName: "glassColorApply"
      text: strings.t("appearance.applyColor")
      foreground: root.foreground
      focusable: true
      bordered: true
      Accessible.role: Accessible.Button
      Accessible.name: text
      Accessible.onPressAction: root.submitCustom()
      onClicked: root.submitCustom()
    }
  }

  Text {
    id: errorLabel
    objectName: "glassColorError"
    visible: root.isManual && root.invalidHex
    width: parent.width
    wrapMode: Text.Wrap
    text: strings.t("appearance.invalidHex")
    textFormat: Text.PlainText
    color: "#ffb4ab"
    font.family: Host.Theme.style.fontFamily
    font.pixelSize: Host.Theme.style.fontBaseSize
  }
}
