import QtQuick

// Time-synced lyrics from lrclib.net. Only the players named in `players` are
// looked up, so titles of other media never leave the machine.
Item {
  id: root
  property var player: null
  property var players: ["spotify"]
  property bool enabled_: true
  property bool shown: true
  property var lines: []
  property int index: -1
  property real fraction: 0
  readonly property string line: index >= 0 && index < lines.length ? lines[index].text : ""
  readonly property string next: index + 1 < lines.length ? lines[index + 1].text : ""
  readonly property bool available: lines.length > 0

  readonly property string wanted: {
    if (!enabled_ || !player || !player.trackTitle || !player.trackArtist) return ""
    var who = String(player.identity || "").toLowerCase()
    if (!players.some(function(p) { return who.indexOf(p) >= 0 })) return ""
    return JSON.stringify([String(player.trackArtist), String(player.trackTitle), Math.round(player.length || 0)])
  }
  property var cache: ({})
  onWantedChanged: {
    lines = []; index = -1; fraction = 0
    pause.restart()
  }
  // Track details arrive one field at a time; wait for them to settle.
  Timer { id: pause; interval: 700; onTriggered: root.fetch(root.wanted) }

  function parse(lrc) {
    var out = []
    var rows = String(lrc).slice(0, 60000).split("\n")
    for (var i = 0; i < rows.length && out.length < 600; i++) {
      var m = rows[i].match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/)
      if (m) out.push({ at: Number(m[1]) * 60 + Number(m[2]), text: m[3].slice(0, 140) })
    }
    return out
  }

  function get(url, done) {
    var request = new XMLHttpRequest()
    request.onreadystatechange = function() {
      if (request.readyState !== XMLHttpRequest.DONE) return
      var data = null
      try { if (request.status === 200) data = JSON.parse(request.responseText) } catch (e) {}
      done(data, request.status)
    }
    request.open("GET", url)
    request.setRequestHeader("User-Agent", "omarchy-island")
    request.send()
  }

  function fetch(key) {
    if (!key) return
    if (cache[key] !== undefined) { if (key === wanted) lines = cache[key]; return }
    var t = JSON.parse(key)
    var query = "artist_name=" + encodeURIComponent(t[0]) + "&track_name=" + encodeURIComponent(t[1])
    var keep = function(found) {
      cache[key] = found
      if (key === wanted) lines = found
    }
    get("https://lrclib.net/api/get?" + query + "&duration=" + t[2], function(data, status) {
      if (data && data.syncedLyrics) return keep(parse(data.syncedLyrics))
      get("https://lrclib.net/api/search?" + query, function(list, code) {
        if (!list) { if (code === 200 || code === 404) keep([]); return }
        // Another cut of the song would drift, so the length has to match.
        var best = list.filter(function(x) { return x.syncedLyrics && (!t[2] || Math.abs(x.duration - t[2]) <= 4) })[0]
        keep(best ? parse(best.syncedLyrics) : [])
      })
    })
  }

  Timer {
    interval: 80; repeat: true
    running: root.shown && root.available && !!root.player && root.player.isPlaying
    onTriggered: {
      root.player.positionChanged()
      var at = root.player.position, i = -1
      while (i + 1 < root.lines.length && root.lines[i + 1].at <= at) i++
      root.index = i
      if (i < 0) { root.fraction = 0; return }
      var end = i + 1 < root.lines.length ? root.lines[i + 1].at : root.lines[i].at + 4
      // The data times whole lines; the sweep across one is estimated from its
      // length, so a long instrumental gap does not slow it to a crawl.
      var span = Math.min(end - root.lines[i].at, 0.6 + root.lines[i].text.length * 0.085)
      root.fraction = Math.max(0, Math.min(1, (at - root.lines[i].at) / Math.max(0.3, span)))
    }
  }
}
