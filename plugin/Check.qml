import QtQuick
import QtQuick.Shapes
import qs.Commons

// A tick that draws itself, then throws a few sparks.
Item {
  id: root
  property bool running: false
  property color tint: "#30d158"
  property real t: 1
  property real burst: 1
  width: 18
  height: 18
  onRunningChanged: if (running && Style.duration(1) > 0) draw.restart()
  SequentialAnimation {
    id: draw
    PropertyAction { target: root; property: "burst"; value: 1 }
    NumberAnimation { target: root; property: "t"; from: 0; to: 1; duration: 380; easing.type: Easing.InOutCubic }
    NumberAnimation { target: root; property: "burst"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
  }
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: root.tint; strokeWidth: 2.5; fillColor: "transparent"
      capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
      startX: 3; startY: 9.5
      PathLine { x: 3 + 4 * Math.min(1, root.t / 0.35); y: 9.5 + 4 * Math.min(1, root.t / 0.35) }
      PathLine {
        x: 7 + 8 * Math.max(0, (root.t - 0.35) / 0.65)
        y: 13.5 - 9 * Math.max(0, (root.t - 0.35) / 0.65) + (root.t < 0.35 ? 4 * (root.t / 0.35 - 1) : 0)
      }
    }
  }
  Repeater {
    model: 7
    Rectangle {
      required property int index
      readonly property real angle: index * Math.PI * 2 / 7
      width: 2.5; height: 2.5; radius: 1.25
      color: index % 2 ? root.tint : "#ffffff"
      x: 8 + Math.cos(angle) * (6 + root.burst * 11)
      y: 8 + Math.sin(angle) * (6 + root.burst * 9)
      opacity: 1 - root.burst
    }
  }
}
