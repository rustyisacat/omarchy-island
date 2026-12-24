import QtQuick
import Quickshell.Widgets
import qs.Commons

// The pill filling up with sloshing liquid; level runs left to right. When the
// charger goes in, it pours in from empty as a wave of light runs through. When
// it comes out, the same in reverse: it starts full and drains to the level.
ClippingRectangle {
  id: root
  property real level: 0
  property color tint: "white"
  property bool running: false
  property real phase: 0
  property real shown: level
  // Pour in on arrival: on by itself inside the island's charging announcement.
  property bool surge: !!parent && parent.kind === "charge"
  property bool drain: !!parent && parent.kind === "unplug"
  property real over: 0     // how much of the empty part is still full while draining
  property real rise: 1
  property real swell: 0
  property real wave: 1
  color: "transparent"
  Behavior on shown { NumberAnimation { duration: Style.duration(700); easing.type: Easing.OutCubic } }
  Timer {
    interval: 33; repeat: true
    running: root.running && root.visible && Style.duration(1) > 0
    onTriggered: { root.phase += 0.16 + root.swell * 0.14; surface.requestPaint() }
  }
  onRunningChanged: pour()
  onSurgeChanged: pour()
  onDrainChanged: pour()
  onOverChanged: surface.requestPaint()
  Component.onCompleted: pour()
  function pour() {
    charge.stop(); unplug.stop(); rise = 1; over = 0; swell = 0; wave = 1
    if (running && Style.duration(1) > 0) {
      if (surge) charge.restart()
      else if (drain) unplug.restart()
    }
    surface.requestPaint()
  }
  ParallelAnimation {
    id: charge
    NumberAnimation { target: root; property: "rise"; from: 0; to: 1; duration: Style.duration(1000); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "swell"; from: 1; to: 0; duration: Style.duration(1900); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "wave"; from: 0; to: 1; duration: Style.duration(1300); easing.type: Easing.InOutSine }
  }
  ParallelAnimation {
    id: unplug
    NumberAnimation { target: root; property: "over"; from: 1; to: 0; duration: Style.duration(1600); easing.type: Easing.InOutCubic }
    NumberAnimation { target: root; property: "swell"; from: 1; to: 0; duration: Style.duration(1900); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "wave"; from: 1; to: 0; duration: Style.duration(1300); easing.type: Easing.InOutSine }
  }
  onShownChanged: surface.requestPaint()
  onRiseChanged: surface.requestPaint()
  onTintChanged: surface.requestPaint()
  Canvas {
    id: surface
    anchors.fill: parent
    onPaint: {
      var c = getContext("2d")
      c.clearRect(0, 0, width, height)
      var full = Math.max(0, Math.min(1, root.shown))
      var edge = width * (full * root.rise + (1 - full) * root.over)
      var big = 1 + root.swell * 1.3
      function front(y, layer) {
        return edge + Math.sin(y / 5 + root.phase * (layer ? -1.4 : 1) + layer * 2) * (layer ? 3 : 4.5) * big
      }
      for (var layer = 0; layer < 2; layer++) {
        c.beginPath()
        c.moveTo(0, 0)
        for (var y = 0; y <= height; y += 2)
          c.lineTo(front(y, layer), y)
        c.lineTo(0, height)
        c.closePath()
        c.globalAlpha = 0.28
        c.fillStyle = root.tint
        c.fill()
      }
      // the lit surface of the liquid
      if (edge > 1 && edge < width - 1) {
        c.beginPath()
        for (var s = 0; s <= height; s += 2)
          s ? c.lineTo(front(s, 0), s) : c.moveTo(front(s, 0), s)
        c.strokeStyle = root.tint
        c.lineWidth = 5
        c.globalAlpha = 0.22
        c.stroke()
        c.lineWidth = 1.2
        c.globalAlpha = 0.85
        c.stroke()
      }
    }
  }
  FxSweep { anchors.fill: parent; progress: root.wave; tint: root.tint; strength: 0.6 }
  // droplets of light carried up while it pours
  Repeater {
    model: root.surge || root.drain ? 7 : 0
    Rectangle {
      required property int index
      readonly property real p: Math.max(0, Math.min(1, (1 - root.swell) * 1.6 - index * 0.08))
      visible: root.swell > 0 && p > 0 && p < 1
      width: 2 + index % 3; height: width; radius: width / 2
      color: "#ffffff"
      opacity: 0.55 * Math.sin(p * Math.PI)
      x: root.width * (root.shown * root.rise + (1 - root.shown) * root.over) * ((index * 0.137 + 0.08) % 1)
      // up while pouring in, down while draining out
      y: root.height * (root.drain ? p : 1 - p) - height / 2
    }
  }
}
