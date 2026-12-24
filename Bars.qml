import QtQuick
import qs.Commons

// Decorative equalizer: it dances while music plays, it does not read the audio.
Row {
  id: root
  property bool playing: false
  property color tint: "white"
  readonly property bool lively: playing && visible && Style.duration(1) > 0
  // taller in the middle, like a voice
  readonly property var shape: [0.6, 0.85, 1, 0.8, 0.55]
  property var levels: shape
  property var falling: [false, false, false, false, false]
  property int tick: 0
  spacing: 2
  height: 14

  // One clock for all bars: every fourth step is a beat that lifts them
  // together, and in between each wanders on its own.
  Timer {
    interval: 120
    repeat: true
    running: root.lively
    onTriggered: {
      root.tick++
      var beat = root.tick % 4 === 0
      var next = [], down = []
      for (var i = 0; i < 5; i++) {
        var v = beat ? root.shape[i] * (0.8 + Math.random() * 0.2) : 0.2 + Math.random() * 0.7 * root.shape[i]
        next.push(v)
        down.push(v < root.levels[i])
      }
      root.falling = down
      root.levels = next
    }
  }
  Repeater {
    model: 5
    Rectangle {
      id: stick
      required property int index
      width: 3
      radius: 1.5
      anchors.verticalCenter: parent.verticalCenter
      height: Math.max(3, root.height * (root.playing ? root.levels[index] : 0.2))
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.lighter(root.tint, 1.5) }
        GradientStop { position: 0.5; color: root.tint }
        GradientStop { position: 1; color: Qt.lighter(root.tint, 1.5) }
      }
      // up quickly, down slowly, like liquid
      Behavior on height {
        NumberAnimation {
          duration: Style.duration(root.falling[stick.index] ? 260 : 110)
          easing.type: root.falling[stick.index] ? Easing.InOutSine : Easing.OutCubic
        }
      }
      Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        z: -1
        radius: width / 2
        color: root.tint
        opacity: root.playing ? 0.16 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(300) } }
      }
    }
  }
}
