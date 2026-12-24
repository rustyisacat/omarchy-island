import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Commons

// A screenshot landing in the notch: drag it out, copy it, edit it or bin it.
Item {
  id: root
  property string path: ""
  property string url: ""
  property var editArgv: []
  property bool dragging: false
  property bool extras: true     // Copy text and To phone
  signal finished()
  signal said(string icon, string text)

  // Reads the words in the picture onto the clipboard, on this machine.
  Process {
    id: reader
    command: ["bash", "-c", 't=$(tesseract "$1" - -l eng 2>/dev/null); [[ -n ${t//[[:space:]]/} ]] || exit 4; printf %s "$t" | wl-copy >/dev/null 2>&1; wc -w <<<"$t"', "bash", root.path]
    stdout: StdioCollector { id: words }
    onExited: function(code) { if (code === 0) root.said("󰅌", "Copied " + words.text.trim() + " words"); else root.said("󰀪", "No text in that picture") }
  }

  // 0 to 1 as the shot lands: drives the light and the staggered controls.
  property real reveal: 1
  property real bloom: 1
  property real glint: 1
  function arrive() {
    if (Style.duration(1) > 0) land.restart()
    else land.complete()
  }
  // 0 to 1 for the nth thing to slide in after the picture.
  function step(n) { return Math.max(0, Math.min(1, (reveal - 0.12 * n) / 0.5)) }

  ParallelAnimation {
    id: land
    NumberAnimation { target: thumb; property: "scale"; from: 3.2; to: 1; duration: Style.duration(540); easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    NumberAnimation { target: fall; property: "y"; from: 120; to: 0; duration: Style.duration(540); easing.type: Easing.OutCubic }
    NumberAnimation { target: thumb; property: "rotation"; from: -7; to: 0; duration: Style.duration(540); easing.type: Easing.OutCubic }
    SequentialAnimation {
      PropertyAction { target: shine; property: "opacity"; value: 0.95 }
      NumberAnimation { target: shine; property: "opacity"; to: 0; duration: Style.duration(520); easing.type: Easing.OutQuad }
    }
    SequentialAnimation {
      PropertyAction { target: root; property: "bloom"; value: 0 }
      PauseAnimation { duration: Style.duration(330) }
      NumberAnimation { target: root; property: "bloom"; from: 0; to: 1; duration: Style.duration(900); easing.type: Easing.OutQuad }
    }
    SequentialAnimation {
      PropertyAction { target: root; property: "glint"; value: 0 }
      PauseAnimation { duration: Style.duration(420) }
      NumberAnimation { target: root; property: "glint"; from: 0; to: 1; duration: Style.duration(620); easing.type: Easing.InOutSine }
    }
    NumberAnimation { target: root; property: "reveal"; from: 0; to: 1; duration: Style.duration(620); easing.type: Easing.OutQuad }
  }

  FxSweep { anchors.fill: parent; anchors.margins: 2; radius: 28; progress: root.bloom; tint: Color.accent; strength: 0.2 }
  // light thrown where the picture lands
  FxGlow {
    x: thumb.x + thumb.width / 2 - width / 2
    y: thumb.y + thumb.height / 2 - height / 2
    width: 130 + 90 * root.bloom; height: 90 + 50 * root.bloom
    tint: Color.accent
    strength: 0.7 * (1 - root.bloom)
    visible: root.bloom > 0 && root.bloom < 1
  }
  Rectangle {
    readonly property real grow: 14 * root.bloom
    x: thumb.x - grow; y: thumb.y - grow
    width: thumb.width + 2 * grow; height: thumb.height + 2 * grow
    radius: thumb.radius + grow
    color: "transparent"
    border.width: 2
    border.color: Color.accent
    opacity: 0.8 * (1 - root.bloom)
    visible: root.bloom > 0 && root.bloom < 1
  }

  ClippingRectangle {
    id: thumb
    x: 14; y: 12; width: 116; height: 72; radius: 10; color: "#2c2c2e"
    transform: Translate { id: fall }
    Image { anchors.fill: parent; source: root.url; sourceSize: Qt.size(232, 144); fillMode: Image.PreserveAspectCrop; asynchronous: true }
    Rectangle { id: shine; anchors.fill: parent; color: "#ffffff"; opacity: 0 }
    // a slanted glint over the glass, and a lit rim that stays
    Rectangle {
      width: 34; height: parent.height * 2
      y: -parent.height / 2
      x: -60 + (parent.width + 90) * root.glint
      rotation: 20
      visible: root.glint > 0 && root.glint < 1
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#00ffffff" }
        GradientStop { position: 0.5; color: "#80ffffff" }
        GradientStop { position: 1; color: "#00ffffff" }
      }
    }
    Rectangle {
      anchors.fill: parent; radius: thumb.radius; color: "transparent"
      border.width: 1; border.color: Qt.alpha(Color.accent, 0.55)
    }

    Drag.active: grab.drag.active
    Drag.dragType: Drag.Automatic
    Drag.supportedActions: Qt.CopyAction
    Drag.mimeData: ({ "text/uri-list": root.url + "\r\n" })
    Drag.onDragStarted: root.dragging = true
    Drag.onDragFinished: function(action) { root.dragging = false; if (action !== Qt.IgnoreAction) root.finished() }
    Item { id: ghost }
    MouseArea { id: grab; anchors.fill: parent; drag.target: ghost; onClicked: { Quickshell.execDetached(["xdg-open", root.path]); root.finished() } }
  }

  PlainText {
    x: 144 + 14 * (1 - root.step(0)); y: 16; font.bold: true; text: "Screenshot"
    opacity: root.step(0)
  }
  Row {
    x: 144; y: 46; spacing: 6
    Repeater {
      model: ["Copy", "Copy text", "To phone", "Edit", "Delete"]
      Rectangle {
        id: button
        required property string modelData
        required property int index
        // Only the look slides in: the button takes clicks from the start.
        opacity: root.step(index + 1)
        transform: Translate { y: 12 * (1 - root.step(button.index + 1)) }
        width: label.implicitWidth + 20; height: 28; radius: 14
        visible: modelData === "Edit" ? root.editArgv.length > 0 : root.extras || (modelData !== "Copy text" && modelData !== "To phone")
        color: area.containsMouse ? "#3a3a3c" : "#1c1c1e"
        scale: area.pressed ? 0.9 : 1
        Behavior on scale { NumberAnimation { duration: Style.duration(90) } }
        PlainText { id: label; anchors.centerIn: parent; text: button.modelData; color: button.modelData === "Delete" ? "#ff453a" : "#ffffff" }
        MouseArea {
          id: area
          anchors.fill: parent
          hoverEnabled: true
          onClicked: {
            if (button.modelData === "Copy") Quickshell.execDetached(["sh", "-c", 'wl-copy -t image/png < "$1"', "sh", root.path])
            else if (button.modelData === "Copy text") reader.running = true
            else if (button.modelData === "To phone") Quickshell.execDetached(["omarchy-menu-share", "file", root.path])
            else if (button.modelData === "Edit") Quickshell.execDetached(root.editArgv)
            else Quickshell.execDetached(["gio", "trash", "--", root.path])
            root.finished()
          }
        }
      }
    }
  }
}
