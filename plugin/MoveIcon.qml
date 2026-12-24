import QtQuick
import qs.Commons

// An icon with its own way of moving. Call play(), or change `trigger`.
//   recoil  speaker: kicks back and throws sound arcs
//   shake   mute: shakes its head
//   flare   brightness: swells inside a glow
//   drop    plug and battery: falls into place
//   pop     everything else: springs out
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
  Rectangle {
    id: halo
    visible: root.motion === "flare"
    anchors.centerIn: parent
    z: -1
    width: 16; height: 16; radius: 8
    color: root.color
    opacity: 0
  }

  ParallelAnimation {
    id: recoil
    SequentialAnimation {
      NumberAnimation { target: move; property: "x"; to: -4; duration: 70; easing.type: Easing.OutQuad }
      NumberAnimation { target: move; property: "x"; to: 0; duration: 260; easing.type: Easing.OutBack }
    }
    NumberAnimation { target: arcs; property: "spread"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
    NumberAnimation { target: arcs; property: "fade"; from: 1; to: 0; duration: 380; easing.type: Easing.InQuad }
  }
  SequentialAnimation {
    id: shake
    NumberAnimation { target: move; property: "x"; to: -4; duration: 55 }
    NumberAnimation { target: move; property: "x"; to: 4; duration: 90 }
    NumberAnimation { target: move; property: "x"; to: -3; duration: 80 }
    NumberAnimation { target: move; property: "x"; to: 0; duration: 60 }
  }
  ParallelAnimation {
    id: flare
    SequentialAnimation {
      NumberAnimation { target: root; property: "scale"; to: 1.35; duration: 130; easing.type: Easing.OutQuad }
      NumberAnimation { target: root; property: "scale"; to: 1; duration: 300; easing.type: Easing.InOutSine }
    }
    NumberAnimation { target: halo; property: "scale"; from: 0.5; to: 1.9; duration: 430; easing.type: Easing.OutCubic }
    NumberAnimation { target: halo; property: "opacity"; from: 0.55; to: 0; duration: 430 }
  }
  ParallelAnimation {
    id: drop
    NumberAnimation { target: move; property: "y"; from: -16; to: 0; duration: 520; easing.type: Easing.OutBounce }
    NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: 140 }
  }
  SequentialAnimation {
    id: pop
    NumberAnimation { target: root; property: "scale"; to: 1.45; duration: 90; easing.type: Easing.OutQuad }
    NumberAnimation { target: root; property: "scale"; to: 1; duration: 340; easing.type: Easing.OutElastic }
  }
  SequentialAnimation {
    id: lunge
    ParallelAnimation {
      NumberAnimation { target: move; property: "x"; to: root.motion === "left" ? -7 : 7; duration: 90; easing.type: Easing.OutQuad }
      NumberAnimation { target: squish; property: "xScale"; to: 1.3; duration: 90 }
    }
    ParallelAnimation {
      NumberAnimation { target: move; property: "x"; to: 0; duration: 320; easing.type: Easing.OutBack }
      NumberAnimation { target: squish; property: "xScale"; to: 1; duration: 320; easing.type: Easing.OutBack }
    }
  }
  SequentialAnimation {
    id: flip
    NumberAnimation { target: squish; property: "xScale"; from: 0; to: 1; duration: 260; easing.type: Easing.OutBack }
  }
  SequentialAnimation {
    id: hop
    ParallelAnimation {
      NumberAnimation { target: move; property: "y"; to: -6; duration: 150; easing.type: Easing.OutQuad }
      NumberAnimation { target: squish; property: "yScale"; to: 1.2; duration: 150 }
    }
    NumberAnimation { target: move; property: "y"; to: 0; duration: 130; easing.type: Easing.InQuad }
    NumberAnimation { target: squish; property: "yScale"; to: 0.7; duration: 70 }
    NumberAnimation { target: squish; property: "yScale"; to: 1; duration: 180; easing.type: Easing.OutBack }
  }
}
