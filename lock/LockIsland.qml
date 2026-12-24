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
  property double timerLength: 0
  readonly property bool animate: Style.duration(1) > 0
  readonly property bool singing: hasMedia && !!player && player.isPlaying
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
  Behavior on width { enabled: root.animate; SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.3 } }
  Behavior on height { enabled: root.animate; SpringAnimation { spring: 4.2; damping: 0.4; epsilon: 0.3 } }

  // Drops in when the screen locks, then breathes while music plays. This is
  // all decoration: none of it takes input or focus from the password field.
  transform: Translate { id: fall }
  Component.onCompleted: if (animate) enter.start()
  ParallelAnimation {
    id: enter
    NumberAnimation { target: fall; property: "y"; from: -26; to: 0; duration: Style.duration(520); easing.type: Easing.OutCubic }
    NumberAnimation { target: root; property: "scale"; from: 0.7; to: 1; duration: Style.duration(520); easing.type: Easing.OutBack; easing.overshoot: 0.8 }
    NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: Style.duration(300) }
  }
  Rectangle {
    id: halo
    anchors.fill: parent
    anchors.margins: -3
    radius: root.radius + 3
    color: "transparent"
    border.width: 3
    border.color: root.accent
    opacity: 0
    SequentialAnimation {
      running: root.singing && root.visible && root.animate
      loops: Animation.Infinite
      onRunningChanged: if (!running) halo.opacity = 0
      NumberAnimation { target: halo; property: "opacity"; from: 0.06; to: 0.34; duration: Style.duration(1400); easing.type: Easing.InOutSine }
      NumberAnimation { target: halo; property: "opacity"; to: 0.06; duration: Style.duration(1400); easing.type: Easing.InOutSine }
    }
  }

  // A green wave when the charger goes in.
  property real wave: 1
  Connections {
    target: UPower
    function onOnBatteryChanged() { if (!UPower.onBattery && root.animate) surge.restart() }
  }
  NumberAnimation { id: surge; target: root; property: "wave"; from: 0; to: 1; duration: Style.duration(1400); easing.type: Easing.InOutSine }
  ClippingRectangle {
    anchors.fill: parent
    anchors.margins: 1
    radius: root.radius
    color: "transparent"
    visible: root.wave < 1
    Rectangle {
      height: parent.height
      width: parent.width * 0.7
      x: -width + (parent.width + width) * root.wave
      opacity: Math.min(1, (1 - root.wave) * 3)
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: "#0030d158" }
        GradientStop { position: 0.75; color: "#8030d158" }
        GradientStop { position: 1; color: "#0030d158" }
      }
    }
  }

  FileView {
    path: Quickshell.env("HOME") + "/.local/state/island-timer.json"
    blockLoading: true
    printErrors: false
    onLoaded: {
      try {
        var t = JSON.parse(text())
        root.timerEnd = Number(t.end) || 0
        root.timerLength = Number(t.length) || 0
      } catch (e) {}
    }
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
    Behavior on scale { NumberAnimation { duration: Style.duration(90) } }
    MouseArea { id: area; anchors.fill: parent; anchors.margins: -8; onClicked: parent.pressed() }
  }

  Label {
    visible: !root.hasMedia
    anchors.centerIn: parent
    color: root.hasTimer ? "#ff9f0a" : "#ffffff"
    text: root.hasTimer ? "󰔛  " + root.remaining() : UPower.displayDevice.isPresent ? "󰁹 " + Math.round(UPower.displayDevice.percentage * 100) + "%" : "󰌾"
  }

  // time left, along the bottom edge
  Rectangle {
    visible: root.hasTimer && root.timerLength > 0
    anchors.bottom: parent.bottom; anchors.bottomMargin: 3
    anchors.horizontalCenter: parent.horizontalCenter
    width: (root.width - 2 * root.radius) * Math.max(0, Math.min(1, (root.timerEnd - root.now) / Math.max(1, root.timerLength)))
    height: 2; radius: 1
    color: "#ff9f0a"
    Behavior on width { enabled: root.animate; NumberAnimation { duration: Style.duration(500) } }
  }

  Item {
    visible: root.hasMedia
    anchors.fill: parent
    ClippingRectangle {
      id: art
      x: 16; y: 14; width: 56; height: 56; radius: 14; color: "#2c2c2e"
      Label { anchors.centerIn: parent; text: "󰎇"; color: "#8e8e93" }
      Image {
        anchors.fill: parent; asynchronous: true; sourceSize: Qt.size(112, 112); fillMode: Image.PreserveAspectCrop
        source: {
          var u = root.player ? String(root.player.trackArtUrl || "") : ""
          return u.indexOf("https://") === 0 || u.indexOf("file://") === 0 ? u : ""
        }
        // each new cover swells into place
        onStatusChanged: if (status === Image.Ready && root.animate) swap.restart()
        ParallelAnimation {
          id: swap
          NumberAnimation { target: art; property: "scale"; from: 0.82; to: 1; duration: Style.duration(360); easing.type: Easing.OutCubic }
          NumberAnimation { target: art; property: "opacity"; from: 0.3; to: 1; duration: Style.duration(360) }
        }
      }
      // a small equalizer in the corner; it does not read the audio
      Rectangle {
        visible: root.singing
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 4
        width: 22; height: 18; radius: 6
        color: "#b0000000"
        Row {
          anchors.centerIn: parent
          height: 12
          spacing: 2
          Repeater {
            model: 4
            Rectangle {
              id: stick
              required property int index
              property real level: [0.5, 0.9, 0.7, 0.4][index]
              anchors.verticalCenter: parent.verticalCenter
              width: 2.5; radius: 1.25
              height: Math.max(3, 12 * level)
              color: Qt.lighter(root.accent, 1.25)
              Behavior on level { NumberAnimation { duration: Style.duration(170); easing.type: Easing.InOutSine } }
              Timer {
                interval: 180 + stick.index * 27
                repeat: true
                running: root.singing && stick.visible && root.animate
                onTriggered: stick.level = 0.25 + Math.random() * 0.75
              }
            }
          }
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
