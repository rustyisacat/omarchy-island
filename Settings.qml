import QtQuick
import qs.Commons

// Every feature on a switch, and the island's look.
Item {
  id: root
  property var disabled: []
  property string theme: "black"
  property color accent: "white"
  signal toggle(string feature)
  signal pick(string theme)
  signal closed()

  readonly property var features: [
    ["media", "Music"], ["lyrics", "Lyrics"], ["popups", "Volume popups"], ["notifications", "Notifications"],
    ["screenshots", "Screenshots"], ["shelf", "Drop shelf"], ["search", "Search"], ["claude", "Claude status"],
    ["recording", "Recording"], ["charging", "Charging"], ["battery", "Low battery"], ["bluetooth", "Bluetooth"],
    ["privacy", "Mic & camera dots"], ["drives", "USB drives"], ["downloads", "Downloads"],
    ["micapps", "Mic & camera names"], ["terminal", "Terminal commands"], ["urgent", "Urgent alarm"],
    ["headset", "Headphone card"], ["capslock", "Caps Lock"], ["unplug", "Unplug drain"],
    ["qr", "QR share & scan"], ["phone", "Drop to phone"], ["shotextras", "Screenshot extras"],
    ["stopbutton", "Record stop button"], ["sudo", "Sudo button"]
  ]

  PlainText { x: 22; y: 14; font.bold: true; font.pixelSize: Style.font.subtitle; text: "Island settings" }
  Rectangle {
    anchors.right: parent.right; anchors.rightMargin: 14; y: 12
    width: 26; height: 26; radius: 13
    color: shut.containsMouse ? "#48484a" : "#2c2c2e"
    PlainText { anchors.centerIn: parent; text: "󰅖"; font.pixelSize: 11 }
    MouseArea { id: shut; anchors.fill: parent; hoverEnabled: true; onClicked: root.closed() }
  }

  Grid {
    x: 16; y: 46; columns: 3; columnSpacing: 8; rowSpacing: 2
    Repeater {
      model: root.features
      Item {
        id: row
        required property var modelData
        readonly property bool on: root.disabled.indexOf(modelData[0]) < 0
        width: 184; height: 27
        PlainText { x: 6; anchors.verticalCenter: parent.verticalCenter; width: 140; text: row.modelData[1]; color: row.on ? "#ffffff" : "#8e8e93" }
        Rectangle {
          anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter
          width: 32; height: 18; radius: 9
          color: row.on ? root.accent : "#48484a"
          Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          Rectangle {
            y: 2; x: row.on ? 16 : 2; height: 14; radius: 7
            width: flip.pressed ? 18 : 14
            color: "#ffffff"
            Behavior on x { enabled: Style.duration(1) > 0; SpringAnimation { spring: 5; damping: 0.3 } }
          }
        }
        MouseArea { id: flip; anchors.fill: parent; onClicked: root.toggle(row.modelData[0]) }
      }
    }
  }

  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    y: 328; spacing: 8
    Repeater {
      model: [["black", "Black"], ["glass", "Glass"], ["theme", "Theme"]]
      Rectangle {
        required property var modelData
        width: 96; height: 30; radius: 15
        color: root.theme === modelData[0] ? "#48484a" : "#1c1c1e"
        border.width: root.theme === modelData[0] ? 1.5 : 0
        border.color: root.accent
        scale: choose.pressed ? 0.93 : 1
        PlainText { anchors.centerIn: parent; text: parent.modelData[1] }
        MouseArea { id: choose; anchors.fill: parent; onClicked: root.pick(parent.modelData[0]) }
      }
    }
  }
}
