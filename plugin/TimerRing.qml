import QtQuick
import QtQuick.Shapes
import qs.Commons

// Drains as the time runs out, led by a bead of light that beats faster to the
// eye in the last tenth.
Item {
  id: root
  property real remaining: 1
  property color tint: "#ff9f0a"
  property real shown: Math.max(0.001, Math.min(1, remaining))
  Behavior on shown { NumberAnimation { duration: Style.duration(400); easing.type: Easing.OutCubic } }
  readonly property bool ending: remaining > 0 && remaining <= 0.1
  readonly property real head: (-90 + 360 * shown) * Math.PI / 180
  width: 16
  height: 16
  FxGlow {
    id: aura
    anchors.centerIn: parent
    width: 24
    tint: root.tint
    strength: 0.5
    opacity: 0
    SequentialAnimation {
      running: root.ending && root.visible && Style.duration(1) > 0
      loops: Animation.Infinite
      onRunningChanged: if (!running) aura.opacity = 0
      NumberAnimation { target: aura; property: "opacity"; from: 0.2; to: 1; duration: Style.duration(380); easing.type: Easing.InOutSine }
      NumberAnimation { target: aura; property: "opacity"; to: 0.2; duration: Style.duration(520); easing.type: Easing.InOutSine }
    }
  }
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: Qt.alpha(root.tint, 0.3); strokeWidth: 3; fillColor: "transparent"
      PathAngleArc { centerX: 8; centerY: 8; radiusX: 6; radiusY: 6; startAngle: 0; sweepAngle: 360 }
    }
    ShapePath {
      strokeColor: root.tint; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
      PathAngleArc { centerX: 8; centerY: 8; radiusX: 6; radiusY: 6; startAngle: -90; sweepAngle: 360 * root.shown }
    }
  }
  FxGlow {
    width: 9
    x: 8 + Math.cos(root.head) * 6 - width / 2
    y: 8 + Math.sin(root.head) * 6 - height / 2
    tint: "#ffffff"
    strength: 0.9
  }
}
