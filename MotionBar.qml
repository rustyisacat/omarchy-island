import QtQuick
import qs.Commons

// The selection bar. Between neighbouring rows its leading edge runs ahead of
// the trailing one, so it stretches and then gathers itself up. A new list, or
// moves arriving faster than it can finish, get no stretch.
Rectangle {
  id: root
  property int index: 0
  property var list: null
  property int rowHeight: 40
  // Where the list's first row is, as scrolled.
  property real offset: 0
  property bool flourish: true
  property real topEdge: 0
  property real bottomEdge: rowHeight
  property var seen: null

  y: offset + topEdge
  height: bottomEdge - topEdge
  radius: 14

  // Both change together when results arrive, so look once they have.
  onIndexChanged: Qt.callLater(move)
  onListChanged: Qt.callLater(move)

  function move() {
    var goal = Math.max(0, index) * rowHeight
    var fresh = list !== seen
    seen = list
    var busy = toTop.running || toBottom.running
    var from = topEdge
    toTop.stop()
    toBottom.stop()
    if (fresh || Style.duration(1) === 0) { topEdge = goal; bottomEdge = goal + rowHeight; return }
    if (from === goal && bottomEdge === goal + rowHeight) return
    var stretch = flourish && !busy && Math.abs(goal - from) <= 2 * rowHeight
    var lead = Style.duration(90), trail = Style.duration(stretch ? 180 : 90)
    var down = goal > from
    toTop.to = goal
    toBottom.to = goal + rowHeight
    toTop.duration = down ? trail : lead
    toBottom.duration = down ? lead : trail
    toTop.start()
    toBottom.start()
  }

  NumberAnimation { id: toTop; target: root; property: "topEdge"; easing.type: Easing.OutCubic }
  NumberAnimation { id: toBottom; target: root; property: "bottomEdge"; easing.type: Easing.OutCubic }
}
