import QtQuick
import qs.Commons

// Blooms, turns and glows while Claude works; knocks twice when it needs you.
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
  readonly property bool working: busy && visible && Style.duration(1) > 0
  Timer {
    interval: 130; repeat: true
    running: root.working
    onTriggered: root.frame = (root.frame + 1) % root.frames.length
    onRunningChanged: if (!running) root.frame = 4
  }

  FxGlow {
    id: aura
    anchors.centerIn: parent
    width: root.size * 1.7
    tint: root.tint
    strength: 0.5
    opacity: 0
    SequentialAnimation {
      running: (root.busy || root.knocking) && root.visible && Style.duration(1) > 0
      loops: Animation.Infinite
      onRunningChanged: if (!running) { aura.opacity = 0; aura.scale = 1 }
      ParallelAnimation {
        NumberAnimation { target: aura; property: "opacity"; from: 0.3; to: 1; duration: Style.duration(650); easing.type: Easing.InOutSine }
        NumberAnimation { target: aura; property: "scale"; from: 0.8; to: 1.15; duration: Style.duration(650); easing.type: Easing.InOutSine }
      }
      ParallelAnimation {
        NumberAnimation { target: aura; property: "opacity"; to: 0.3; duration: Style.duration(650); easing.type: Easing.InOutSine }
        NumberAnimation { target: aura; property: "scale"; to: 0.8; duration: Style.duration(650); easing.type: Easing.InOutSine }
      }
    }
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
    NumberAnimation on rotation {
      running: root.working
      loops: Animation.Infinite
      from: 0; to: 360; duration: Style.duration(5200)
      onRunningChanged: if (!running) star.rotation = 0
    }
    SequentialAnimation {
      running: root.knocking && root.visible && Style.duration(1) > 0
      loops: Animation.Infinite
      onRunningChanged: if (!running) nudge.y = 0
      NumberAnimation { target: nudge; property: "y"; to: -4; duration: Style.duration(90); easing.type: Easing.OutQuad }
      NumberAnimation { target: nudge; property: "y"; to: 0; duration: Style.duration(90); easing.type: Easing.InQuad }
      NumberAnimation { target: nudge; property: "y"; to: -4; duration: Style.duration(90); easing.type: Easing.OutQuad }
      NumberAnimation { target: nudge; property: "y"; to: 0; duration: Style.duration(90); easing.type: Easing.InQuad }
      PauseAnimation { duration: Style.duration(800) }
    }
  }
}
