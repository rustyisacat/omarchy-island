import QtQuick
import Quickshell.Widgets

// A band of light gliding once across a pill. progress runs 0 to 1; at either
// end nothing is drawn.
ClippingRectangle {
  id: root
  property real progress: 1
  property color tint: "white"
  property real strength: 0.34
  color: "transparent"
  radius: height / 2
  visible: progress > 0 && progress < 1
  Rectangle {
    width: Math.max(48, root.width * 0.45)
    height: root.height
    x: -width + (root.width + width) * root.progress
    opacity: Math.min(1, (1 - root.progress) * 2.5)
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: Qt.alpha(root.tint, 0) }
      GradientStop { position: 0.6; color: Qt.alpha(root.tint, root.strength) }
      GradientStop { position: 0.72; color: Qt.rgba(1, 1, 1, root.strength * 0.7) }
      GradientStop { position: 1; color: Qt.alpha(root.tint, 0) }
    }
  }
}
