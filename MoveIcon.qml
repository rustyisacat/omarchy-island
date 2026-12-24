import QtQuick
import qs.Commons

// An icon with its own way of moving. Call play(), or change `trigger`.
//   recoil  speaker: kicks back and throws sound arcs
//   shake   mute: shakes its head
//   flare   brightness: swells inside a glow
//   drop    plug and battery: falls, squashes and ripples
//   pop     everything else: springs out in a puff of light
//   left / right  previous and next: lunge the way they point
//   flip    play and pause: turns over into the other shape
//   hop     the shelf folder: jumps and lands
PlainText {
  id: root
  property string motion: "pop"
  property var trigger
  horizontalAlignment: Text.AlignHCenter
  onTriggerChanged: play()
  // A popup changes its icon just before it becomes visible; play it then.
  property double owed: 0
  onVisibleChanged: if (visible && Date.now() - owed < 500) { owed = 0; play() }

  function play() {
    if (Style.duration(1) === 0) return
    if (!visible) { owed = Date.now(); return }
    var all = { recoil: recoil, shake: shake, flare: flare, drop: drop, pop: pop, left: lunge, right: lunge, flip: flip, hop: hop }
    var a = all[motion] || pop
    // One motion at a time, each starting from rest.
    for (var key in all) all[key].stop()
    move.x = 0; move.y = 0; squish.xScale = 1; squish.yScale = 1
    scale = 1; opacity = 1; halo.opacity = 0; wet.progress = 1; arcs.fade = 0
    a.restart()
  }

  transform: [
    Translate { id: move },
    Scale { id: squish; origin.x: root.width / 2; origin.y: root.height / 2 }
  ]

  Repeater {
    model: root.motion === "recoil" ? 2 : 0
    Rectangle {
      required property int index
      x: root.width / 2 + 5 + index * 4 + arcs.spread * 7
      anchors.verticalCenter: parent.verticalCenter
      width: 2; height: 6 + index * 4; radius: 1
      color: root.color
      opacity: arcs.fade * (index ? 0.6 : 1)
    }
  }
  QtObject { id: arcs; property real spread: 0; property real fade: 0 }
  FxGlow {
    id: halo
    anchors.centerIn: parent
    z: -1
    width: Math.max(18, root.font.pixelSize * 1.5)
    tint: root.color
    strength: 0.75
    opacity: 0
  }
  Rectangle {
    id: wet
    property real progress: 1
    anchors.centerIn: parent
    z: -1
    width: root.font.pixelSize * (0.8 + progress)
    height: width
    radius: width / 2
    color: "transparent"
    border.width: 1.2
    border.color: root.color
    visible: progress < 1
    opacity: 0.6 * (1 - progress)
  }

  ParallelAnimation {
    id: recoil
    SequentialAnimation {
      NumberAnimation { target: move; property: "x"; to: -4; duration: Style.duration(70); easing.type: Easing.OutQuad }
      NumberAnimation { target: move; property: "x"; to: 0; duration: Style.duration(260); easing.type: Easing.OutBack }
    }
    NumberAnimation { target: arcs; property: "spread"; from: 0; to: 1; duration: Style.duration(380); easing.type: Easing.OutCubic }
    NumberAnimation { target: arcs; property: "fade"; from: 1; to: 0; duration: Style.duration(380); easing.type: Easing.InQuad }
  }
  SequentialAnimation {
    id: shake
    NumberAnimation { target: move; property: "x"; to: -4; duration: Style.duration(55) }
    NumberAnimation { target: move; property: "x"; to: 4; duration: Style.duration(90) }
    NumberAnimation { target: move; property: "x"; to: -3; duration: Style.duration(80) }
    NumberAnimation { target: move; property: "x"; to: 0; duration: Style.duration(60) }
  }
  ParallelAnimation {
    id: flare
    SequentialAnimation {
      NumberAnimation { target: root; property: "scale"; to: 1.35; duration: Style.duration(130); easing.type: Easing.OutQuad }
      NumberAnimation { target: root; property: "scale"; to: 1; duration: Style.duration(300); easing.type: Easing.InOutSine }
    }
    NumberAnimation { target: halo; property: "scale"; from: 0.5; to: 1.9; duration: Style.duration(430); easing.type: Easing.OutCubic }
    NumberAnimation { target: halo; property: "opacity"; from: 0.9; to: 0; duration: Style.duration(430) }
  }
  // falls, squashes like a droplet where it lands, and sends out a ring
  SequentialAnimation {
    id: drop
    ParallelAnimation {
      NumberAnimation { target: move; property: "y"; from: -16; to: 0; duration: Style.duration(230); easing.type: Easing.InQuad }
      NumberAnimation { target: squish; property: "yScale"; from: 1.25; to: 1.1; duration: Style.duration(230) }
      NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: Style.duration(140) }
    }
    ParallelAnimation {
      SequentialAnimation {
        NumberAnimation { target: squish; property: "yScale"; to: 0.7; duration: Style.duration(80); easing.type: Easing.OutQuad }
        NumberAnimation { target: squish; property: "yScale"; to: 1; duration: Style.duration(280); easing.type: Easing.OutBack }
      }
      SequentialAnimation {
        NumberAnimation { target: squish; property: "xScale"; to: 1.28; duration: Style.duration(80); easing.type: Easing.OutQuad }
        NumberAnimation { target: squish; property: "xScale"; to: 1; duration: Style.duration(280); easing.type: Easing.OutBack }
      }
      NumberAnimation { target: wet; property: "progress"; from: 0; to: 1; duration: Style.duration(520); easing.type: Easing.OutCubic }
      NumberAnimation { target: halo; property: "opacity"; from: 0.8; to: 0; duration: Style.duration(520) }
      NumberAnimation { target: halo; property: "scale"; from: 0.7; to: 1.6; duration: Style.duration(520); easing.type: Easing.OutCubic }
    }
  }
  ParallelAnimation {
    id: pop
    SequentialAnimation {
      NumberAnimation { target: root; property: "scale"; to: 1.4; duration: Style.duration(100); easing.type: Easing.OutQuad }
      NumberAnimation { target: root; property: "scale"; to: 1; duration: Style.duration(320); easing.type: Easing.OutBack }
    }
    NumberAnimation { target: halo; property: "opacity"; from: 0.6; to: 0; duration: Style.duration(420) }
    NumberAnimation { target: halo; property: "scale"; from: 0.6; to: 1.5; duration: Style.duration(420); easing.type: Easing.OutCubic }
  }
  SequentialAnimation {
    id: lunge
    ParallelAnimation {
      NumberAnimation { target: move; property: "x"; to: root.motion === "left" ? -7 : 7; duration: Style.duration(90); easing.type: Easing.OutQuad }
      NumberAnimation { target: squish; property: "xScale"; to: 1.3; duration: Style.duration(90) }
    }
    ParallelAnimation {
      NumberAnimation { target: move; property: "x"; to: 0; duration: Style.duration(320); easing.type: Easing.OutBack }
      NumberAnimation { target: squish; property: "xScale"; to: 1; duration: Style.duration(320); easing.type: Easing.OutBack }
    }
  }
  SequentialAnimation {
    id: flip
    NumberAnimation { target: squish; property: "xScale"; from: 0; to: 1; duration: Style.duration(260); easing.type: Easing.OutBack }
  }
  SequentialAnimation {
    id: hop
    ParallelAnimation {
      NumberAnimation { target: move; property: "y"; to: -6; duration: Style.duration(150); easing.type: Easing.OutQuad }
      NumberAnimation { target: squish; property: "yScale"; to: 1.2; duration: Style.duration(150) }
    }
    NumberAnimation { target: move; property: "y"; to: 0; duration: Style.duration(130); easing.type: Easing.InQuad }
    NumberAnimation { target: squish; property: "yScale"; to: 0.7; duration: Style.duration(70) }
    NumberAnimation { target: squish; property: "yScale"; to: 1; duration: Style.duration(180); easing.type: Easing.OutBack }
  }
}
