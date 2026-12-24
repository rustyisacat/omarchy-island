import QtQuick
import QtQuick.Shapes

// A soft round light, brightest in the middle.
Shape {
  id: root
  property color tint: "white"
  property real strength: 0.6
  width: 24
  height: width
  ShapePath {
    strokeColor: "transparent"
    fillGradient: RadialGradient {
      centerX: root.width / 2; centerY: root.height / 2; centerRadius: Math.max(1, root.width / 2)
      focalX: centerX; focalY: centerY
      GradientStop { position: 0; color: Qt.alpha(root.tint, root.strength) }
      GradientStop { position: 0.45; color: Qt.alpha(root.tint, root.strength * 0.45) }
      GradientStop { position: 1; color: Qt.alpha(root.tint, 0) }
    }
    PathAngleArc {
      centerX: root.width / 2; centerY: root.height / 2
      radiusX: root.width / 2; radiusY: root.height / 2
      startAngle: 0; sweepAngle: 360
    }
  }
}
