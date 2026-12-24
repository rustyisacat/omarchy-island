import QtQuick
import qs.Commons

// One ring leaving a rounded shape, for launching something. It only draws:
// nothing waits for it.
Item {
  id: root
  property color tint: "white"
  property real corner: 0
  property real t: 0
  visible: spread.running

  function play(left, top, w, h, r) {
    if (Style.duration(1) === 0) return
    x = left; y = top; width = w; height = h; corner = r
    spread.restart()
  }

  NumberAnimation { id: spread; target: root; property: "t"; from: 0; to: 1; duration: Style.duration(340); easing.type: Easing.OutCubic }

  Repeater {
    // a soft halo under a thin bright line
    model: [{ line: 7, strength: 0.22 }, { line: 1.5, strength: 0.85 }]
    Rectangle {
      required property var modelData
      readonly property real grow: root.t * 26 + modelData.line / 2
      anchors.fill: parent
      anchors.margins: -grow
      radius: root.corner + grow
      color: "transparent"
      border.width: modelData.line
      border.color: root.tint
      opacity: (1 - root.t) * modelData.strength
    }
  }
}
