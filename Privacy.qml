import QtQuick
import Quickshell.Io

// Watches for the microphone and camera being read. `ignore` is a list of
// stream-name prefixes that listen all the time, like a wake word.
Item {
  id: root
  property var ignore: ["echo-cancel"]
  property bool mic: false
  property bool camera: false
  property var micApps: []
  property var cameraApps: []
  function tidy(list) { return list.filter(function(n, i) { return n && list.indexOf(n) === i }) }

  Process {
    id: micCheck
    command: ["pactl", "-f", "json", "list", "source-outputs"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var users = JSON.parse(this.text).filter(function(s) {
            var p = s.properties || {}
            var name = String(p["node.name"] || p["application.name"] || "")
            if (p["stream.monitor"] === "true" || p["stream.capture.sink"] === "true") return false
            return !root.ignore.some(function(prefix) { return name.indexOf(prefix) === 0 })
          })
          var names = root.tidy(users.map(function(s) {
            var p = s.properties || {}
            return String(p["application.name"] || p["application.process.binary"] || p["node.name"] || "An app")
          }))
          if (JSON.stringify(names) !== JSON.stringify(root.micApps)) root.micApps = names
          root.mic = users.length > 0
        } catch (e) { root.mic = false; root.micApps = [] }
      }
    }
  }
  Process {
    id: cameraCheck
    // the names of whoever holds a video device open
    command: ["sh", "-c", "for p in $(fuser /dev/video* 2>/dev/null); do cat /proc/$p/comm 2>/dev/null; done"]
    stdout: StdioCollector {
      onStreamFinished: {
        var names = root.tidy(this.text.split("\n").map(function(n) { return /^(pipewire|wireplumber)/.test(n) ? "An app" : n }))
        if (JSON.stringify(names) !== JSON.stringify(root.cameraApps)) root.cameraApps = names
        root.camera = names.length > 0
      }
    }
  }
  Timer {
    interval: 2000; repeat: true; running: true; triggeredOnStart: true
    onTriggered: { micCheck.running = true; cameraCheck.running = true }
  }
}
