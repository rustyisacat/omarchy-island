import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import qs.Commons

// The island on the lock screen: music and a running timer. No notification
// text and no files, since anyone can read a locked screen.
Rectangle {
  id: root

  readonly property var player: {
    var list = Mpris.players.values
    for (var i = 0; i < list.length; i++) if (list[i].isPlaying) return list[i]
    for (var j = 0; j < list.length; j++) if (list[j].trackTitle) return list[j]
    return null
  }
  property bool mediaOff: false
  readonly property bool hasMedia: !mediaOff && !!player && !!player.trackTitle
  property double now: Date.now()
  property double timerEnd: 0
  readonly property bool hasTimer: timerEnd > now

  width: hasMedia ? 400 : hasTimer ? 180 : 130
  height: hasMedia ? (hasTimer ? 112 : 84) : 34
  radius: Math.min(height / 2, 30)
  property string look: "black"
  readonly property color accent: Color.accent
  color: look === "glass" ? "#8c0e0e12" : look === "theme" ? Qt.tint("#000000", Qt.rgba(accent.r, accent.g, accent.b, 0.24)) : "#000000"
  border.width: 1
  border.color: look === "glass" ? "#66ffffff" : look === "theme" ? Qt.rgba(accent.r, accent.g, accent.b, 0.75) : "#1fffffff"
  FileView {
    path: Quickshell.env("HOME") + "/.local/state/island-settings.json"
    blockLoading: true
    printErrors: false
    onLoaded: {
      try {
        var d = JSON.parse(text())
        root.look = String(d.theme || "black")
        root.mediaOff = Array.isArray(d.disable) && d.disable.indexOf("media") >= 0
      } catch (e) {}
    }
  }
  Behavior on width { SpringAnimation { spring: 4.2; damping: 0.32 } }
  Behavior on height { SpringAnimation { spring: 4.2; damping: 0.32 } }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/island-timer.json"
    blockLoading: true
    printErrors: false
    onLoaded: { try { root.timerEnd = Number(JSON.parse(text()).end) || 0 } catch (e) {} }
  }
  Timer { interval: 500; repeat: true; running: true; onTriggered: root.now = Date.now() }
  SystemClock { id: time; precision: SystemClock.Minutes }

  function remaining() {
    var s = Math.max(0, Math.round((timerEnd - now) / 1000))
    return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2)
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: "#ffffff"
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }
  component Control: Label {
    signal pressed()
    font.pixelSize: 22
    scale: area.pressed ? 0.8 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    MouseArea { id: area; anchors.fill: parent; anchors.margins: -8; onClicked: parent.pressed() }
  }

  Label {
    visible: !root.hasMedia
    anchors.centerIn: parent
    color: root.hasTimer ? "#ff9f0a" : "#ffffff"
    text: root.hasTimer ? "󰔛  " + root.remaining() : UPower.displayDevice.isPresent ? "󰁹 " + Math.round(UPower.displayDevice.percentage * 100) + "%" : "󰌾"
  }

  Item {
    visible: root.hasMedia
    anchors.fill: parent
    ClippingRectangle {
      x: 16; y: 14; width: 56; height: 56; radius: 14; color: "#2c2c2e"
      Label { anchors.centerIn: parent; text: "󰎇"; color: "#8e8e93" }
      Image {
        anchors.fill: parent; asynchronous: true; sourceSize: Qt.size(112, 112); fillMode: Image.PreserveAspectCrop
        source: {
          var u = root.player ? String(root.player.trackArtUrl || "") : ""
          return u.indexOf("https://") === 0 || u.indexOf("file://") === 0 ? u : ""
        }
      }
    }
    Label { x: 86; y: 20; width: 180; font.bold: true; text: root.player ? root.player.trackTitle : "" }
    Label { x: 86; y: 44; width: 180; color: "#8e8e93"; text: root.player ? root.player.trackArtist : "" }
    Row {
      anchors.right: parent.right; anchors.rightMargin: 22; y: 28; spacing: 22
      Control { text: "󰒮"; onPressed: if (root.player.canGoPrevious) root.player.previous() }
      Control { text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"; onPressed: if (root.player.canTogglePlaying) root.player.togglePlaying() }
      Control { text: "󰒭"; onPressed: if (root.player.canGoNext) root.player.next() }
    }
    Label { visible: root.hasTimer; anchors.horizontalCenter: parent.horizontalCenter; y: 84; color: "#ff9f0a"; text: "󰔛  " + root.remaining() }
  }
}
