pragma Singleton
pragma ComponentBehavior: Bound

import QtQml
import QtQml.Models
import Quickshell.Services.Mpris

QtObject {
  id: root

  readonly property bool automatic: state.pinnedId === ""
  readonly property string selectedId: state.pinnedId || state.autoId
  readonly property MprisPlayer selectedPlayer: state.sessions.get(selectedId)?.modelData ?? null

  property QtObject internals: QtObject {
    id: state

    property var sessions: new Map()
    property string autoId: ""
    property string pinnedId: ""
    property int startSerial: 0
    property bool collectingStartup: true
  }

  function pin(sessionId: string) {
    if (state.sessions.has(sessionId)) state.pinnedId = sessionId
  }

  function followAutomatically() {
    state.pinnedId = ""
  }

  function preferredSession(): string {
    let playing = ""
    let latest = -1
    let available = ""
    for (const [id, session] of state.sessions) {
      if (!available || id < available) available = id
      if (session.modelData.isPlaying
          && (session.startOrder > latest || (session.startOrder === latest && (!playing || id < playing)))) {
        playing = id
        latest = session.startOrder
      }
    }
    return playing || available
  }

  function recordStart(session: SessionObserver) {
    session.startOrder = ++state.startSerial
    state.autoId = session.sessionId
  }

  function observeSession(session: SessionObserver) {
    session.sessionId = session.modelData.dbusName
    const current = state.sessions.get(state.autoId)
    state.sessions.set(session.sessionId, session)

    if (session.modelData.isPlaying && !state.collectingStartup) {
      root.recordStart(session)
    } else if (session.modelData.isPlaying) {
      // Startup players have no observed order. A real transition always
      // outranks this startup cohort.
      session.startOrder = 0
      if (!current || current.startOrder < 0
          || (current.startOrder === 0 && current.modelData.isPlaying && session.sessionId < state.autoId)) {
        state.autoId = session.sessionId
      }
    } else if (!current || (state.collectingStartup && current.startOrder < 0 && session.sessionId < state.autoId)) {
      state.autoId = session.sessionId
    }
  }

  function forgetSession(session: SessionObserver) {
    if (state.sessions.get(session.sessionId) !== session) return
    state.sessions.delete(session.sessionId)

    const pinLost = state.pinnedId === session.sessionId
    if (pinLost || state.autoId === session.sessionId) {
      state.autoId = root.preferredSession()
    }
    if (pinLost) state.pinnedId = ""
  }

  // Quickshell publishes ready players individually and has no initial-scan
  // completion signal. Give cold startup replies a short window to settle.
  property Timer startupWindow: Timer {
    interval: 250
    running: state.collectingStartup
    onTriggered: state.collectingStartup = false
  }

  Component.onCompleted: {
    if (state.sessions.size > 0) state.collectingStartup = false
  }

  component SessionObserver: Connections {
    id: session

    required property MprisPlayer modelData
    property string sessionId
    property int startOrder: -1

    target: modelData

    function onPlaybackStateChanged() {
      if (session.sessionId && session.modelData.isPlaying) root.recordStart(session)
    }
  }

  property Instantiator observers: Instantiator {
    model: Mpris.players
    delegate: SessionObserver {}

    onObjectAdded: function(index, object) {
      root.observeSession(object as SessionObserver)
    }

    onObjectRemoved: function(index, object) {
      if (object) root.forgetSession(object as SessionObserver)
    }
  }
}
