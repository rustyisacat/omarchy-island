import QtQuick
import Quickshell.Io

// Watches for the microphone and camera being read. `ignore` is a list of
// stream-name prefixes that listen all the time, like a wake word.
Item {
  id: root
  property var ignore: ["echo-cancel"]
  property bool mic: false
  property bool camera: false

  Process {
    id: micCheck
    command: ["pactl", "-f", "json", "list", "source-outputs"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          root.mic = JSON.parse(this.text).some(function(s) {
            var p = s.properties || {}
            var name = String(p["node.name"] || p["application.name"] || "")
            if (p["stream.monitor"] === "true" || p["stream.capture.sink"] === "true") return false
            return !root.ignore.some(function(prefix) { return name.indexOf(prefix) === 0 })
          })
        } catch (e) { root.mic = false }
      }
    }
  }
  Process {
    id: cameraCheck
    command: ["sh", "-c", "fuser -s /dev/video* 2>/dev/null"]
    onExited: function(code) { root.camera = code === 0 }
  }
  Timer {
    interval: 2000; repeat: true; running: true; triggeredOnStart: true
    onTriggered: { micCheck.running = true; cameraCheck.running = true }
  }
}
