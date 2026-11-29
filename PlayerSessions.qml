pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Quickshell.Services.Mpris
import qs.Commons

Flickable {
  id: root

  required property string title
  required property color foreground

  implicitHeight: rows.implicitHeight
  contentWidth: width
  contentHeight: rows.implicitHeight
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  ScrollBar.vertical: ScrollBar {}

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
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
    id: rows

    width: Math.max(0, root.width - Style.space(12))
    spacing: Style.space(10)

    DiagnosticText {
      text: root.title
      font.bold: true
    }

    DiagnosticText {
      objectName: "emptyState"
      visible: sessions.count === 0
      text: strings.t("sessions.empty")
    }

    Repeater {
      id: sessions

      model: Mpris.players

      Column {
        id: row

        required property MprisPlayer modelData

        objectName: modelData.dbusName
        width: rows.width
        spacing: Style.space(2)

        DiagnosticText {
          objectName: "heading"
          text: strings.t("sessions.heading")
            .arg(root.playbackLabel(row.modelData.playbackState))
            .arg(row.modelData.identity || row.modelData.desktopEntry || strings.t("sessions.unnamed"))
          font.bold: true
        }

        DiagnosticText {
          text: row.modelData.dbusName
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
