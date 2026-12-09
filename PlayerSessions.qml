pragma ComponentBehavior: Bound

import QtQuick
import "platform" as Host
import QtQuick.Controls
import Quickshell.Services.Mpris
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
  readonly property Item initialFocus: transportFocus ?? settingsButton

  readonly property MprisPlayer selectedPlayer: selection.selectedPlayer

  objectName: "playerSessions"
  readonly property int sectionSpacing: Host.Theme.style.space(8)
  readonly property int chooserHeight: chooserOpen
    ? Host.Theme.style.space(8) + chooserHeader.height + Math.min(rows.implicitHeight, Host.Theme.style.space(134)) : 0
  property bool chooserOpen: false
  property bool settingsOpen: false

  implicitHeight: header.implicitHeight
    + (chooserOpen ? chooserHeight + sectionSpacing : 0)
    + (settingsOpen ? appearance.implicitHeight + sectionSpacing : 0)

  onPanelOpenChanged: {
    if (panelOpen) return
    chooserOpen = false
    settingsOpen = false
  }

  function closeSettings(): bool {
    if (!settingsOpen) return false
    settingsOpen = false
    settingsButton.forceActiveFocus()
    return true
  }

  function navigateAppearance(direction: int): bool {
    const items = [sourceToggle]
    if (chooserOpen) items.push(autoMode)
    items.push(settingsButton)
    if (settingsOpen) {
      if (playerVolume.adjustable) items.push(playerVolume.focusControl)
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

  function dismissChooser(): bool {
    if (!chooserOpen) return false
    chooserOpen = false
    sourceToggle.forceActiveFocus()
    return true
  }

  Host.Translations {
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
    return strings.t(unit).arg(Host.Theme.formatNumber(value, 1))
  }

  component DiagnosticText: Text {
    width: parent.width
    color: root.foreground
    font.family: Host.Theme.style.fontFamily
    font.pixelSize: Host.Theme.style.fontBaseSize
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
          spacing: Host.Theme.style.space(3)

          Repeater {
            model: [8, 16, 24, 16, 8]

            Rectangle {
              required property int modelData
              anchors.verticalCenter: parent.verticalCenter
              width: Host.Theme.style.space(3)
              height: Host.Theme.style.space(modelData)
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
        if (root.chooserOpen) root.settingsOpen = false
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

    Host.ActionButton {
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
    anchors.topMargin: Host.Theme.style.space(8)
    anchors.bottom: parent.bottom
    width: root.width
    contentWidth: width
    contentHeight: rows.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: ScrollBar {}

    Column {
      id: rows

      width: Math.max(0, root.width - Host.Theme.style.space(12))
      spacing: Host.Theme.style.space(6)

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
          readonly property int inset: Host.Theme.style.space(5)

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
            radius: Host.Theme.style.cornerRadius
            color: row.activeFocus ? Host.Theme.style.focusFillFor(root.foreground, Host.Theme.accent)
              : hover.hovered ? Host.Theme.style.hoverFillFor(root.foreground, Host.Theme.accent)
              : row.selected ? Host.Theme.style.selectedFillFor(root.foreground, Host.Theme.accent)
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
            spacing: Host.Theme.style.space(2)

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
  Button {
    id: settingsButton
    objectName: "settingsButton"
    parent: nowPlaying.settingsSlot
    anchors.fill: parent
    padding: 0
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: strings.t("settings.heading")
    ToolTip.text: Accessible.name
    ToolTip.delay: 450
    ToolTip.visible: hovered

    background: Plugin.GlassLens {
      lit: settingsButton.hovered || root.settingsOpen
      held: settingsButton.pressed
      keyboardFocus: settingsButton.activeFocus
    }
    contentItem: Text {
      text: "󰒓"
      textFormat: Text.PlainText
      color: root.foreground
      font.family: Host.Theme.style.fontFamily
      font.pixelSize: Host.Theme.style.space(20)
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
    }

    onClicked: {
      if (root.closeSettings()) return
      root.chooserOpen = false
      root.settingsOpen = true
      settingsButton.forceActiveFocus()
    }
  }

  component AppearanceSlider: Slider {
    id: control

    signal preview(int value)
    signal commit()

    width: parent.width
    implicitHeight: Host.Theme.style.space(30)
    from: 0
    to: 100
    stepSize: 1
    focusPolicy: Qt.StrongFocus
    onMoved: {
      preview(Math.round(value))
      if (!pressed) commit()
    }
    onPressedChanged: {
      if (!pressed && root.settingsOpen) commit()
    }

    background: Rectangle {
      x: control.leftPadding
      y: control.topPadding + (control.availableHeight - height) / 2
      width: control.availableWidth
      height: Host.Theme.style.space(6)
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
      width: Host.Theme.style.space(16)
      height: width
      radius: width / 2
      x: control.leftPadding + (control.availableWidth - width) * control.visualPosition
      y: control.topPadding + (control.availableHeight - height) / 2
      color: root.foreground
      border.width: control.activeFocus ? Host.Theme.style.space(2) : 0
      border.color: "#242424"
    }
  }

  Column {
    id: appearance
    objectName: "settingsSection"
    anchors.bottom: parent.bottom
    visible: root.settingsOpen
    width: root.width
    spacing: Host.Theme.style.space(6)

    DiagnosticText {
      text: strings.t("settings.heading")
      font.bold: true
      Accessible.role: Accessible.Heading
    }

    Plugin.PlayerVolume {
      id: playerVolume
      width: parent.width
      player: root.selectedPlayer
      panelOpen: root.panelOpen && root.settingsOpen
      foreground: root.foreground
    }

    DiagnosticText {
      text: strings.t("appearance.heading")
      font.bold: true
      Accessible.role: Accessible.Heading
    }

    DiagnosticText {
      text: strings.t("appearance.transparencyValue").arg(Host.Theme.formatNumber(root.transparency, 0))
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
        ? strings.t("appearance.liquidnessValue").arg(Host.Theme.formatNumber(root.liquidness, 0))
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
      text: strings.t("appearance.colorIntensityValue").arg(Host.Theme.formatNumber(root.colorIntensity, 0))
    }

    AppearanceSlider {
      id: colorIntensitySlider
      objectName: "colorIntensitySlider"
      value: root.colorIntensity
      Accessible.name: strings.t("appearance.colorIntensity")
      onPreview: value => root.colorIntensityPreview(value)
      onCommit: root.colorIntensityCommitted()
    }

    Host.ActionButton {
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
