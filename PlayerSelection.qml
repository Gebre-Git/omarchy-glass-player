pragma Singleton
pragma ComponentBehavior: Bound

import QtQml
import QtQml.Models
import Quickshell.Services.Mpris

QtObject {
  id: root

  readonly property string selectedId: state.autoId

  property QtObject internals: QtObject {
    id: state

    property var sessions: new Map()
    property string autoId: ""
  }

  function preferredSession(): string {
    let playing = ""
    let available = ""
    for (const [id, player] of state.sessions) {
      if (!available || id < available) available = id
      if (player.isPlaying && (!playing || id < playing)) playing = id
    }
    return playing || available
  }

  component SessionObserver: QtObject {
    required property MprisPlayer modelData
    property string sessionId
  }

  property Instantiator observers: Instantiator {
    model: Mpris.players
    delegate: SessionObserver {}

    onObjectAdded: function(index, object) {
      const observer = object as SessionObserver
      observer.sessionId = observer.modelData.dbusName
      state.sessions.set(observer.sessionId, observer.modelData)
      state.autoId = root.preferredSession()
    }

    onObjectRemoved: function(index, object) {
      const observer = object as SessionObserver
      state.sessions.delete(observer.sessionId)
      state.autoId = root.preferredSession()
    }
  }
}
