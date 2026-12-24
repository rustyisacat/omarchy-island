import QtQuick
import qs.Commons

// Swings from the top and settles, like a struck bell.
PlainText {
  id: root
  property bool running: false
  property var trigger
  horizontalAlignment: Text.AlignHCenter
  text: "󰂚"
  transformOrigin: Item.Top
  onRunningChanged: ring()
  onTriggerChanged: ring()
  function ring() { if (running && Style.duration(1) > 0) swing.restart() }
  SequentialAnimation {
    id: swing
    NumberAnimation { target: root; property: "rotation"; to: 32; duration: 90; easing.type: Easing.OutSine }
    NumberAnimation { target: root; property: "rotation"; to: -26; duration: 150; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 18; duration: 140; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: -11; duration: 130; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 5; duration: 120; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "rotation"; to: 0; duration: 110; easing.type: Easing.InOutSine }
  }
}
