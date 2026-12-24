import QtQuick
import qs.Commons

// Swings from the top and settles, like a struck bell, inside a swell of light.
// For a finished timer it also bursts.
PlainText {
  id: root
  property bool running: false
  property var trigger
  readonly property bool alarm: !!trigger && trigger.kind === "alarm"
  property real burst: 1
  property real glow: 0
  horizontalAlignment: Text.AlignHCenter
  text: "󰂚"
  transformOrigin: Item.Top
  onRunningChanged: ring()
  onTriggerChanged: ring()
  function ring() {
    if (running && Style.duration(1) > 0) { swing.restart(); light.restart() }
    else if (!running) { swing.stop(); light.stop(); rotation = 0; burst = 1; glow = 0 }
  }
  SequentialAnimation {
    id: swing
    NumberAnimation { target: root; property: "rotation"; to: 32; duration: Style.duration(90); easing.type: Easing.OutSine }
    NumberAnimation { target: root; property: "rotation"; to: -26; duration: Style.duration(150); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 18; duration: Style.duration(140); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: -11; duration: Style.duration(130); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 5; duration: Style.duration(120); easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 0; duration: Style.duration(110); easing.type: Easing.InOutSine }
  }
  ParallelAnimation {
    id: light
    NumberAnimation { target: root; property: "burst"; from: 0; to: root.alarm ? 1 : 0; duration: root.alarm ? Style.duration(1100) : 0; easing.type: Easing.OutQuad }
    SequentialAnimation {
      NumberAnimation { target: root; property: "glow"; from: 0; to: 1; duration: Style.duration(160); easing.type: Easing.OutQuad }
      NumberAnimation { target: root; property: "glow"; to: 0; duration: Style.duration(640); easing.type: Easing.InOutSine }
    }
    onStopped: root.burst = 1
  }
  // These sit beside the bell, not inside it, so they do not swing with it.
  FxGlow {
    parent: root.parent
    anchors.centerIn: root
    z: -1
    width: 30
    visible: root.visible && root.glow > 0
    tint: root.color
    strength: 0.5 * root.glow
  }
  FxBurst {
    parent: root.parent
    anchors.centerIn: root
    z: -1
    visible: root.visible && root.alarm
    progress: root.alarm ? root.burst : 1
    tint: root.color
    spark: Color.accent
  }
  FxSweep {
    parent: root.parent
    x: 1; y: 1
    z: -1
    width: parent ? parent.width - 2 : 0
    height: parent ? parent.height - 2 : 0
    visible: root.visible && root.alarm && progress > 0 && progress < 1
    progress: root.alarm ? root.burst : 1
    tint: Color.accent
  }
}
