import QtQuick
import Quickshell.Widgets
import qs.Commons

// The pill filling up with sloshing liquid; level runs left to right.
ClippingRectangle {
  id: root
  property real level: 0
  property color tint: "white"
  property bool running: false
  property real phase: 0
  property real shown: level
  color: "transparent"
  Behavior on shown { NumberAnimation { duration: Style.duration(700); easing.type: Easing.OutCubic } }
  Timer {
    interval: 33; repeat: true
    running: root.running && Style.duration(1) > 0
    onTriggered: { root.phase += 0.16; surface.requestPaint() }
  }
  onShownChanged: surface.requestPaint()
  Canvas {
    id: surface
    anchors.fill: parent
    onPaint: {
      var c = getContext("2d")
      c.clearRect(0, 0, width, height)
      var edge = width * Math.max(0, Math.min(1, root.shown))
      for (var layer = 0; layer < 2; layer++) {
        c.beginPath()
        c.moveTo(0, 0)
        for (var y = 0; y <= height; y += 2)
          c.lineTo(edge + Math.sin(y / 5 + root.phase * (layer ? -1.4 : 1) + layer * 2) * (layer ? 3 : 4.5), y)
        c.lineTo(0, height)
        c.closePath()
        c.globalAlpha = 0.28
        c.fillStyle = root.tint
        c.fill()
      }
    }
  }
}
