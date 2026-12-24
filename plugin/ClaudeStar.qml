import QtQuick
import qs.Commons

// Blooms and folds while Claude works; knocks twice when it needs you.
Item {
  id: root
  property bool busy: false
  property bool knocking: false
  property color tint: "#d97757"
  property int size: 16
  width: size + 4
  height: size + 4

  readonly property var frames: ["·", "✢", "✳", "✶", "✻", "✽", "✻", "✶", "✳", "✢"]
  property int frame: 4
  Timer {
    interval: 130; repeat: true
    running: root.busy && root.visible && Style.duration(1) > 0
    onTriggered: root.frame = (root.frame + 1) % root.frames.length
    onRunningChanged: if (!running) root.frame = 4
  }

  Ripple { anchors.centerIn: parent; size: root.size; tint: root.tint; running: root.knocking && root.visible }
  PlainText {
    id: star
    anchors.centerIn: parent
    horizontalAlignment: Text.AlignHCenter
    text: root.frames[root.frame]
    font.pixelSize: root.size
    color: root.tint
    transform: Translate { id: nudge }
    SequentialAnimation {
      running: root.knocking && root.visible && Style.duration(1) > 0
      loops: Animation.Infinite
      onRunningChanged: if (!running) nudge.y = 0
      NumberAnimation { target: nudge; property: "y"; to: -4; duration: 90; easing.type: Easing.OutQuad }
      NumberAnimation { target: nudge; property: "y"; to: 0; duration: 90; easing.type: Easing.InQuad }
      NumberAnimation { target: nudge; property: "y"; to: -4; duration: 90; easing.type: Easing.OutQuad }
      NumberAnimation { target: nudge; property: "y"; to: 0; duration: 90; easing.type: Easing.InQuad }
      PauseAnimation { duration: 800 }
    }
  }
}
