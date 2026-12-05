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
  signal transparencyPreview(int value)
  signal transparencyCommitted()
  readonly property Item transportFocus: nowPlaying.transportFocus
  readonly property Item initialFocus: transportFocus ?? appearanceButton

  readonly property MprisPlayer selectedPlayer: selection.selectedPlayer

  objectName: "playerSessions"
  readonly property int sectionSpacing: Style.space(8)
  readonly property int chooserHeight: chooserOpen
    ? Style.space(8) + autoMode.height + Math.min(rows.implicitHeight, Style.space(134)) : 0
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
    if (appearanceOpen && direction < 0 && transparencySlider.activeFocus) {
      appearanceButton.forceActiveFocus()
      return true
    }
    if (appearanceOpen && direction > 0 && appearanceButton.activeFocus) {
      transparencySlider.forceActiveFocus()
      return true
    }
    if (direction > 0 && !appearanceButton.activeFocus && !transparencySlider.activeFocus) {
      appearanceButton.forceActiveFocus()
      return true
    }
    if (direction < 0 && appearanceButton.activeFocus && transportFocus) {
      transportFocus.forceActiveFocus()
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

    Row {
      width: parent.width
      spacing: Style.space(8)

      DiagnosticText {
        objectName: "selectionSummary"
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - sourceToggle.width - parent.spacing)
        wrapMode: Text.NoWrap
        maximumLineCount: 1
        text: {
          const player = root.selectedPlayer
          if (!player) return strings.t("selection.autoEmpty")
          const key = root.selection.automatic ? "selection.autoFollowing" : "selection.pinned"
          return strings.t(key).arg(root.playerName(player))
        }
      }

      Ui.Button {
        id: sourceToggle
        objectName: "sourceToggle"
        width: Math.min(implicitWidth, parent.width / 2)
        text: strings.t(root.chooserOpen ? "selection.hideSources" : "selection.sources")
        foreground: root.foreground
        bordered: true
        focusable: true
        selected: root.chooserOpen
        onClicked: {
          root.chooserOpen = !root.chooserOpen
          if (root.chooserOpen) root.appearanceOpen = false
        }
      }
    }

    Plugin.NowPlaying {
      id: nowPlaying

      width: header.width
      player: root.selectedPlayer
      active: root.panelOpen
      sourceName: player ? root.playerName(player) : ""
      foreground: root.foreground
    }
  }

  Ui.Button {
    id: autoMode

    objectName: "autoMode"
    anchors.top: header.bottom
    anchors.topMargin: root.sectionSpacing
    visible: root.chooserOpen
    text: strings.t("selection.auto")
    foreground: root.foreground
    focusable: true
    selected: root.selection.automatic
    onClicked: {
      root.selection.followAutomatically()
      if (root.chooserOpen) root.dismissChooser()
    }
  }

  Flickable {
    objectName: "sourceChooser"
    visible: root.chooserOpen
    anchors.top: autoMode.bottom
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
      iconText: "󰒓"
      tooltipText: strings.t("appearance.heading")
      foreground: root.foreground
      bordered: true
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

    Slider {
      id: transparencySlider
      objectName: "transparencySlider"
      width: parent.width
      implicitHeight: Style.space(30)
      from: 0
      to: 100
      stepSize: 1
      value: root.transparency
      focusPolicy: Qt.StrongFocus
      Accessible.name: strings.t("appearance.transparency")
      onMoved: {
        root.transparencyPreview(Math.round(value))
        if (!pressed) root.transparencyCommitted()
      }
      onPressedChanged: {
        if (!pressed && root.appearanceOpen) root.transparencyCommitted()
      }

      background: Rectangle {
        x: transparencySlider.leftPadding
        y: transparencySlider.topPadding + (transparencySlider.availableHeight - height) / 2
        width: transparencySlider.availableWidth
        height: Style.space(6)
        radius: height / 2
        color: "#7f7f7f"

        Rectangle {
          width: parent.width * transparencySlider.position
          x: transparencySlider.mirrored ? parent.width - width : 0
          height: parent.height
          radius: parent.radius
          color: root.foreground
        }
      }

      handle: Rectangle {
        width: Style.space(16)
        height: width
        radius: width / 2
        x: transparencySlider.leftPadding + (transparencySlider.availableWidth - width) * transparencySlider.visualPosition
        y: transparencySlider.topPadding + (transparencySlider.availableHeight - height) / 2
        color: root.foreground
        border.width: transparencySlider.activeFocus ? Style.space(2) : 0
        border.color: "#242424"
      }
    }
  }
}
