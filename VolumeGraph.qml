import QtQml
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

QtObject {
  id: root

  required property bool active

  readonly property var streams: active
    ? Pipewire.nodes.values.filter(node => node.isStream && node.isSink && !!node.audio) : []
  readonly property var sessions: active ? Mpris.players.values : []
  property var owners: null
  property var parents: null
  property int revision: 0

  function refresh() {
    revision++
    owners = null
    parents = null
    if (active) lookup.restart()
    else lookup.stop()
  }

  onActiveChanged: refresh()
  onStreamsChanged: refresh()
  onSessionsChanged: refresh()

  property PwObjectTracker tracker: PwObjectTracker { objects: root.streams }

  property Timer lookup: Timer {
    interval: 60
    onTriggered: {
      if (bus.running || processes.running) {
        restart()
        return
      }
      bus.ticket = root.revision
      processes.ticket = root.revision
      bus.running = true
      processes.running = true
    }
  }

  property Process busReader: Process {
    id: bus
    property int ticket: 0
    command: ["busctl", "--user", "--timeout=500ms", "--json=short", "--no-pager", "--acquired", "list"]
    stdout: StdioCollector { id: busOutput }
    onExited: function(exitCode) {
      if (exitCode !== 0 || ticket !== root.revision || !root.active) return
      try {
        const owners = Object.create(null)
        for (const service of JSON.parse(busOutput.text)) {
          if (service.name.startsWith("org.mpris.MediaPlayer2.")) owners[service.name] = service.pid
        }
        root.owners = owners
      } catch (error) {
        root.owners = null
      }
    }
  }

  property Process processReader: Process {
    id: processes
    property int ticket: 0
    command: ["ps", "-e", "-o", "pid=,ppid="]
    stdout: StdioCollector { id: processOutput }
    onExited: function(exitCode) {
      if (exitCode !== 0 || ticket !== root.revision || !root.active) return
      const parents = Object.create(null)
      for (const line of processOutput.text.trim().split("\n")) {
        const [pid, parent] = line.trim().split(/\s+/).map(Number)
        if (pid > 0) parents[pid] = parent
      }
      root.parents = parents
    }
  }
}
