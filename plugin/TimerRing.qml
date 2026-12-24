import QtQuick
import QtQuick.Shapes

// Drains as the time runs out.
Item {
  id: root
  property real remaining: 1
  property color tint: "#ff9f0a"
  width: 16
  height: 16
  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: "#4dff9f0a"; strokeWidth: 3; fillColor: "transparent"
      PathAngleArc { centerX: 8; centerY: 8; radiusX: 6; radiusY: 6; startAngle: 0; sweepAngle: 360 }
    }
    ShapePath {
      strokeColor: root.tint; strokeWidth: 3; fillColor: "transparent"; capStyle: ShapePath.RoundCap
      PathAngleArc { centerX: 8; centerY: 8; radiusX: 6; radiusY: 6; startAngle: -90; sweepAngle: 360 * Math.max(0.001, Math.min(1, root.remaining)) }
    }
  }
}
