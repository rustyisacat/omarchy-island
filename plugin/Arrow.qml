import QtQuick
import qs.Commons

// An arrow that keeps falling into its tray, which lights up as it lands.
Item {
  id: root
  property bool running: false
  property color tint: "white"
  readonly property bool active: running && visible && Style.duration(1) > 0
  property real splash: 0
  width: 16
  height: 16
  clip: true
  onActiveChanged: if (!active) { fall.stop(); head.y = 0; head.opacity = 1; splash = 0 }
  else fall.restart()
  Component.onCompleted: if (active) fall.restart()
  FxGlow {
    width: 18; height: 10
    x: -1; y: root.height - 6
    tint: root.tint
    strength: 0.8 * root.splash
    visible: root.splash > 0
  }
  PlainText {
    id: head
    width: parent.width
    horizontalAlignment: Text.AlignHCenter
    text: "󰁅"
    font.pixelSize: 13
    color: root.tint
  }
  Rectangle {
    anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
    width: 10 + 4 * root.splash; height: 2; radius: 1
    color: Qt.lighter(root.tint, 1 + 0.4 * root.splash)
  }
  SequentialAnimation {
    id: fall
    loops: Animation.Infinite
    ParallelAnimation {
      NumberAnimation { target: head; property: "y"; from: -12; to: 0; duration: Style.duration(420); easing.type: Easing.OutCubic }
      NumberAnimation { target: head; property: "opacity"; from: 0; to: 1; duration: Style.duration(240) }
    }
    PauseAnimation { duration: Style.duration(160) }
    ParallelAnimation {
      NumberAnimation { target: head; property: "y"; to: 9; duration: Style.duration(260); easing.type: Easing.InCubic }
      NumberAnimation { target: head; property: "opacity"; to: 0; duration: Style.duration(260); easing.type: Easing.InQuad }
    }
    NumberAnimation { target: root; property: "splash"; from: 1; to: 0; duration: Style.duration(320); easing.type: Easing.OutQuad }
  }
}
