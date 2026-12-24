import QtQuick
import qs.Commons

// One lyric line: dim underneath, lit from the left as it is sung, with a soft
// light where the singing is. New lines rise into place as the old one drifts up.
Item {
  id: root
  property string text: ""
  property real fraction: 0
  property color tint: "white"
  property int size: 12
  clip: true
  property string last: ""
  onTextChanged: {
    ghost.text = last
    last = text
    if (Style.duration(1) > 0) rise.restart()
  }
  Component.onCompleted: last = text

  PlainText {
    id: ghost
    width: parent.width
    height: parent.height
    horizontalAlignment: Text.AlignHCenter
    font.pixelSize: root.size
    minimumPixelSize: 9
    fontSizeMode: Text.HorizontalFit
    color: root.tint
    opacity: 0
  }
  FxGlow {
    width: 26; height: root.height
    x: under.x + under.width * root.fraction - width / 2
    y: stack.y
    tint: root.tint
    strength: 0.25
    visible: root.fraction > 0 && root.fraction < 1
  }

  Item {
    id: stack
    width: parent.width
    height: parent.height
    PlainText {
      id: under
      anchors.centerIn: parent
      width: Math.min(implicitWidth, root.width)
      height: parent.height
      font.pixelSize: root.size
      minimumPixelSize: 9
      fontSizeMode: Text.HorizontalFit
      color: "#6e6e73"
      text: root.text || "♪"
    }
    Item {
      x: under.x
      width: under.width * root.fraction
      height: parent.height
      clip: true
      PlainText {
        width: under.width
        height: parent.height
        font.pixelSize: root.size
        minimumPixelSize: 9
        fontSizeMode: Text.HorizontalFit
        color: root.tint
        text: under.text
      }
    }
  }
  ParallelAnimation {
    id: rise
    NumberAnimation { target: stack; property: "y"; from: root.height * 0.7; to: 0; duration: Style.duration(320); easing.type: Easing.OutCubic }
    NumberAnimation { target: stack; property: "opacity"; from: 0; to: 1; duration: Style.duration(240) }
    NumberAnimation { target: stack; property: "scale"; from: 0.92; to: 1; duration: Style.duration(320); easing.type: Easing.OutCubic }
    NumberAnimation { target: ghost; property: "y"; from: 0; to: -root.height * 0.7; duration: Style.duration(260); easing.type: Easing.OutCubic }
    NumberAnimation { target: ghost; property: "opacity"; from: 0.8; to: 0; duration: Style.duration(220) }
  }
}
