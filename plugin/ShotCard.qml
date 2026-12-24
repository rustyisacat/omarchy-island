import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Commons

// A screenshot landing in the notch: drag it out, copy it, edit it or bin it.
Item {
  id: root
  property string path: ""
  property string url: ""
  property var editArgv: []
  property bool dragging: false
  signal finished()

  function arrive() { if (Style.duration(1) > 0) land.restart() }

  ParallelAnimation {
    id: land
    NumberAnimation { target: thumb; property: "scale"; from: 3.2; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
    NumberAnimation { target: fall; property: "y"; from: 120; to: 0; duration: 520; easing.type: Easing.OutCubic }
    NumberAnimation { target: thumb; property: "rotation"; from: -7; to: 0; duration: 520; easing.type: Easing.OutCubic }
    SequentialAnimation {
      PropertyAction { target: shine; property: "opacity"; value: 0.9 }
      NumberAnimation { target: shine; property: "opacity"; to: 0; duration: 600; easing.type: Easing.OutQuad }
    }
  }

  ClippingRectangle {
    id: thumb
    x: 14; y: 12; width: 116; height: 72; radius: 10; color: "#2c2c2e"
    transform: Translate { id: fall }
    Image { anchors.fill: parent; source: root.url; sourceSize: Qt.size(232, 144); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    Rectangle { id: shine; anchors.fill: parent; color: "#ffffff"; opacity: 0 }

    Drag.active: grab.drag.active
    Drag.dragType: Drag.Automatic
    Drag.supportedActions: Qt.CopyAction
    Drag.mimeData: ({ "text/uri-list": root.url + "\r\n" })
    Drag.onDragStarted: root.dragging = true
    Drag.onDragFinished: function(action) { root.dragging = false; if (action !== Qt.IgnoreAction) root.finished() }
    Item { id: ghost }
    MouseArea { id: grab; anchors.fill: parent; drag.target: ghost; onClicked: { Quickshell.execDetached(["xdg-open", root.path]); root.finished() } }
  }

  PlainText { x: 144; y: 16; font.bold: true; text: "Screenshot" }
  Row {
    x: 144; y: 46; spacing: 8
    Repeater {
      model: ["Copy", "Edit", "Delete"]
      Rectangle {
        id: button
        required property string modelData
        width: 68; height: 28; radius: 14
        visible: modelData !== "Edit" || root.editArgv.length > 0
        color: area.containsMouse ? "#3a3a3c" : "#1c1c1e"
        scale: area.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: Style.duration(90) } }
        PlainText { anchors.centerIn: parent; text: button.modelData; color: button.modelData === "Delete" ? "#ff453a" : "#ffffff" }
        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          onClicked: {
            if (button.modelData === "Copy") Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", root.path])
            else if (button.modelData === "Edit") Quickshell.execDetached(root.editArgv)
            else Quickshell.execDetached(["gio", "trash", "--", root.path])
            root.finished()
          }
        }
      }
    }
  }
}
