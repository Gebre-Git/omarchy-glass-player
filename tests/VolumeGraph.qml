// Stand-in for the PipeWire graph and process lookups. The popup still runs
// its production stream matching and slider code.
import QtQuick

Item {
  id: root
  required property bool active
  property var streams: []
  property var sessions: []
  property var owners: null
  property var parents: null
  objectName: "fixtureVolumeGraph"
  visible: false

  property alias streamAudio: playback.audio
  property alias masterAudio: master.audio

  function configure(ownerMap, parentMap, hasPlayback) {
    owners = ownerMap
    parents = parentMap
    streams = hasPlayback ? [playback, master] : [master]
  }

  QtObject {
    id: playback
    property bool isStream: true
    property bool isSink: true
    property bool ready: true
    property var properties: ({ "application.process.id": "201", "media.class": "Stream/Output/Audio" })
    property QtObject audio: QtObject {
      property real volume: 0.7
      property var writes: []
      onVolumeChanged: writes = writes.concat(volume)
    }
  }

  QtObject {
    id: master
    property bool isStream: false
    property bool isSink: true
    property bool ready: true
    property var properties: ({ "application.process.id": "101", "media.class": "Audio/Sink" })
    property QtObject audio: QtObject {
      property real volume: 0.4
      property var writes: []
      onVolumeChanged: writes = writes.concat(volume)
    }
  }
}
