import QtQuick
import qs.Commons

// An arrow that keeps falling into its tray.
Item {
  id: root
  property bool running: false
  property color tint: "white"
  width: 16
  height: 16
  clip: true
  PlainText {
    id: head
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    text: "󰁅"
    font.pixelSize: 13
    color: root.tint
    SequentialAnimation on y {
      running: root.running && Style.duration(1) > 0
      loops: Animation.Infinite
      NumberAnimation { from: -12; to: 0; duration: 420; easing.type: Easing.OutQuad }
      PauseAnimation { duration: 220 }
      NumberAnimation { to: 14; duration: 260; easing.type: Easing.InQuad }
    }
  }
  Rectangle { anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; width: 10; height: 2; radius: 1; color: root.tint }
}
