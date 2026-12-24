import QtQuick

// Decorative equalizer: it dances while music plays, it does not read the audio.
Row {
  id: root
  property bool playing: false
  property color tint: "white"
  spacing: 2
  height: 14
  Repeater {
    model: 4
    Rectangle {
      id: stick
      required property int index
      property real level: 0.25
      width: 3
      radius: 1.5
      color: root.tint
      anchors.verticalCenter: parent.verticalCenter
      height: Math.max(3, root.height * (root.playing ? level : 0.2))
      Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.InOutSine } }
      Timer {
        interval: 150 + stick.index * 23
        repeat: true
        running: root.playing && root.visible
        onTriggered: stick.level = 0.25 + Math.random() * 0.75
      }
    }
  }
}
