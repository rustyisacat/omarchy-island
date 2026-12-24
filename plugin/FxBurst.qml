import QtQuick

// A payoff: a bloom of light, two rings and a spray of droplets. Wider than it
// is tall, to suit a pill. progress runs 0 to 1; at either end it is hidden.
Item {
  id: root
  property real progress: 1
  property color tint: "white"
  property color spark: "white"
  readonly property bool live: progress > 0 && progress < 1
  readonly property real fade: 1 - progress
  width: 18
  height: 18

  FxGlow {
    visible: root.live
    anchors.centerIn: parent
    width: 14 + 34 * Math.min(1, root.progress * 1.8)
    tint: root.tint
    strength: 0.75 * root.fade
  }
  Repeater {
    model: 2
    Rectangle {
      required property int index
      // the second ring sets off a little later
      readonly property real p: Math.max(0, Math.min(1, (root.progress - index * 0.18) / (1 - index * 0.18)))
      visible: root.live && p > 0
      anchors.centerIn: parent
      width: 10 + (index ? 26 : 36) * p
      height: 10 + 14 * p
      radius: height / 2
      color: "transparent"
      border.width: 1.6 * (1 - p) + 0.4
      border.color: index ? root.spark : root.tint
      opacity: (1 - p) * (1 - p)
    }
  }
  Repeater {
    model: 12
    Rectangle {
      required property int index
      readonly property real angle: index * Math.PI / 6 + (index % 2 ? 0.2 : 0)
      readonly property real far: index % 3 === 0 ? 1 : index % 3 === 1 ? 0.72 : 0.86
      readonly property real travel: far * (1 - Math.pow(root.fade, 2))
      visible: root.live
      // stretched along the way it flies, rounding off as it slows
      width: 2.4 + 5 * root.fade * far
      height: 2.2
      radius: 1.1
      rotation: Math.atan2(Math.sin(angle) * 11, Math.cos(angle) * 27) * 180 / Math.PI
      color: index % 3 === 0 ? root.spark : index % 3 === 1 ? root.tint : Qt.lighter(root.tint, 1.6)
      x: root.width / 2 - width / 2 + Math.cos(angle) * (4 + 25 * travel)
      y: root.height / 2 - height / 2 + Math.sin(angle) * (4 + 8 * travel)
      opacity: Math.min(1, root.fade * 1.8)
    }
  }
}
