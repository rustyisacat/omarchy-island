import QtQuick
import qs.Commons

// One lyric line: dim underneath, lit from the left as it is sung. New lines
// rise into place.
Item {
  id: root
  property string text: ""
  property real fraction: 0
  property color tint: "white"
  property int size: 12
  clip: true
  onTextChanged: if (Style.duration(1) > 0) rise.restart()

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
    NumberAnimation { target: stack; property: "y"; from: root.height * 0.7; to: 0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    NumberAnimation { target: stack; property: "opacity"; from: 0; to: 1; duration: 200 }
  }
}
