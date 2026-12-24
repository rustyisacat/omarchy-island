import QtQuick
import Quickshell.Io
import qs.Commons

// Headphones arriving: their name, and their battery as a ring that draws itself.
Item {
  id: root
  property var device: null        // a Bluetooth device
  property bool running: false
  property real drawn: 0           // 0 to 1 as the ring sweeps round
  readonly property bool known: !!device && !!device.batteryAvailable
  readonly property real level: known ? Math.max(0, Math.min(1, device.battery)) : 1
  readonly property color tint: !known ? Color.accent : level <= 0.2 ? "#ff453a" : level <= 0.4 ? "#ff9f0a" : "#30d158"

  onRunningChanged: if (running) arrive()
  Component.onCompleted: if (running) arrive()
  function arrive() {
    if (Style.duration(1) === 0) { drawn = 1; pop.scale = 1; return }
    anim.restart()
  }
  ParallelAnimation {
    id: anim
    NumberAnimation { target: pop; property: "scale"; from: 0.4; to: 1; duration: Style.duration(520); easing.type: Easing.OutBack; easing.overshoot: 2 }
    SequentialAnimation {
      PropertyAction { target: root; property: "drawn"; value: 0 }
      PauseAnimation { duration: Style.duration(180) }
      NumberAnimation { target: root; property: "drawn"; to: 1; duration: Style.duration(900); easing.type: Easing.InOutCubic }
    }
  }

  Item {
    x: 18; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48
    Canvas {
      id: ring
      anchors.fill: parent
      property real sweep: root.drawn * root.level
      property color colour: root.tint
      onSweepChanged: requestPaint()
      onColourChanged: requestPaint()
      onPaint: {
        var c = getContext("2d")
        c.clearRect(0, 0, width, height)
        c.lineWidth = 3.5
        c.lineCap = "round"
        c.strokeStyle = "#2c2c2e"
        c.beginPath(); c.arc(24, 24, 21, 0, 2 * Math.PI); c.stroke()
        if (sweep <= 0) return
        c.strokeStyle = colour
        c.beginPath(); c.arc(24, 24, 21, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * sweep); c.stroke()
      }
    }
    PlainText { id: pop; anchors.centerIn: parent; font.pixelSize: 21; text: "󰋋" }
  }
  PlainText { x: 82; y: 17; width: parent.width - 100; elide: Text.ElideRight; font.bold: true; text: root.device ? root.device.name : "" }
  PlainText {
    x: 82; y: 39; font.pixelSize: 11; color: "#8e8e93"
    text: root.known ? "Connected · " + Math.round(root.level * 100) + "% battery" : "Connected"
  }
}
