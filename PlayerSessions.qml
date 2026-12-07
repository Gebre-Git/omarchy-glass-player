pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "." as Plugin

Item {
  id: root

  required property color foreground
  required property var selection
  required property bool panelOpen
  required property int transparency
  required property int liquidness
  required property bool liquidnessAvailable
  required property color glassHue
  required property string glassColorChoice
  required property string glassColorMode
  signal glassColorModeChosen(string mode)
  signal appearanceReset()
  required property int colorIntensity
  signal colorIntensityPreview(int value)
  signal colorIntensityCommitted()
  signal glassColorChosen(string choice)
  signal transparencyPreview(int value)
  signal transparencyCommitted()
  signal liquidnessPreview(int value)
  signal liquidnessCommitted()
  readonly property string sampledArtworkHue: nowPlaying.sampledArtworkHue
  readonly property Item transportFocus: nowPlaying.transportFocus
  readonly property Item initialFocus: transportFocus ?? appearanceButton

  readonly property MprisPlayer selectedPlayer: selection.selectedPlayer

  objectName: "playerSessions"
  readonly property int sectionSpacing: Style.space(8)
  readonly property int chooserHeight: chooserOpen
    ? Style.space(8) + chooserHeader.height + Math.min(rows.implicitHeight, Style.space(134)) : 0
  property bool chooserOpen: false
  property bool appearanceOpen: false

  implicitHeight: header.implicitHeight
    + (chooserOpen ? chooserHeight + sectionSpacing : 0)
    + footer.implicitHeight + sectionSpacing
    + (appearanceOpen ? appearance.implicitHeight + sectionSpacing : 0)

  onPanelOpenChanged: {
    if (panelOpen) return
    chooserOpen = false
    appearanceOpen = false
  }

  function closeAppearance(): bool {
    if (!appearanceOpen) return false
    appearanceOpen = false
    appearanceButton.forceActiveFocus()
    return true
  }

  function navigateAppearance(direction: int): bool {
    const items = [sourceToggle]
    if (chooserOpen) items.push(autoMode)
    if (playerVolume.adjustable) items.push(playerVolume.focusControl)
    items.push(appearanceButton)
    if (appearanceOpen) {
      items.push(transparencySlider)
      if (liquidnessSlider.enabled) items.push(liquidnessSlider)
      items.push(...colorPicker.focusItems, colorIntensitySlider, resetButton)
    }
    const current = items.findIndex(item => item.activeFocus)
    if (current === 0 && direction < 0 && transportFocus) {
      transportFocus.forceActiveFocus()
      return true
    }
    const next = items[current + direction]
    if (next) {
      next.forceActiveFocus()
      return true
    }
    return false
  }

  function dismissChooser() {
    chooserOpen = false
    sourceToggle.forceActiveFocus()
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function playerName(player: MprisPlayer): string {
    return player.identity || player.desktopEntry || strings.t("sessions.unnamed")
  }

  function playbackLabel(state: int): string {
    switch (state) {
    case MprisPlaybackState.Playing: return strings.t("sessions.playing")
    case MprisPlaybackState.Paused: return strings.t("sessions.paused")
    case MprisPlaybackState.Stopped: return strings.t("sessions.stopped")
    default: return strings.t("sessions.unknown")
    }
  }

  function capability(available: bool): string {
    return strings.t(available ? "sessions.reported" : "sessions.unsupported")
  }

  function measurement(value: real, unit: string): string {
    if (!Number.isFinite(value) || value < 0) return strings.t("sessions.unknown")
    return strings.t(unit).arg(I18n.formatNumber(value, 1))
  }

  component DiagnosticText: Text {
    width: parent.width
    color: root.foreground
    font.family: Style.fontFamily
    font.pixelSize: Style.fontBaseSize
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    maximumLineCount: 2
    elide: Text.ElideRight
  }

  Column {
    id: header

    width: root.width
    spacing: root.sectionSpacing

    Button {
      id: sourceToggle
      objectName: "sourceToggle"
      parent: nowPlaying.sourceSlot
      anchors.fill: parent
      padding: 0
      focusPolicy: Qt.StrongFocus
      hoverEnabled: true
      Accessible.name: strings.t("selection.sourceTooltip").arg(text)
      text: {
        const player = root.selectedPlayer
        if (!player) return strings.t("selection.autoEmpty")
        const key = root.selection.automatic ? "selection.autoFollowing" : "selection.pinned"
        return strings.t(key).arg(root.playerName(player))
      }

      contentItem: Item {
        Row {
          anchors.centerIn: parent
          spacing: Style.space(3)

          Repeater {
            model: [8, 16, 24, 16, 8]

            Rectangle {
              required property int modelData
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(3)
              height: Style.space(modelData)
              radius: width / 2
              color: root.foreground
            }
          }
        }
      }

      background: Rectangle {
        radius: height / 2
        color: sourceToggle.pressed || root.chooserOpen ? "#30ffffff"
          : sourceToggle.hovered ? "#20ffffff" : "transparent"
        border.width: sourceToggle.activeFocus ? 1 : 0
        border.color: root.foreground
      }

      ToolTip {
        id: sourceHint
        visible: sourceToggle.hovered
        delay: 450
        text: sourceToggle.text
        contentItem: Text {
          text: sourceHint.text
          textFormat: Text.PlainText
          color: sourceHint.palette.toolTipText
        }
      }

      onClicked: {
        root.chooserOpen = !root.chooserOpen
        if (root.chooserOpen) root.appearanceOpen = false
      }
    }

    Plugin.NowPlaying {
      id: nowPlaying

      width: header.width
      player: root.selectedPlayer
      active: root.panelOpen
      sampleArtwork: root.glassColorMode === "auto"
      sourceName: player ? root.playerName(player) : ""
      foreground: root.foreground
      glassHue: root.glassHue
      colorIntensity: root.colorIntensity
    }
  }

  Row {
    id: chooserHeader

    width: root.width
    anchors.top: header.bottom
    anchors.topMargin: root.sectionSpacing
    spacing: root.sectionSpacing
    visible: root.chooserOpen

    DiagnosticText {
      objectName: "selectionSummary"
      anchors.verticalCenter: parent.verticalCenter
      width: Math.max(0, parent.width - autoMode.width - parent.spacing)
      text: sourceToggle.text
    }

    Ui.Button {
      id: autoMode
      objectName: "autoMode"
      text: strings.t("selection.auto")
      foreground: root.foreground
      focusable: true
      selected: root.selection.automatic
      onClicked: {
        root.selection.followAutomatically()
        root.dismissChooser()
      }
    }
  }

  Flickable {
    objectName: "sourceChooser"
    visible: root.chooserOpen
    anchors.top: chooserHeader.bottom
    anchors.topMargin: Style.space(8)
    anchors.bottom: footer.top
    anchors.bottomMargin: root.sectionSpacing
    width: root.width
    contentWidth: width
    contentHeight: rows.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: ScrollBar {}

    Column {
      id: rows

      width: Math.max(0, root.width - Style.space(12))
      spacing: Style.space(6)

      DiagnosticText {
        objectName: "emptyState"
        visible: sessions.count === 0
        text: strings.t("sessions.empty")
      }

      Repeater {
        id: sessions

        model: Mpris.players

        Item {
          id: row

          required property MprisPlayer modelData
          readonly property bool selected: modelData.dbusName === root.selection.selectedId
          readonly property int inset: Style.space(5)

          objectName: modelData.dbusName
          width: rows.width
          implicitHeight: details.implicitHeight + inset * 2

          function choose() {
            root.selection.pin(row.modelData.dbusName)
            if (root.chooserOpen) root.dismissChooser()
          }

          activeFocusOnTab: true
          Keys.onReturnPressed: row.choose()
          Keys.onEnterPressed: row.choose()
          Keys.onSpacePressed: row.choose()

          Accessible.role: Accessible.RadioButton
          Accessible.name: root.playerName(modelData) + " (" + modelData.dbusName + ")"
          Accessible.checked: selected
          Accessible.onPressAction: row.choose()

          Rectangle {
            anchors.fill: parent
            radius: Style.cornerRadius
            color: row.activeFocus ? Style.focusFillFor(root.foreground, Commons.Color.accent)
              : hover.hovered ? Style.hoverFillFor(root.foreground, Commons.Color.accent)
              : row.selected ? Style.selectedFillFor(root.foreground, Commons.Color.accent)
              : "transparent"
          }

          HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
          }

          TapHandler {
            onTapped: row.choose()
          }

          Column {
            id: details

            objectName: "details"
            x: row.inset
            y: row.inset
            width: Math.max(0, row.width - row.inset * 2)
            spacing: Style.space(2)

            DiagnosticText {
              objectName: "heading"
              text: strings.t("sessions.heading")
                .arg(root.playbackLabel(row.modelData.playbackState))
                .arg(root.playerName(row.modelData))
              font.bold: true
            }

            DiagnosticText {
              text: row.selected
                ? strings.t("selection.marked").arg(row.modelData.dbusName)
                : row.modelData.dbusName
            }

            DiagnosticText {
              objectName: "trackTitle"
              text: row.modelData.trackTitle || strings.t("sessions.noTitle")
            }

            DiagnosticText {
              objectName: "transport"
              text: strings.t("sessions.transport")
                .arg(root.capability(row.modelData.canPlay))
                .arg(root.capability(row.modelData.canPause))
                .arg(root.capability(row.modelData.canSeek))
            }

            DiagnosticText {
              objectName: "navigation"
              text: strings.t("sessions.navigation")
                .arg(root.capability(row.modelData.canGoNext))
                .arg(root.capability(row.modelData.canGoPrevious))
            }

            DiagnosticText {
              objectName: "timeline"
              text: strings.t("sessions.timeline")
                .arg(row.modelData.positionSupported
                  ? root.measurement(row.modelData.position, "sessions.seconds")
                  : strings.t("sessions.unsupported"))
                .arg(row.modelData.lengthSupported
                  ? root.measurement(row.modelData.length, "sessions.seconds")
                  : strings.t("sessions.unknown"))
                .arg(row.modelData.volumeSupported
                  ? root.measurement(row.modelData.volume * 100, "sessions.percent")
                  : strings.t("sessions.unsupported"))
            }
          }
        }
      }
    }
  }
  Item {
    id: footer

    anchors.bottom: appearance.visible ? appearance.top : parent.bottom
    anchors.bottomMargin: appearance.visible ? root.sectionSpacing : 0
    width: root.width
    implicitHeight: Math.max(appearanceButton.height, playerVolume.visible ? playerVolume.implicitHeight : 0)

    Plugin.PlayerVolume {
      id: playerVolume
      anchors.left: parent.left
      anchors.right: appearanceButton.left
      anchors.rightMargin: root.sectionSpacing
      anchors.verticalCenter: parent.verticalCenter
      player: root.selectedPlayer
      panelOpen: root.panelOpen
      foreground: root.foreground
    }

    Ui.Button {
      id: appearanceButton
      objectName: "appearanceButton"
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(40)
      height: width
      radius: width / 2
      iconText: "󰒓"
      tooltipText: strings.t("appearance.heading")
      foreground: root.foreground
      accent: root.foreground
      background: "#1affffff"
      focusable: true
      Accessible.role: Accessible.Button
      Accessible.name: tooltipText
      Accessible.onPressAction: clicked()
      selected: root.appearanceOpen
      onClicked: {
        if (root.closeAppearance()) return
        root.chooserOpen = false
        root.appearanceOpen = true
        appearanceButton.forceActiveFocus()
      }
    }
  }

  component AppearanceSlider: Slider {
    id: control

    signal preview(int value)
    signal commit()

    width: parent.width
    implicitHeight: Style.space(30)
    from: 0
    to: 100
    stepSize: 1
    focusPolicy: Qt.StrongFocus
    onMoved: {
      preview(Math.round(value))
      if (!pressed) commit()
    }
    onPressedChanged: {
      if (!pressed && root.appearanceOpen) commit()
    }

    background: Rectangle {
      x: control.leftPadding
      y: control.topPadding + (control.availableHeight - height) / 2
      width: control.availableWidth
      height: Style.space(6)
      radius: height / 2
      color: "#7f7f7f"

      Rectangle {
        width: parent.width * control.position
        x: control.mirrored ? parent.width - width : 0
        height: parent.height
        radius: parent.radius
        color: root.foreground
      }
    }

    handle: Rectangle {
      width: Style.space(16)
      height: width
      radius: width / 2
      x: control.leftPadding + (control.availableWidth - width) * control.visualPosition
      y: control.topPadding + (control.availableHeight - height) / 2
      color: root.foreground
      border.width: control.activeFocus ? Style.space(2) : 0
      border.color: "#242424"
    }
  }

  Column {
    id: appearance
    objectName: "appearanceSection"
    anchors.bottom: parent.bottom
    visible: root.appearanceOpen
    width: root.width
    spacing: Style.space(6)

    DiagnosticText {
      text: strings.t("appearance.heading")
      font.bold: true
      Accessible.role: Accessible.Heading
    }

    DiagnosticText {
      text: strings.t("appearance.transparencyValue").arg(I18n.formatNumber(root.transparency, 0))
    }

    AppearanceSlider {
      id: transparencySlider
      objectName: "transparencySlider"
      value: root.transparency
      Accessible.name: strings.t("appearance.transparency")
      onPreview: value => root.transparencyPreview(value)
      onCommit: root.transparencyCommitted()
    }

    DiagnosticText {
      text: root.liquidnessAvailable
        ? strings.t("appearance.liquidnessValue").arg(I18n.formatNumber(root.liquidness, 0))
        : strings.t("appearance.liquidnessUnavailable")
    }

    AppearanceSlider {
      id: liquidnessSlider
      objectName: "liquidnessSlider"
      enabled: root.liquidnessAvailable
      opacity: enabled ? 1 : 0.45
      value: root.liquidness
      Accessible.name: strings.t("appearance.liquidness")
      onPreview: value => root.liquidnessPreview(value)
      onCommit: root.liquidnessCommitted()
    }

    Plugin.GlassColorPicker {
      id: colorPicker
      width: parent.width
      choice: root.glassColorChoice
      mode: root.glassColorMode
      onModeChosen: mode => root.glassColorModeChosen(mode)
      foreground: root.foreground
      onChosen: choice => root.glassColorChosen(choice)
    }

    DiagnosticText {
      text: strings.t("appearance.colorIntensityValue").arg(I18n.formatNumber(root.colorIntensity, 0))
    }

    AppearanceSlider {
      id: colorIntensitySlider
      objectName: "colorIntensitySlider"
      value: root.colorIntensity
      Accessible.name: strings.t("appearance.colorIntensity")
      onPreview: value => root.colorIntensityPreview(value)
      onCommit: root.colorIntensityCommitted()
    }

    Ui.Button {
      id: resetButton
      objectName: "resetAppearance"
      anchors.right: parent.right
      text: strings.t("appearance.reset")
      foreground: root.foreground
      fontFamily: "sans-serif"
      focusable: true
      Accessible.role: Accessible.Button
      Accessible.name: text
      Accessible.onPressAction: clicked()
      onClicked: {
        colorPicker.resetDraft()
        root.appearanceReset()
      }
    }
  }
}
