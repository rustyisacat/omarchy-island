import QtQuick
import qs.Commons

// Two rings spreading outwards, one after the other.
Item {
  id: root
  property bool running: false
  property int size: 10
  property color tint: "white"
  width: size
  height: size
  Repeater {
    model: 2
    Rectangle {
      id: ring
      required property int index
      anchors.centerIn: parent
      width: root.size; height: root.size; radius: width / 2
      color: "transparent"
      border.width: 1.5
      border.color: root.tint
      opacity: 0
      SequentialAnimation {
        running: root.running && Style.duration(1) > 0
        onRunningChanged: if (!running) ring.opacity = 0
        PauseAnimation { duration: ring.index * 550 }
        SequentialAnimation {
          loops: Animation.Infinite
          ParallelAnimation {
            NumberAnimation { target: ring; property: "scale"; from: 0.6; to: 2.2; duration: 1100; easing.type: Easing.OutCubic }
            NumberAnimation { target: ring; property: "opacity"; from: 0.8; to: 0; duration: 1100 }
          }
        }
      }
    }
  }
}
