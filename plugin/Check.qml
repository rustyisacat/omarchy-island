import QtQuick
import QtQuick.Shapes
import qs.Commons

// A tick that draws itself, then bursts: light, rings, droplets, and a sheen
// that runs across the pill.
Item {
  id: root
  property bool running: false
  property color tint: "#30d158"
  property real t: 1
  property real burst: 1
  width: 18
  height: 18
  onRunningChanged: {
    if (running && Style.duration(1) > 0) draw.restart()
    else { draw.stop(); t = 1; burst = 1; disc.scale = 1 }
  }
  SequentialAnimation {
    id: draw
    PropertyAction { target: root; property: "burst"; value: 0 }
    NumberAnimation { target: root; property: "t"; from: 0; to: 1; duration: Style.duration(340); easing.type: Easing.InOutCubic }
    ParallelAnimation {
      NumberAnimation { target: root; property: "burst"; from: 0; to: 1; duration: Style.duration(900); easing.type: Easing.OutQuad }
      SequentialAnimation {
        NumberAnimation { target: disc; property: "scale"; to: 1.3; duration: Style.duration(130); easing.type: Easing.OutQuad }
        NumberAnimation { target: disc; property: "scale"; to: 1; duration: Style.duration(320); easing.type: Easing.OutCubic }
      }
    }
  }
  FxSweep {
    x: 1 - root.x; y: 1 - root.y
    width: root.parent ? root.parent.width - 2 : 0
    height: root.parent ? root.parent.height - 2 : 0
    progress: root.burst
    tint: Color.accent
  }
  FxBurst { anchors.fill: parent; progress: root.burst; tint: root.tint; spark: Color.accent }
  Item {
    id: disc
    anchors.fill: parent
    Rectangle { anchors.fill: parent; radius: width / 2; color: Qt.alpha(root.tint, 0.2 * root.t) }
    Shape {
      anchors.fill: parent
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: root.tint; strokeWidth: 2.5; fillColor: "transparent"
        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        startX: 4; startY: 9.5
        PathLine { x: 4 + 3.5 * Math.min(1, root.t / 0.35); y: 9.5 + 3.5 * Math.min(1, root.t / 0.35) }
        PathLine {
          x: root.t < 0.35 ? 4 + 3.5 * root.t / 0.35 : 7.5 + 7 * (root.t - 0.35) / 0.65
          y: root.t < 0.35 ? 9.5 + 3.5 * root.t / 0.35 : 13 - 7.5 * (root.t - 0.35) / 0.65
        }
      }
    }
  }
}
