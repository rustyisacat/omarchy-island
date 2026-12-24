import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root
  property var active: []
  readonly property var current: active.length ? active[0] : null
  signal finished(string name)

  Process {
    id: watcher
    running: true
    command: ["/usr/bin/python3", Qt.resolvedUrl("downloads.py").toString().replace("file://", "")]
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var d = JSON.parse(line)
          root.active = d.active
          for (var i = 0; i < d.done.length; i++) root.finished(String(d.done[i]))
        } catch (e) {}
      }
    }
  }
}
