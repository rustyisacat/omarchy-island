import QtQuick
import qs.Commons

// A streak of light running once around the edge of a rounded shape, to say
// that something just happened. Give it the shape's size plus `pad` all round.
Canvas {
  id: root
  property color tint: "white"
  property real corner: 0
  property int pad: 8
  property real progress: 0
  readonly property bool running: lap.running
  visible: running

  function play() { if (Style.duration(1) > 0) lap.restart() }

  NumberAnimation { id: lap; target: root; property: "progress"; from: 0; to: 1; duration: Style.duration(1000); easing.type: Easing.InOutSine }
  onProgressChanged: requestPaint()

  // The point `s` along the edge, clockwise from the middle of the top.
  function point(s, w, h, r) {
    var across = w - 2 * r, down = h - 2 * r, turn = Math.PI * r / 2
    var parts = [across / 2, turn, down, turn, across, turn, down, turn, across / 2]
    var i = 0
    while (i < 8 && s > parts[i]) s -= parts[i++]
    var a = r > 0 ? s / r : 0
    function arc(cx, cy, start) { return Qt.point(cx + r * Math.cos(start + a), cy + r * Math.sin(start + a)) }
    switch (i) {
    case 0: return Qt.point(w / 2 + s, 0)
    case 1: return arc(w - r, r, -Math.PI / 2)
    case 2: return Qt.point(w, r + s)
    case 3: return arc(w - r, h - r, 0)
    case 4: return Qt.point(w - r - s, h)
    case 5: return arc(r, h - r, Math.PI / 2)
    case 6: return Qt.point(0, h - r - s)
    case 7: return arc(r, r, Math.PI)
    default: return Qt.point(r + s, 0)
    }
  }

  onPaint: {
    var c = getContext("2d")
    c.clearRect(0, 0, width, height)
    var w = width - 2 * pad - 1, h = height - 2 * pad - 1
    if (!running || w <= 0 || h <= 0) return
    var r = Math.max(0, Math.min(corner, w / 2, h / 2))
    var length = 2 * (w - 2 * r) + 2 * (h - 2 * r) + 2 * Math.PI * r
    var tail = length * 0.4, head = progress * (length + tail)
    var fade = Math.min(1, progress * 6, (1 - progress) * 4)
    var strokes = [[8, 0.10], [4, 0.22], [1.5, 0.95]]
    var pieces = 20
    c.strokeStyle = tint
    c.lineCap = "butt"
    for (var i = 0; i < pieces; i++) {
      var from = Math.max(0, head - tail + tail * i / pieces)
      var to = Math.min(length, head - tail + tail * (i + 1) / pieces)
      if (to <= from) continue
      var strength = Math.pow((i + 1) / pieces, 2) * fade
      for (var k = 0; k < strokes.length; k++) {
        c.beginPath()
        for (var step = 0; step <= 4; step++) {
          var p = point(from + (to - from) * step / 4, w, h, r)
          if (step) c.lineTo(pad + 0.5 + p.x, pad + 0.5 + p.y)
          else c.moveTo(pad + 0.5 + p.x, pad + 0.5 + p.y)
        }
        c.lineWidth = strokes[k][0]
        c.globalAlpha = strokes[k][1] * strength
        c.stroke()
      }
    }
  }
}
