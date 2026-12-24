import QtQuick
import qs.Commons

// Rings spreading outwards, one after another, like drops on water.
Item {
  id: root
  property bool running: false
  property int size: 10
  property color tint: "white"
  readonly property bool active: running && visible && Style.duration(1) > 0
  width: size
  height: size
  FxGlow {
    id: core
    anchors.centerIn: parent
    width: root.size * 2.6
    tint: root.tint
    strength: 0.45
    opacity: 0
    SequentialAnimation {
      running: root.active
      loops: Animation.Infinite
      onRunningChanged: if (!running) core.opacity = 0
      NumberAnimation { target: core; property: "opacity"; from: 0.35; to: 1; duration: Style.duration(750); easing.type: Easing.InOutSine }
      NumberAnimation { target: core; property: "opacity"; to: 0.35; duration: Style.duration(750); easing.type: Easing.InOutSine }
    }
  }
  Repeater {
    model: 3
    Rectangle {
      id: ring
      required property int index
      anchors.centerIn: parent
      width: root.size; height: root.size; radius: width / 2
      color: "transparent"
      border.width: 1.3
      border.color: root.tint
      opacity: 0
      SequentialAnimation {
        running: root.active
        onRunningChanged: if (!running) ring.opacity = 0
        PauseAnimation { duration: ring.index * Style.duration(500) }
        SequentialAnimation {
          loops: Animation.Infinite
          ParallelAnimation {
            NumberAnimation { target: ring; property: "scale"; from: 0.7; to: 2.3; duration: Style.duration(1500); easing.type: Easing.OutCubic }
            NumberAnimation { target: ring; property: "opacity"; from: 0.75; to: 0; duration: Style.duration(1500); easing.type: Easing.OutSine }
          }
        }
      }
    }
  }
}
