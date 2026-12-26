import QtQuick
import QtQuick.Effects
import Quickshell.Hyprland
import "Islands.js" as Islands
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Bluetooth
import qs.Commons

Item {
  id: root

  property int barHeight: 26
  // On a bottom bar everything hangs from the bottom edge and grows upward.
  property bool atBottom: false
  property var widget: null
  property alias hitbox: hit

  readonly property color accent: Color.accent
  readonly property color dim: "#8e8e93"
  readonly property bool animate: Style.duration(1) > 0

  // Features named in the widget's "disable" setting are switched off.
  // The settings panel writes its own file; until it has, shell.json decides.
  property var chosen: null
  property string theme: "black"
  property bool settingsOpen: false
  readonly property var disabled: chosen || (widget ? widget.setting("disable", []) : [])
  function on(feature) { return disabled.indexOf(feature) < 0 }
  FileView {
    id: settingsFile
    path: Quickshell.env("HOME") + "/.local/state/island-settings.json"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: apply()
    Component.onCompleted: apply()
    function apply() {
      try {
        var d = JSON.parse(text())
        if (Array.isArray(d.disable)) root.chosen = d.disable
        if (["black", "glass", "theme"].indexOf(d.theme) >= 0) root.theme = d.theme
      } catch (e) {}
    }
  }
  function save() { settingsFile.setText(JSON.stringify(chosen ? { disable: chosen, theme: theme } : { theme: theme })) }
  function flip(feature) {
    var next = disabled.filter(function(f) { return f !== feature })
    if (next.length === disabled.length) next.push(feature)
    chosen = next
    save()
  }
  function look(name) { theme = name; save() }

  // Every look stays dark enough for the white text on it.
  readonly property color fill: theme === "glass" ? "#8c0e0e12"
    : theme === "theme" ? Qt.tint("#000000", Qt.rgba(accent.r, accent.g, accent.b, 0.24)) : "#000000"
  readonly property color edge: theme === "glass" ? "#66ffffff"
    : theme === "theme" ? Qt.rgba(accent.r, accent.g, accent.b, 0.75) : "#1fffffff"

  // ---- media ----
  readonly property var player: {
    var list = Mpris.players.values
    var fallback = null
    for (var i = 0; i < list.length; i++) {
      if (list[i].isPlaying) return list[i]
      if (!fallback && list[i].trackTitle) fallback = list[i]
    }
    return fallback
  }
  readonly property bool playing: !!player && player.isPlaying
  property bool mediaLingers: false
  readonly property bool hasMedia: on("media") && !!player && !!player.trackTitle && (playing || mediaLingers)
  onPlayingChanged: {
    if (playing) { mediaLingers = true; lingerTimer.stop() }
    else lingerTimer.restart()
  }
  Timer { id: lingerTimer; interval: 20000; onTriggered: root.mediaLingers = false }
  Timer {
    interval: 1000; repeat: true
    running: root.playing && root.mode === "expanded"
    onTriggered: root.player.positionChanged()
  }
  readonly property string artUrl: {
    var url = player ? String(player.trackArtUrl || "") : ""
    return url.indexOf("https://") === 0 || url.indexOf("file://") === 0 ? url : ""
  }

  // ---- search ----
  property bool searching: false
  property string query: ""
  property int picked: 0
  property var pointerAt: null
  property var uses: ({})
  FileView {
    id: usesFile
    path: Quickshell.env("HOME") + "/.local/state/island-launches.json"
    blockLoading: true
    printErrors: false
  }

  // Only digits and arithmetic ever reach the evaluator.
  function calculate(text) {
    var e = text.replace(/^=/, "").replace(/x/g, "*").replace(/,/g, "").trim()
    if (!/^[0-9+\-*\/().%^ ]+$/.test(e) || !(/^=/.test(text) || /[0-9]\s*[)]*\s*[+\-*\/%^]/.test(e))) return ""
    try {
      var v = Function('"use strict"; return (' + e.replace(/\^/g, "**") + ")")()
      return typeof v === "number" && isFinite(v) ? String(Math.round(v * 1e10) / 1e10) : ""
    } catch (err) { return "" }
  }

  function score(entry, q) {
    var name = String(entry.name || "").toLowerCase()
    if (name.indexOf(q) === 0) return 4
    if (name.indexOf(" " + q) >= 0) return 3
    if (name.indexOf(q) >= 0) return 2
    var extra = (String(entry.genericName || "") + " " + String(entry.keywords || "")).toLowerCase()
    return extra.indexOf(q) >= 0 ? 1 : 0
  }

  MenuEntries { id: menu }

  Toggles {
    id: toggles
    sudoButton: root.on("sudo")
    watching: root.mode === "expanded"
    recording: root.recording
    onChooseRecording: { root.openSearch(); root.level = "trigger.capture.screenrecord" }
  }
  // Omarchy tells its indicators when something changed. While that widget is
  // off the bar, the island takes the message instead.
  property bool hasIndicators: true
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: root.hasIndicators = text().indexOf('"omarchy.indicators"') >= 0
    onLoadFailed: root.hasIndicators = false
  }
  ShellIpc {
    target: root.hasIndicators ? "" : "omarchy.indicators"
    function refresh(): void { Islands.list.forEach(function(i) { i.refreshToggles() }) }
  }
  function showQr() { qr.make() }
  function toggleQr() { if (qr.shown) qr.close(); else qr.make() }
  function startScan() { scanner.pick() }
  // to see the animation without touching the cable
  function showUnplug() { announce("󰁹", "Unplugged", charge / 100, 2600, "unplug") }
  function toggleStates() { return toggles.list.map(function(t) { return t.id + "=" + (t.on ? "on" : "off") }).join(" ") }
  function toggleRefresh() { toggles.read() }
  function pressToggle(id) { toggles.press(id) }
  function refreshToggles() { toggles.refresh() }

  // Which menu the list is showing; "" is the top.
  property string level: ""
  readonly property string levelName: level.charAt(0) === "@" ? panels.title(level) : level && menu.all[level] ? String(menu.all[level].label) : ""
  property bool hurried: false
  signal paged()
  onLevelChanged: {
    picked = 0; armed = ""
    hurried = calm.running
    calm.restart()
    paged()
  }
  // Rows are dealt in one after another when search opens or a page turns. One
  // number drives them all, so rows rebuilt half way carry on where they were.
  property real deal: 1
  NumberAnimation { id: dealing; target: root; property: "deal"; from: 0; to: 1; duration: Style.duration(240) }
  function dealRows() { if (animate) dealing.restart(); else settleRows() }
  function settleRows() { dealing.stop(); deal = 1 }
  onPaged: if (searching) { if (hurried) settleRows(); else dealRows() }
  Timer { id: calm; interval: 260; onTriggered: root.hurried = false }
  function back() {
    if (direct) { searching = false; return }
    var parts = level.split(".")
    var left = level
    parts.pop()
    level = parts.join(".")
    var rows = results
    for (var i = 0; i < rows.length; i++) if (rows[i].menu === left) picked = i
  }

  function appRows(q) {
    var apps = DesktopEntries.applications.values
    var found = []
    for (var i = 0; i < apps.length; i++) {
      var a = apps[i]
      if (a.noDisplay) continue
      var s = q ? score(a, q) : 1
      if (s) found.push({ entry: a, name: a.name, detail: a.genericName || "", rank: s * 1000 + Math.min(999, uses[a.id] || 0) + 0.5 })
    }
    return found
  }
  // What the list draws. It holds still while the island closes, so the rows
  // fade out with it instead of vanishing first.
  property var listed: []
  property string listedFor: ""
  function keyOf(r) { return r ? String(r.key !== undefined ? r.key : r.timer !== undefined ? "timer" + r.timer : r.menu || r.file || (r.entry && r.entry.id) || r.web || r.calc) : "" }
  // When rows arrive late for the same question, stay on the row you were on.
  onResultsChanged: {
    if (!searching) return
    var context = level + "\n" + query
    var was = context === listedFor ? keyOf(listed[picked]) : ""
    listedFor = context
    listed = results
    for (var i = 0; was && i < listed.length; i++) if (keyOf(listed[i]) === was) { picked = i; break }
  }

  // "timer 10", "timer 90s", "timer 1h", "timer stop". A bare number is minutes.
  function timerRows(q) {
    var m = q.match(/^timer(?:\s+(stop|off|cancel)|\s*(\d+(?:\.\d+)?)\s*(s|secs?|seconds?|m|mins?|minutes?|h|hrs?|hours?)?)?$/)
    if (!m) return []
    function row(seconds, name, detail) { return { timer: seconds, name: name, detail: detail || "Timer", glyph: seconds ? "󰔛" : "󰜺" } }
    var cancel = hasTimer ? [row(0, "Cancel timer", clock(timerEnd - now) + " left")] : []
    if (m[1]) return cancel
    if (!m[2]) return cancel.concat([1, 5, 15, 25].map(function(n) { return row(n * 60, n + " minute timer") }))
    var unit = (m[3] || "m").charAt(0)
    var seconds = Math.round(Number(m[2]) * (unit === "h" ? 3600 : unit === "s" ? 1 : 60))
    if (seconds <= 0 || seconds > 86400) return []
    return [row(seconds, "Start a " + m[2] + (unit === "h" ? " hour" : unit === "s" ? " second" : " minute") + " timer")]
  }

  function byRank(x, y) { return y.rank - x.rank || x.name.localeCompare(y.name) }

  Files {
    id: files
    query: root.searching && root.level === "" ? root.query.trim() : ""
  }

  Panels { id: panels; level: root.searching && root.level.charAt(0) === "@" ? root.level : ""; onShowQr: qr.make(); onScanQr: scanner.pick(); qrOn: root.on("qr") }

  Scan {
    id: scanner
    onFailed: function(why) { root.announce("󰐲", why, -1, 3000) }
  }
  Timer { interval: 30000; running: root.mode === "scan" && !root.hovered; onTriggered: scanner.close() }

  // ---- the clipboard as a QR code ----
  Qr {
    id: qr
    onFailed: function(why) { root.announce("󰐲", why, -1, 3000) }
  }
  Timer { interval: 60000; running: root.mode === "qr" && !root.hovered; onTriggered: qr.close() }
  property bool direct: false      // a page opened by its own shortcut: Esc leaves at once

  // Power actions that lose your work take a second Enter.
  readonly property var risky: ["system.shutdown", "system.reboot", "system.logout", "system.firmware", "system.hibernate"]
  property string armed: ""
  property double armedAt: 0
  onPickedChanged: armed = ""
  onQueryChanged: { picked = 0; armed = ""; settleRows() }

  // With nothing typed this is Omarchy's menu, level by level. Typing searches
  // everything below where you are; at the top that includes apps.
  readonly property var results: {
    if (!searching) return []
    var q = query.trim().toLowerCase()
    if (level.charAt(0) === "@") return panels.rows(q)
    var timers = level === "" ? timerRows(q) : []
    if (timers.length) return timers
    var sum = calculate(query.trim())
    if (sum !== "") return [{ calc: sum, name: sum, detail: "Enter to copy" }].concat(level === "" && files.answered === query.trim() ? files.found : [])
    if (level === "apps") return appRows(q).sort(byRank)
    if (!q) return menu.children(level).map(function(m) { m.detail = ""; return m })
    var found = level ? [] : appRows(q)
    var entries = menu.under(level)
    for (var j = 0; j < entries.length; j++) {
      var m = entries[j]
      var label = m.name.toLowerCase()
      var t = label.indexOf(q) === 0 ? 4 : label.indexOf(" " + q) >= 0 ? 3 : label.indexOf(q) >= 0 ? 2
        : (m.words + " " + label).indexOf(q) >= 0 ? 1 : 0
      if (!t) continue
      m.detail = m.path || "Omarchy"
      m.rank = t * 1000 + Math.min(999, uses["menu:" + m.menu] || 0)
      found.push(m)
    }
    var out = found.sort(byRank).slice(0, 30)
    if (level !== "") return out
    out = panels.matching(q).concat(out)
    // Files come after apps and settings; the web only when nothing else matched.
    // Until the new answer is in, keep the rows that still match.
    if (files.answered === query.trim()) out = out.concat(files.found)
    else if (q.length >= 3) out = out.concat(files.found.filter(function(f) { return f.name.toLowerCase().indexOf(q) >= 0 }))
    if (!out.length && !files.pending) out = [{ web: query.trim(), glyph: "󰖟", name: "Search the web", detail: query.trim() }]
    return out
  }

  function openSearch() {
    try { uses = JSON.parse(usesFile.text()) || {} } catch (e) {}
    query = ""
    armed = ""
    level = ""
    direct = false
    listedFor = "new"
    menu.checkSoon(260)
    pointerAt = null
    picked = 0
    settingsOpen = false
    searching = true
  }
  function run(result) {
    if (!result) return
    if (result.menu && risky.indexOf(result.menu) >= 0) {
      if (armed !== result.menu) {
        armed = result.menu
        armedAt = Date.now()
        shaker.restart()
        return
      }
      // Quick repeats are not a second press; each one restarts the wait.
      if (Date.now() - armedAt < 600) { armedAt = Date.now(); return }
    }
    if (result.act) {
      if (!result.keep) searching = false
      result.act()
      return
    }
    if (result.folder) {
      var next_ = result.target
      field.text = ""
      level = next_
      return
    }
    if (animate) launched.play(pill.x, pill.y, pill.width, pill.height, pill.radius)
    searching = false
    if (result.timer !== undefined) startTimer(result.timer)
    else if (result.calc !== undefined) Quickshell.execDetached(["wl-copy", "--", result.calc])
    else if (result.file) Quickshell.execDetached(["xdg-open", result.file])
    else if (result.web) Quickshell.execDetached(["xdg-open",
      String(widget ? widget.setting("webSearch", "https://duckduckgo.com/?q=%s") : "https://duckduckgo.com/?q=%s")
        .replace("%s", encodeURIComponent(result.web))])
    else {
      var id = result.menu ? "menu:" + result.menu : result.entry.id
      var next = Object.assign({}, uses)
      next[id] = (next[id] || 0) + 1
      uses = next
      usesFile.setText(JSON.stringify(next))
      if (result.menu) Quickshell.execDetached(["omarchy-menu", "summon", result.menu])
      else Quickshell.execDetached(["uwsm-app", "--", "gtk-launch", "--", id + ".desktop"])
      // it may have changed a tick or hidden a row
      if (result.menu) menu.checkSoon(2500)
    }
  }

  // ---- short announcements (volume, power, bluetooth, finished jobs) ----
  property var flash: null
  property bool settled: false
  Timer { interval: 1500; running: true; onTriggered: { root.settled = true; root.checkBattery() } }
  // "Done" and alarms wait until they can be seen; volume and the like just expire.
  Timer { id: flashTimer; running: false; onTriggered: root.flash = null }
  readonly property bool canFlash: !(searching || settingsOpen || dropping || draggingOut || shotShown || warnAt || qr.shown || scanner.shown || card || note || open)
  function showFlash(what, ms) {
    flash = what
    flashTimer.stop()
    flashTimer.interval = ms
    if (!what.kind || mode === "flash") flashTimer.start()
  }
  onModeChanged: {
    if (mode === "flash" && flash && flash.kind && !flashTimer.running) flashTimer.start()
    Qt.callLater(sparkle)
  }
  onFlashChanged: Qt.callLater(sparkle)
  onNoteChanged: Qt.callLater(sparkle)
  // The edge lights up once for each notification or finished job, when it shows.
  property var sparked: null
  function sparkle() {
    var what = mode === "notify" && note ? "note " + note.key
      : mode === "flash" && flash && ["done", "alarm", "knock", "fail"].indexOf(flash.kind) >= 0 ? flash : null
    if (!what || what === sparked) return
    sparked = what
    glow.play()
  }
  function announce(icon, title, value, ms, kind) {
    if (!settled) return
    showFlash({ icon: icon, title: title, value: value === undefined ? -1 : value, kind: kind || "" }, ms || 1800)
    if (kind === "alarm" || kind === "fail") shaker.restart()
  }

  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker { objects: root.sink ? [root.sink] : [] }
  Connections {
    target: root.sink && root.sink.audio ? root.sink.audio : null
    function onVolumesChanged() { root.announceVolume() }
    function onMutedChanged() { root.announceVolume() }
  }
  function announceVolume() {
    if (!on("popups")) return
    var a = sink.audio
    var v = a.muted ? 0 : Math.min(1, a.volume)
    announce(a.muted || v === 0 ? "󰖁" : v < 0.5 ? "󰖀" : "󰕾", "", v)
  }

  readonly property var battery: UPower.displayDevice
  readonly property bool hasBattery: !!battery && battery.isPresent
  readonly property int charge: hasBattery ? Math.round(battery.percentage * 100) : 0
  Connections {
    target: UPower
    function onOnBatteryChanged() {
      if (!root.on("charging")) return
      if (UPower.onBattery) root.announce("󰁹", root.on("unplug") ? "Unplugged" : "On battery", root.charge / 100, 2600, root.on("unplug") ? "unplug" : "")
      else root.announce("󰂄", "Charging", root.charge / 100, 2600, "charge")
    }
  }

  Instantiator {
    model: Bluetooth.devices
    delegate: Connections {
      required property var modelData
      target: modelData
      function onConnectedChanged() {
        if (root.on("headset") && modelData.connected && String(modelData.icon).indexOf("audio") === 0) { root.showHeadset(modelData); return }
        if (root.on("bluetooth")) root.announce(modelData.connected ? "󰂱" : "󰂲",
          modelData.name + (modelData.connected ? " connected" : " disconnected"), -1, 2600)
      }
    }
  }

  function showHeadset(device) {
    if (settled && on("bluetooth")) showFlash({ icon: "󰋋", title: String(device.name), value: -1, kind: "headset", device: device }, 3500)
  }

  // ---- Caps Lock ----
  // The keyboard lights are only readable, not watchable, so look a few times a
  // second from one shell that never starts another program.
  Process {
    running: true
    command: ["bash", "-c", 'exec {w}<> <(:); last=; while :; do v=0; for f in /sys/class/leds/*::capslock/brightness; do read -r x 2>/dev/null <"$f" && [[ $x != 0 ]] && v=1; done; [[ $v == "$last" ]] || echo "$v"; last=$v; read -r -t 0.25 -u "$w"; done']
    stdout: SplitParser {
      property bool first: true
      onRead: function(line) {
        if (!first && root.on("capslock")) root.announce("󰪛", line === "1" ? "Caps Lock on" : "Caps Lock off", -1, 1500)
        first = false
      }
    }
  }

  // ---- screen recording ----
  property bool recording: false
  property double recordStart: 0
  Process {
    id: recordCheck
    command: ["pgrep", "-f", "^(gpu-screen-recorder|wf-recorder)"]
    onExited: function(code) {
      if (code === 0 && !root.recording) root.recordStart = Date.now()
      root.recording = code === 0
    }
  }
  Timer { interval: 2000; repeat: true; running: true; onTriggered: recordCheck.running = true }

  // ---- notifications (sent here by the cloned Omarchy service) ----
  property var notes: []
  readonly property var note: notes.length ? notes[0] : null
  property string openedNote: ""     // key of the one that was clicked open
  readonly property bool urgent: !!note && note.urgent && on("urgent")
  // urgent ones and ones with buttons arrive already open
  readonly property bool noteOpen: !!note && (openedNote === note.key || note.urgent || note.buttons.length > 0)
  // no press counts in the first moment, so a click aimed at something else runs nothing
  Timer { id: noteGuard; interval: 600 }
  readonly property string noteKey: note ? note.key : ""
  onNoteKeyChanged: if (note) { noteGuard.restart(); Qt.callLater(function() { if (noteTimer.running) noteTimer.restart() }) }
  function pressNote(index) {
    if (!note) return
    Quickshell.execDetached(["omarchy-shell", "-q", "notifications", "islandDeed", String(note.key), String(index)])
    notes = notes.slice(1)
  }
  onUrgentChanged: if (urgent && animate) alarm.restart()
  function closeNote(open) {
    if (!note) return
    Quickshell.execDetached(["omarchy-shell", "-q", "notifications", open ? "islandOpen" : "islandClose",
      String(note.key), String(note.app || "")])
    notes = notes.slice(1)
  }
  function plain(s, max) {
    return String(s || "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim().slice(0, max)
  }
  // Clicked open, it waits half a minute after the pointer leaves. Urgent or
  // sticky with no time of its own waits for you.
  Timer {
    id: noteTimer
    readonly property var n: root.note
    interval: !n ? 6000 : root.openedNote === n.key ? 30000 : n.urgent ? n.ms || 12000
      : n.buttons.length ? Math.max(12000, n.ms) : Math.max(2500, Math.min(9000, n.ms || 6000))
    running: root.mode === "notify" && !root.hovered && !(n && (n.urgent || n.sticky) && !n.ms && root.openedNote !== n.key)
    onTriggered: root.closeNote(false)
  }

  // ---- screenshot card ----
  property bool shotShown: false
  function showShot(path, editArgv) {
    shot.path = path
    shot.url = "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F")
    shot.editArgv = editArgv
    shotShown = true
    shot.arrive()
    if (shotTimer.running) shotTimer.restart()
  }
  Timer { id: shotTimer; interval: 7000; running: root.mode === "shot" && !root.hovered && !shot.dragging; onTriggered: root.shotShown = false }

  Privacy {
    id: privacy
    ignore: ["echo-cancel"].concat(root.widget ? root.widget.setting("ignoreMics", []) : [])
    property var told: []
    function tell() {
      var now = uses
      var fresh = now.filter(function(u) { return told.indexOf(u.key) < 0 })
      told = now.map(function(u) { return u.key })
      if (fresh.length && root.on("privacy") && root.on("micapps")) root.announce(fresh[0].glyph, fresh[0].app.slice(0, 18) + " is using your " + fresh[0].what, -1, 3000)
    }
    readonly property var uses: cameraApps.map(function(a) { return { key: "c" + a, app: a, what: "camera", glyph: "󰄀", tint: "#30d158" } })
      .concat(micApps.map(function(a) { return { key: "m" + a, app: a, what: "mic", glyph: "󰍬", tint: "#ff9f0a" } }))
    onUsesChanged: tell()
  }

  // ---- lyrics ----
  Lyrics {
    id: lyrics
    player: root.player
    enabled_: root.on("lyrics") && root.on("media")
    players: root.widget ? root.widget.setting("lyricsPlayers", ["spotify"]) : []
    shown: root.mode === "media" || root.mode === "expanded"
  }
  readonly property bool singing: lyrics.available && playing

  // ---- low battery ----
  property int warnAt: 0
  property int warned: 101
  readonly property bool low: on("battery") && UPower.onBattery && charge > 0 && charge <= 20
  onChargeChanged: checkBattery()
  Connections { target: UPower; function onOnBatteryChanged() { if (!UPower.onBattery) { root.warnAt = 0; root.warned = 101 } else root.checkBattery() } }
  function checkBattery() {
    if (!settled || !low) return
    var step = charge <= 5 ? 5 : charge <= 10 ? 10 : 20
    if (step >= warned) return
    warned = step
    warn(charge)
  }
  function warn(percent) { warnAt = percent; if (batteryTimer.running) batteryTimer.restart() }
  Timer { id: batteryTimer; interval: 10000; running: root.mode === "battery" && !root.hovered; onTriggered: root.warnAt = 0 }

  // ---- downloads ----
  Downloads {
    id: downloads
    onFinished: function(name) { if (root.on("downloads")) root.announce("󰄬", root.plain(name, 40), -1, 4500, "done") }
  }
  readonly property var download: on("downloads") ? downloads.current : null
  function bytes(n) {
    if (n >= 1e9) return (n / 1e9).toFixed(1) + " GB"
    if (n >= 1e6) return Math.round(n / 1e6) + " MB"
    return Math.round(n / 1e3) + " KB"
  }

  // ---- removable drives ----
  Drives {
    id: drives
    onPlugged: function(drive) {
      if (!root.on("drives")) return
      root.card = drive
      if (cardTimer.running) cardTimer.restart()
    }
    onEjected: function(name, ok) {
      root.card = null
      if (ok) root.announce("󰄬", root.plain(name, 30) + " is safe to unplug", -1, 4500, "done")
      else root.announce("󰀪", root.plain(name, 30) + " is busy", -1, 4500)
    }
  }
  property var card: null
  onDriveListChanged: if (card && !drives.drives.some(function(d) { return d.path === root.card.path })) card = null
  Timer { id: cardTimer; interval: 8000; running: root.mode === "drive" && !root.hovered; onTriggered: root.card = null }
  readonly property var driveList: on("drives") ? drives.drives : []

  // ---- Claude Code sessions (sent here by claude-hook) ----
  property var claudes: ({})
  readonly property var claudeList: Object.keys(claudes).map(function(k) { return claudes[k] })
  readonly property var claudeNeeds: claudeList.find(function(c) { return c.state === "needs" }) || null
  readonly property var claudeTop: claudeNeeds || claudeList[0] || null
  function setClaude(id, state, name) {
    var next = Object.assign({}, claudes)
    var had = next[id]
    if (state === "working" || state === "needs") next[id] = { state: state, name: name, at: Date.now() }
    else delete next[id]
    claudes = next
    if (state === "done" && had) announce("✻", name + " · Claude is done", -1, 3500, "done")
    if (state === "needs" && (!had || had.state !== "needs")) announce("✻", name + " · Claude needs you", -1, 3500, "knock")
  }
  // An interrupted turn never reports that it stopped, so quiet sessions expire.
  Timer {
    interval: 30000; repeat: true; running: root.claudeList.length > 0
    onTriggered: {
      var next = {}
      for (var k in root.claudes)
        if (Date.now() - root.claudes[k].at < (root.claudes[k].state === "needs" ? 3600000 : 600000)) next[k] = root.claudes[k]
      root.claudes = next
    }
  }

  // ---- drop shelf ----
  property var shelf: []
  property bool dropping: false
  property bool draggingOut: false
  FileView {
    id: shelfFile
    path: Quickshell.env("HOME") + "/.local/state/island-shelf.json"
    blockLoading: true
    printErrors: false
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try { var saved = JSON.parse(text()); if (Array.isArray(saved)) root.shelf = saved.filter(root.shelfable).slice(0, 6) } catch (e) {}
    }
  }
  Component.onCompleted: {
    Islands.add(root)
    try {
      var t = JSON.parse(timerFile.text())
      if (t.end > Date.now()) { timerLength = t.length || t.end - Date.now(); timerEnd = t.end }
    } catch (e) {}
    try {
      var saved = JSON.parse(shelfFile.text())
      if (Array.isArray(saved)) shelf = saved.filter(root.shelfable).slice(0, 6)
    } catch (e) {}
  }
  // Dragged files can be dropped on the right half to go to the phone instead.
  property bool overSend: false
  function send(urls) {
    var paths = []
    for (var i = 0; i < urls.length; i++) {
      var u = String(urls[i]).trim()
      if (u.indexOf("file://") !== 0) continue
      try { paths.push(decodeURIComponent(u.slice(7))) } catch (e) {}
    }
    if (!paths.length) { announce("󰀪", "Only files can be sent", -1, 3000); return }
    Quickshell.execDetached(["omarchy-menu-share", "file"].concat(paths))
    announce("󰄜", paths.length > 1 ? "Sending " + paths.length + " files" : "Sending " + nameOf(urls[0]).slice(0, 26), -1, 3000)
  }
  function shelfable(url) { return /^(file|https?):\/\//.test(String(url)) }
  function setShelf(list) { shelf = list; shelfFile.setText(JSON.stringify(list)) }
  function hold(urls) {
    if (!on("shelf")) return
    var list = shelf.slice()
    for (var i = 0; i < urls.length; i++) {
      var u = String(urls[i]).trim()
      if (shelfable(u) && list.indexOf(u) < 0) list.unshift(u)
    }
    setShelf(list.slice(0, 6))
  }
  function nameOf(url) {
    var last = String(url).replace(/\/+$/, "").split("/").pop()
    try { return decodeURIComponent(last) } catch (e) { return last }
  }

  // ---- timer and custom jobs ----
  property double now: Date.now()
  property double timerEnd: 0
  property double timerLength: 0
  readonly property bool hasTimer: timerEnd > 0
  property var job: null
  // Commands running in fish terminals, sent here by notify-long.fish. One per
  // shell; it shows once it has run for a few seconds.
  property var terms: ({})
  property var termEnded: ({})   // last finished command per shell, so a late start is ignored
  readonly property var termList: Object.keys(terms).map(function(k) { return terms[k] })
  readonly property var term: !on("terminal") ? null : termList.filter(function(t) { return root.now - t.at >= 5000 }).sort(function(a, b) { return a.at - b.at })[0] || null
  function dropTerm(pid) { var next = Object.assign({}, terms); delete next[pid]; terms = next }
  // A terminal that was closed never reports the end, so look for its shell.
  Process {
    id: termCheck
    stdout: StdioCollector { onStreamFinished: text.split("\n").filter(function(x) { return x }).forEach(root.dropTerm) }
  }
  Timer {
    interval: 3000; repeat: true; running: root.termList.length > 0
    onTriggered: { termCheck.command = ["sh", "-c", 'for p; do [ -e "/proc/$p" ] || echo "$p"; done', "sh"].concat(Object.keys(root.terms)); termCheck.running = true }
  }
  Timer {
    interval: 250; repeat: true
    running: root.hasTimer || root.recording || root.termList.length > 0
    onTriggered: {
      root.now = Date.now()
      if (root.hasTimer && root.now >= root.timerEnd) {
        root.timerEnd = 0
        root.announce("󰂚", "Timer done", -1, 6000, "alarm")
      }
    }
  }
  function startTimer(seconds) {
    var s = Math.max(0, Math.min(86400, Number(seconds) || 0))
    now = Date.now()
    timerLength = s * 1000
    timerEnd = s > 0 ? now + s * 1000 : 0
    timerFile.setText(JSON.stringify({ end: timerEnd, length: timerLength }))
  }
  FileView { id: timerFile; path: Quickshell.env("HOME") + "/.local/state/island-timer.json"; blockLoading: true; printErrors: false }
  function clock(ms) {
    var s = Math.max(0, Math.round(ms / 1000))
    var m = Math.floor(s / 60)
    var h = Math.floor(m / 60)
    var pad = function(n) { return n < 10 ? "0" + n : String(n) }
    return h ? h + ":" + pad(m % 60) + ":" + pad(s % 60) : m + ":" + pad(s % 60)
  }

  readonly property string screenName: widget && widget.hostWindow && widget.hostWindow.screen ? widget.hostWindow.screen.name : ""
  Component.onDestruction: Islands.remove(root)
  // The island on the focused monitor, or this one.
  function here() {
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    for (var i = 0; i < Islands.list.length; i++) if (Islands.list[i].screenName === name) return Islands.list[i]
    return root
  }
  function searcher() {
    for (var i = 0; i < Islands.list.length; i++) if (Islands.list[i].searching) return Islands.list[i]
    return null
  }
  function setQuery(text) { field.text = text }
  function names() { return results.map(function(r) { return r.name }).join(" | ") }
  function dropNote(key, except) {
    Islands.list.forEach(function(i) { if (i !== except) i.notes = i.notes.filter(function(n) { return n.key !== key }) })
  }

  Inbox { id: inbox }

  ShellIpc {
    target: "island"
    function timer(seconds: string): string { root.startTimer(seconds); return "ok" }
    function job(title: string, progress: string): string {
      var p = Number(progress)
      root.job = { title: title.slice(0, 60), progress: progress === "" || isNaN(p) ? -1 : Math.max(0, Math.min(1, p / 100)) }
      return "ok"
    }
    // The command line itself comes in a private file, never as an argument.
    function termStart(pid: string, seq: string): string {
      if (!/^\d{1,12}$/.test(pid) || !/^\d{1,12}$/.test(seq)) return "no"
      var at = Date.now()
      return inbox.read(Quickshell.env("XDG_RUNTIME_DIR") + "/island-term." + pid + "." + seq, function(text) {
        if (text === null) return
        Islands.list.forEach(function(i) {
          if (Number(seq) <= (i.termEnded[pid] || 0)) return
          var next = Object.assign({}, i.terms)
          i.now = Date.now()
          next[pid] = { title: text.trim().slice(0, 60), at: at }
          i.terms = next
        })
      }) ? "ok" : "no"
    }
    // status is the exit code; watching is "1" when that terminal has focus.
    function termEnd(pid: string, seq: string, status: string, took: string, watching: string): string {
      var shown = false
      Islands.list.forEach(function(i) {
        var title = i.terms[pid] ? i.terms[pid].title : "Command"
        i.termEnded[pid] = Number(seq)
        i.dropTerm(pid)
        if (took === "" || !i.widget || !i.widget.usable || !i.on("terminal")) return
        var st = Number(status), seen = watching === "1", name = title.slice(0, 28)
        if (st === 0) i.announce("󰄬", name + " · " + took, -1, seen ? 2500 : 10000, "done")
        else if (st === 130) i.announce("󰓛", name + " · stopped", -1, 2000)
        else i.announce("󰅖", name + " · exit " + st, -1, seen ? 4000 : 30000, "fail")
        shown = true
      })
      return shown ? "ok" : "no"
    }
    function qr(): string { root.here().toggleQr(); return "ok" }
    function scan(): string { root.here().startScan(); return "ok" }
    function unplug(): string { root.here().showUnplug(); return "ok" }
    // shows the headphone card without connecting anything
    function headset(): string {
      var d = Bluetooth.devices.values.find(function(x) { return String(x.icon).indexOf("audio") === 0 })
      root.here().showHeadset(d || { name: "Headphones", batteryAvailable: true, battery: 0.8 })
      return "ok"
    }
    function done(title: string): string {
      root.job = null
      root.announce("󰄬", title.slice(0, 60), -1, 4000, "done")
      return "ok"
    }
    // Shows the low battery card, to see what it looks like.
    function lowBattery(percent: string): string { root.warn(Math.max(1, Math.min(100, Number(percent) || 9))); return "ok" }
    function settings(): string {
      var t = root.here()
      if (!t.widget || !t.widget.usable) return "no"
      t.searching = false
      t.settingsOpen = !t.settingsOpen
      return "ok"
    }
    function theme(name: string): string { if (["black", "glass", "theme"].indexOf(name) < 0) return "black, glass or theme"; root.look(name); return "ok" }
    function lyric(): string { return lyrics.available ? lyrics.index + "/" + lyrics.lines.length : "none" }
    function search(): string {
      var open = root.searcher()
      if (open) { open.searching = false; return "ok" }
      var t = root.here()
      if (!t.widget || !t.widget.searchable || !t.on("search")) return "no"
      t.openSearch()
      return "ok"
    }
    // For checking the card's switches from a script.
    function toggles(): string { return root.toggleStates() }
    // Flips one of the harmless switches, the same as clicking it.
    function toggle(id: string): string { if (["dnd", "awake", "night"].indexOf(id) < 0) return "dnd, awake or night"; root.pressToggle(id); return "ok" }
    function armedRow(): string { var t = root.searcher(); return t ? t.armed : "" }
    function go(level: string): string { var t = root.searcher(); if (!t) return ""; t.setQuery(""); t.level = level; return t.names() }
    function type(text: string): string { var t = root.searcher(); if (!t) return ""; t.setQuery(text); return t.names() }
    // a page by name: clipboard, emoji, audio, bluetooth or wifi. Again closes it.
    function open(page: string): string {
      if (!panels.title("@" + page)) return "clipboard, emoji, audio, bluetooth or wifi"
      var shown = root.searcher()
      if (shown && shown.level === "@" + page) { shown.searching = false; return "ok" }
      var t = shown || root.here()
      if (!t.widget || !t.widget.searchable) return "no"
      t.openSearch()
      t.level = "@" + page
      t.direct = true
      return "ok"
    }
    // what a click on the notification does
    function expand(): string { var t = Islands.list.find(function(i) { return !!i.note }); if (!t) return "none"; t.openedNote = t.note.key; return "ok" }
    // what a press on one of its buttons does, counted as the card counts them
    function press(index: string): string { var t = Islands.list.find(function(i) { return !!i.note }); if (!t) return "none"; t.pressNote(Number(index)); return "ok" }
    function peek(open: string): string { root.forced = open === "true"; return "ok" }
    function hold(url: string): string { root.hold([url]); return "ok" }
    function unhold(url: string): string { root.setShelf(root.shelf.filter(function(u) { return u !== url })); return "ok" }
    function claude(payload: string): string {
      try {
        var p = JSON.parse(payload)
        if (root.on("claude")) root.setClaude(String(p.id), String(p.state), root.plain(p.name, 24))
      } catch (e) { return "bad" }
      return "ok"
    }
    // The sender's file is read after answering. If it turns out to be unusable,
    // the sender is told to show its own popup after all.
    function notifyFile(path: string, kind: string, key: string): string {
      var prefix = Quickshell.env("XDG_RUNTIME_DIR") + "/island-note."
      if (path.indexOf(prefix) !== 0 || !/^[A-Za-z0-9]{1,32}$/.test(path.slice(prefix.length))) return "no"
      var t = root.here()
      if (!t.widget || !t.widget.usable || !root.on(kind === "shot" ? "screenshots" : "notifications")) return "no"
      return inbox.read(path, function(text) {
        if (text === null || notify(text) !== "ok")
          Quickshell.execDetached(["timeout", "5", "omarchy-shell", "-q", "notifications", "islandRefused", key])
      }) ? "ok" : "no"
    }
    // "ok" means the island took it; anything else and the sender shows its own popup.
    function notify(payload: string): string {
      if (payload.length > 65536) return "no"
      var t = root.here()
      if (!t.widget || !t.widget.usable) return "no"
      try {
        var p = JSON.parse(payload)
        if (!root.on(p.shot ? "screenshots" : "notifications")) return "no"
        if (p.app === "udiskie" && root.on("drives") && !/fail|error|unable|could not|denied/i.test(p.title + " " + p.body)) {
          Quickshell.execDetached(["omarchy-shell", "-q", "notifications", "islandClose", String(p.key), ""])
          return "ok"
        }
        if (p.shot) {
          Quickshell.execDetached(["omarchy-shell", "-q", "notifications", "islandClose", String(p.key), ""])
          t.showShot(String(p.shot), Array.isArray(p.edit) ? p.edit.map(String) : [])
          return "ok"
        }
        var n = { key: String(p.key), app: root.plain(p.app, 40), title: root.plain(p.title, 80),
                  body: root.plain(p.body, 200), full: String(p.body || "").replace(/<br\s*\/?>/gi, "\n").replace(/<[^>]*>/g, "").trim().slice(0, 4000), urgent: p.urgent === true, sticky: p.sticky === true,
                  buttons: Array.isArray(p.buttons) ? p.buttons.slice(0, 6).map(function(b) { return root.plain(b, 40) }) : [],
                  image: String(p.image || ""), glyph: String(p.glyph || ""), ms: Number(p.ms) || 0 }
        root.dropNote(n.key, t)
        var rest = t.notes.filter(function(x) { return x.key !== n.key })
        if (rest.length !== t.notes.length) t.notes = t.notes.map(function(x) { return x.key === n.key ? n : x })
        else {
          if (rest.length >= 8) {
            // make room by losing the oldest that is not urgent
            var old = Math.max(0, rest.findIndex(function(x) { return !x.urgent }))
            Quickshell.execDetached(["omarchy-shell", "-q", "notifications", "islandClose", rest[old].key, ""])
            rest.splice(old, 1)
          }
          // urgent ones go ahead of everything that is not
          var at = n.urgent ? rest.filter(function(x) { return x.urgent }).length : rest.length
          rest.splice(at, 0, n)
          t.notes = rest
        }
      } catch (e) { return "bad" }
      return "ok"
    }
    // Sent when Omarchy dismisses a notification or its sender withdraws it.
    function dismiss(key: string): string { root.dropNote(key, null); return "ok" }
    function osd(payload: string): string {
      var t = root.here()
      // "no" leaves the popup to Omarchy, so it is never swallowed.
      if (!t.widget || !t.widget.usable || !t.on("popups") || !t.canFlash) return "no"
      try {
        var p = JSON.parse(payload)
        t.showFlash({ icon: String(p.icon || ""), title: root.plain(p.message, 60), value: p.value >= 0 ? Number(p.value) : -1, kind: "", key: String(p.key || "") }, p.ms > 0 ? p.ms : 1600)
      } catch (e) { return "bad" }
      return "ok"
    }
  }

  // ---- what is showing ----
  property bool forced: false
  property bool hovered: false
  readonly property bool open: forced || hovered || dropping || draggingOut

  // Live activities, most important first. The first takes the pill, the
  // second splits off into a bubble.
  readonly property var live: {
    var list = []
    if (claudeNeeds) list.push("claude")
    if (recording && on("recording")) list.push("record")
    if (hasTimer) list.push("timer")
    if (job) list.push("job")
    if (term) list.push("term")
    if (download) list.push("download")
    if (claudeTop && !claudeNeeds) list.push("claude")
    if (hasMedia) list.push("media")
    // Music keeps the pill; the others fit a bubble better.
    if (list.length > 1 && hasMedia && !claudeNeeds && list.indexOf("record") < 0) { list.splice(list.indexOf("media"), 1); list.unshift("media") }
    return list
  }
  // While recording, hovering shows a small bar with Stop instead of the whole card.
  property bool more: false
  onHoveredChanged: if (!hovered) more = false
  readonly property bool recordControls: on("stopbutton") && primary === "record" && !more && !forced && !dropping && !draggingOut
  readonly property string primary: live.length ? live[0] : "idle"
  readonly property string secondary: live.length > 1 ? live[1] : ""
  readonly property string mode: searching ? "search" : settingsOpen ? "settings" : urgent ? "notify" : dropping || draggingOut ? "expanded" : shotShown ? "shot" : warnAt ? "battery" : qr.shown ? "qr" : scanner.shown ? "scan" : card ? "drive" : note ? "notify" : open ? (recordControls ? "recordctl" : "expanded") : flash ? "flash" : primary

  readonly property int small: barHeight - 2
  // where the row of toggles starts, then the row, then a running timer
  readonly property int toggleTop: hasMedia ? (lyrics.available ? 204 : 156) : 76
  readonly property int baseHeight: toggleTop + 46 + (hasTimer ? 32 : 0)
  property string hint: ""
  onOpenChanged: if (!open) hint = ""
  readonly property int claudeHeight: claudeList.length ? Math.min(3, claudeList.length) * 24 + 6 : 0
  readonly property int driveHeight: Math.min(2, driveList.length) * 34
  readonly property var useList: on("privacy") && on("micapps") ? privacy.uses.slice(0, 3) : []
  readonly property int useHeight: useList.length ? useList.length * 22 + 6 : 0
  readonly property int shelfHeight: on("shelf") && (shelf.length || dropping) ? 78 : 0
  readonly property var size: {
    switch (mode) {
    case "expanded": return Qt.size(hasMedia || shelfHeight ? 380 : 340, baseHeight + claudeHeight + driveHeight + useHeight + shelfHeight)
    case "search": return Qt.size(440, 56 + (results.length ? Math.min(9, results.length) * 40 + 8 : 48))
    case "settings": return Qt.size(600, 370)
    case "battery": return Qt.size(380, 92)
    case "drive": return Qt.size(400, 92)
    case "download": return Qt.size(270, small)
    case "shot": return Qt.size(on("shotextras") ? 516 : 400, 96)
    case "qr": return Qt.size(280, 310)
    case "scan": return Qt.size(420, 136)
    case "notify": return noteOpen ? Qt.size(440, noteWords.y + Math.min(240, noteText.implicitHeight) + noteButtons.height + 26) : Qt.size(400, 72)
    case "claude": return Qt.size(220, small)
    case "flash": return flash.kind === "headset" ? Qt.size(320, 72) : Qt.size(flash.title ? 300 : 240, small)
    case "media": return Qt.size(singing ? 420 : 230, small)
    case "record": return Qt.size(130, small)
    case "recordctl": return Qt.size(250, 46)
    case "timer": return Qt.size(130, small)
    case "job": return Qt.size(250, small)
    case "term": return Qt.size(280, small)
    default: return Qt.size(90, small)
    }
  }
  readonly property bool bubbled: secondary !== "" && !settingsOpen && !warnAt && !qr.shown && !scanner.shown && !card && !shotShown && !searching && !open && !flash && !note
  // Room kept in the bar: the compact shape, mirrored for the bubble so the pill
  // stays in the middle. Opening the island never pushes the bar around.
  readonly property int reservedWidth: {
    var w = flash ? (flash.title ? 300 : 240)
      : primary === "media" ? (singing ? 420 : 230) : primary === "claude" ? 220 : primary === "download" ? 270 : primary === "job" ? 250 : primary === "term" ? 280 : primary === "idle" ? 90 : 130
    return w + (secondary !== "" ? 2 * (small + 8) : 0) + (on("privacy") && (privacy.mic || privacy.camera) ? 40 : 12)
  }

  Timer { id: openDelay; interval: 110; onTriggered: root.hovered = true }
  Timer { id: closeDelay; interval: 500; onTriggered: root.hovered = false }

  Timer { id: hush; interval: 500 }
  onSearchingChanged: {
    if (searching) dealRows()
    else { hush.restart(); openDelay.stop(); closeDelay.stop(); hovered = false }
  }

  component Spring: SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.3 }
  component Layer: Item {
    id: sheet
    property bool active: false
    // Out of focus while arriving or leaving. The effect exists only meanwhile.
    property real soft: active ? 0 : 1
    Behavior on soft { enabled: root.animate; NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
    layer.enabled: root.animate && visible && soft > 0.01
    layer.effect: MultiEffect { autoPaddingEnabled: false; blurEnabled: true; blurMax: 24; blur: sheet.soft }
    anchors.fill: parent
    opacity: active ? 1 : 0
    scale: active ? 1 : 0.92
    visible: opacity > 0.01 && (active || !root.searching)
    enabled: active
    Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  }
  component Glyph: PlainText {
    font.pixelSize: 14
    horizontalAlignment: Text.AlignHCenter
  }
  component Meter: Rectangle {
    property real value: 0
    height: 5
    radius: 2.5
    color: "#3a3a3c"
    Rectangle {
      height: parent.height
      radius: parent.radius
      color: root.accent
      width: parent.width * Math.max(0, Math.min(1, parent.value))
      Behavior on width { enabled: root.animate; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    }
  }
  component Art: ClippingRectangle {
    color: "#2c2c2e"
    radius: width * 0.28
    Glyph { anchors.centerIn: parent; text: "󰎇"; color: root.dim; visible: root.artUrl === "" }
    Image {
      anchors.fill: parent
      source: root.artUrl
      sourceSize: Qt.size(160, 160)
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }
  }
  component Control: Item {
    property alias text: glyph.text
    property alias motion: glyph.motion
    property int glyphSize: 22
    signal pressed()
    width: 44; height: 36
    scale: area.pressed ? 0.85 : area.containsMouse ? 1.12 : 1
    Behavior on scale { enabled: root.animate; Spring {} }
    onTextChanged: if (motion === "flip") glyph.play()
    MoveIcon { id: glyph; anchors.centerIn: parent; font.pixelSize: parent.glyphSize }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: { if (glyph.motion !== "flip") glyph.play(); parent.pressed() } }
  }

  // Handlers sit on the island and the bubble themselves: one underneath them
  // loses the pointer as soon as it reaches a button, and the island shuts.
  readonly property bool pointerOn: pillHover.hovered || bubbleHover.hovered
  onPointerOnChanged: {
    if (pointerOn) { closeDelay.stop(); if (!hush.running) openDelay.start() }
    else { openDelay.stop(); closeDelay.restart() }
  }

  // Input area: the island and its bubble.
  Item {
    id: hit
    x: pill.x
    y: root.atBottom ? pill.y : 0
    width: pill.width + (bubble.visible ? bubble.width + 8 : 0)
    height: root.atBottom ? root.height - pill.y : pill.y + pill.height
    DropArea {
      anchors.fill: parent
      onEntered: function(drag) { if (drag.hasUrls && root.on("shelf")) { drag.accept(Qt.CopyAction); root.dropping = true } }
      onPositionChanged: function(drag) {
        var top = (root.atBottom ? 0 : pill.y) + root.baseHeight + root.claudeHeight + root.driveHeight + root.useHeight
        root.overSend = root.on("phone") && root.shelfHeight > 0 && drag.y >= top && drag.x > width / 2
      }
      onExited: { root.dropping = false; root.overSend = false }
      onDropped: function(drop) {
        var sending = root.overSend
        root.overSend = false
        root.dropping = false
        if (drop.hasUrls) { if (sending) root.send(drop.urls); else root.hold(drop.urls); drop.accept(Qt.CopyAction) }
        if (sending) { root.hovered = false; return }
        openDelay.stop(); root.hovered = true; closeDelay.restart()
      }
    }
    WheelHandler {
      enabled: !root.searching && !root.settingsOpen
      onWheel: function(event) {
        if (root.sink && root.sink.audio && event.angleDelta.y !== 0)
          root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05)))
      }
    }
  }

  // The liquid neck that stretches and snaps as the bubble splits off.
  Shape {
    id: neck
    readonly property real r: root.small / 2
    readonly property real gap: bubble.sep * (root.small + 8) - root.small
    readonly property real ax: pill.x + pill.width - r
    readonly property real bx: bubble.x + r
    readonly property real cy: root.atBottom ? root.height - 1 - r : 1 + r
    readonly property real edge: r * 0.92
    readonly property real waist: edge * (1 - Math.max(0, gap) / 7)
    readonly property real pinch: 2 * waist - edge
    visible: root.theme !== "glass" && bubble.visible && gap < 7 && gap > -r
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      fillColor: root.fill
      strokeColor: "transparent"
      startX: neck.ax; startY: neck.cy - neck.edge
      PathQuad { x: neck.bx; y: neck.cy - neck.edge; controlX: (neck.ax + neck.bx) / 2; controlY: neck.cy - neck.pinch }
      PathLine { x: neck.bx; y: neck.cy + neck.edge }
      PathQuad { x: neck.ax; y: neck.cy + neck.edge; controlX: (neck.ax + neck.bx) / 2; controlY: neck.cy + neck.pinch }
    }
  }

  // Urgent: rings break off the island three times, it shakes, and then its
  // edge breathes red until you deal with it.
  property real beat: 0
  property real throb: 1
  ParallelAnimation {
    id: alarm
    SequentialAnimation {
      loops: 3
      NumberAnimation { target: root; property: "beat"; from: 0; to: 1; duration: Style.duration(650); easing.type: Easing.OutCubic }
    }
    ScriptAction { script: shaker.restart() }
    onStopped: root.beat = 0
  }
  SequentialAnimation {
    running: root.mode === "notify" && root.urgent && root.animate; loops: Animation.Infinite
    onRunningChanged: if (!running) root.throb = 1
    NumberAnimation { target: root; property: "throb"; to: 0.3; duration: 700; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "throb"; to: 1; duration: 700; easing.type: Easing.InOutSine }
  }
  Repeater {
    model: 2
    Rectangle {
      required property int index
      readonly property real spread: Math.max(0, Math.min(1, root.beat * 1.35 - index * 0.35))
      visible: root.mode === "notify" && root.urgent && spread > 0 && spread < 1
      x: pill.x - 22 * spread; y: pill.y - 22 * spread
      width: pill.width + 44 * spread; height: pill.height + 44 * spread
      radius: pill.radius + 22 * spread
      color: "transparent"
      border.color: "#ff453a"
      border.width: 3 * (1 - spread) + 1
      opacity: 1 - spread
    }
  }

  Rectangle {
    id: pill
    property real shake: 0
    x: Math.round((root.width - width) / 2) + shake
    y: root.atBottom ? root.height - height - 1 : 1
    SequentialAnimation {
      id: shaker
      loops: 3
      NumberAnimation { target: pill; property: "shake"; to: 9; duration: 50 }
      NumberAnimation { target: pill; property: "shake"; to: -9; duration: 100 }
      NumberAnimation { target: pill; property: "shake"; to: 0; duration: 50 }
      PauseAnimation { duration: 180 }
    }
    // Grows like a drop: the side it is mostly growing on runs past the size
    // and comes back once, the other follows. Search gets a plain glide, whose
    // big list must not overshoot. Whichever takes over starts from the
    // current size.
    function resize() {
      var w = root.size.width, h = root.size.height
      if (!root.animate) { dropW.stop(); dropH.stop(); slideW.stop(); slideH.stop(); swell.stop(); bulge = 0; width = w; height = h; return }
      var glide = root.searching || glideDone.running
      if (glide) { dropW.stop(); dropH.stop() } else { slideW.stop(); slideH.stop() }
      // Already on the way somewhere, or moving fast: no stretch.
      var quick = root.hurried || dropW.running || dropH.running || slideW.running || slideH.running
      var dw = w - width, dh = h - height
      // In search only on opening, not each time typing lengthens the list.
      if (!quick && (!glide || dw > 0) && dh > 40 && dh > dw / 2) swell.restart()
      head(glide ? slideW : dropW, width, w, !quick && dw > 0 && dw >= dh)
      head(glide ? slideH : dropH, height, h, !quick && dh > 0 && dh > dw)
    }
    function head(motion, now, goal, leads) {
      if (motion.running ? motion.to === goal : now === goal) return
      motion.stop()
      motion.to = goal
      if (motion === dropW || motion === dropH) {
        var grows = goal > now
        motion.easing.type = leads ? Easing.OutBack : Easing.OutCubic
        // a long way needs less, or the drop looks thrown
        motion.easing.overshoot = goal - now > 200 ? 0.9 : 1.4
        motion.duration = Style.duration(!grows ? 260 : leads ? 340 : 380)
      }
      motion.start()
    }
    Component.onCompleted: { width = root.size.width; height = root.size.height }
    Connections {
      target: root
      function onSizeChanged() { Qt.callLater(pill.resize) }
      function onSearchingChanged() { if (!root.searching) glideDone.restart() }
    }
    Timer { id: glideDone; interval: 300 }
    NumberAnimation { id: dropW; target: pill; property: "width" }
    NumberAnimation { id: dropH; target: pill; property: "height" }
    NumberAnimation { id: slideW; target: pill; property: "width"; duration: Style.duration(root.searching ? 200 : 160); easing.type: Easing.OutCubic }
    NumberAnimation { id: slideH; target: pill; property: "height"; duration: Style.duration(root.searching ? 200 : 160); easing.type: Easing.OutCubic }
    // The bottom hangs rounder for a moment while it falls open.
    property real bulge: 0
    SequentialAnimation {
      id: swell
      NumberAnimation { target: pill; property: "bulge"; to: 1; duration: Style.duration(130); easing.type: Easing.OutSine }
      NumberAnimation { target: pill; property: "bulge"; to: 0; duration: Style.duration(260); easing.type: Easing.InOutSine }
    }
    radius: Math.min(height / 2, 30)
    bottomLeftRadius: Math.min(height / 2, radius + bulge * 16)
    bottomRightRadius: bottomLeftRadius
    color: root.fill
    clip: true
    readonly property bool alarmed: root.mode === "notify" && root.urgent
    border.width: alarmed || root.searching && root.armed ? 2 : 1
    border.color: alarmed ? Qt.rgba(1, 0.27, 0.23, root.throb) : root.searching && root.armed ? "#ff453a" : root.edge
    HoverHandler { id: pillHover; margin: 2 }
    // Clicks on blank space stay here instead of reaching what closes the panel.
    MouseArea { anchors.fill: parent; enabled: root.searching || root.settingsOpen }

    // idle: a camera dot, so it reads as a notch
    Layer {
      active: root.mode === "idle" && (!root.on("shelf") || root.shelf.length === 0)
      Rectangle { anchors.centerIn: parent; anchors.horizontalCenterOffset: 26; width: 7; height: 7; radius: 3.5; color: toggles.warning ? "#ff453a" : "#161a2b" }
    }

    Layer {
      active: root.mode === "media"
      Art { x: 6; anchors.verticalCenter: parent.verticalCenter; width: root.small - 6; height: width }
      Karaoke {
        visible: root.singing
        x: 34; width: parent.width - 68; height: parent.height
        text: lyrics.line; fraction: lyrics.fraction; tint: "#ffffff"; size: Style.font.bodySmall
      }
      PlainText {
        visible: !root.singing
        anchors.centerIn: parent
        width: parent.width - 80
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Style.font.bodySmall
        text: root.player ? root.player.trackTitle : ""
      }
      Bars { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; playing: root.playing; tint: root.accent }
    }

    Layer {
      active: root.mode === "flash" && !!root.flash && root.flash.kind === "headset"
      Headset {
        anchors.fill: parent
        running: root.mode === "flash" && !!root.flash && root.flash.kind === "headset"
        device: root.flash && root.flash.kind === "headset" ? root.flash.device : null
      }
    }

    Layer {
      id: flashLayer
      active: root.mode === "flash" && !(root.flash && root.flash.kind === "headset")
      readonly property string kind: root.flash ? root.flash.kind : ""
      Liquid {
        anchors.fill: parent; anchors.margins: 2; radius: height / 2
        visible: flashLayer.kind === "charge" || flashLayer.kind === "unplug"
        running: root.mode === "flash" && visible
        tint: flashLayer.kind === "unplug" && root.charge <= 20 ? "#ff453a" : flashLayer.kind === "unplug" && root.charge <= 40 ? "#ff9f0a" : "#30d158"
        level: root.flash ? Math.max(0, root.flash.value) : 0
      }
      Check { x: 10; anchors.verticalCenter: parent.verticalCenter; visible: flashLayer.kind === "done"; running: root.mode === "flash" && flashLayer.kind === "done" }
      Bell {
        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; font.pixelSize: 15; color: "#ff9f0a"
        visible: flashLayer.kind === "alarm"; running: root.mode === "flash" && flashLayer.kind === "alarm"; trigger: root.flash
      }
      ClaudeStar {
        x: 8; anchors.verticalCenter: parent.verticalCenter; tint: "#ff9f0a"
        visible: flashLayer.kind === "knock"; knocking: root.mode === "flash" && flashLayer.kind === "knock"
      }
      MoveIcon {
        x: 10; anchors.verticalCenter: parent.verticalCenter; width: 18; font.pixelSize: 14
        visible: flashLayer.kind === "" || flashLayer.kind === "charge" || flashLayer.kind === "unplug" || flashLayer.kind === "fail"
        text: root.flash ? root.flash.icon : ""
        color: flashLayer.kind === "charge" || flashLayer.kind === "unplug" ? "#ffffff" : flashLayer.kind === "fail" ? "#ff453a" : root.accent
        motion: {
          var f = root.flash
          if (!f) return "pop"
          if (flashLayer.kind === "charge" || f.icon === "󰁹") return "drop"
          if (f.icon === "󰖁" || f.icon === "󰂲" || f.kind === "fail") return "shake"
          if (String(f.key || "").indexOf("brightness") >= 0) return "flare"
          if (String(f.key || "").indexOf("volume") >= 0 || f.icon === "󰖀" || f.icon === "󰕾") return "recoil"
          return "pop"
        }
        trigger: root.flash
      }
      PlainText {
        x: 36; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - (root.flash && root.flash.value >= 0 ? 130 : 48)
        visible: text !== ""
        text: root.flash ? root.flash.title : ""
      }
      // charging and unplugging say the number; the liquid already shows the level
      PlainText {
        readonly property bool power: flashLayer.kind === "charge" || flashLayer.kind === "unplug"
        visible: power
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        text: root.charge + "%"
      }
      Meter {
        visible: !!root.flash && root.flash.value >= 0 && flashLayer.kind !== "charge" && flashLayer.kind !== "unplug"
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        width: root.flash && root.flash.title ? 70 : parent.width - 56
        value: root.flash ? root.flash.value : 0
      }
    }

    Layer {
      active: root.mode === "timer"
      TimerRing { x: 11; anchors.verticalCenter: parent.verticalCenter; remaining: root.timerLength > 0 ? (root.timerEnd - root.now) / root.timerLength : 0 }
      PlainText { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; color: "#ff9f0a"; text: root.clock(root.timerEnd - root.now) }
    }

    Layer {
      active: root.mode === "record"
      Ripple { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 9; tint: "#ff453a"; running: root.mode === "record" }
      Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 9; height: 9; radius: 4.5; color: "#ff453a" }
      PlainText { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; color: "#ff453a"; text: root.clock(root.now - root.recordStart) }
    }

    Layer {
      active: root.mode === "recordctl"
      MouseArea { anchors.fill: parent; onClicked: root.more = true }
      Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; radius: 5; color: "#ff453a" }
      PlainText { x: 36; anchors.verticalCenter: parent.verticalCenter; color: "#ff453a"; text: root.clock(root.now - root.recordStart) }
      PlainText { x: 92; anchors.verticalCenter: parent.verticalCenter; color: root.dim; font.pixelSize: 10; text: "more" }
      Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
        width: 92; height: 30; radius: 15; color: halt.containsMouse ? "#ff6961" : "#ff453a"
        scale: halt.pressed ? 0.92 : 1
        PlainText { anchors.centerIn: parent; font.bold: true; text: "󰓛  Stop" }
        MouseArea {
          id: halt; anchors.fill: parent; hoverEnabled: true
          onClicked: Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"])
        }
      }
    }

    Layer {
      active: root.mode === "job"
      Liquid {
        anchors.fill: parent; anchors.margins: 2; radius: height / 2
        running: root.mode === "job"; tint: root.accent
        level: root.job && root.job.progress >= 0 ? root.job.progress : 1
        opacity: root.job && root.job.progress >= 0 ? 1 : 0.4
      }
      // three dots passing a bounce along
      Row {
        x: 12; anchors.verticalCenter: parent.verticalCenter; spacing: 3
        Repeater {
          model: 3
          Rectangle {
            id: dot
            required property int index
            width: 4; height: 4; radius: 2; color: "#ffffff"
            transform: Translate { id: hop }
            SequentialAnimation {
              running: root.mode === "job" && root.animate
              PauseAnimation { duration: dot.index * 120 }
              SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation { target: hop; property: "y"; to: -5; duration: 200; easing.type: Easing.OutQuad }
                NumberAnimation { target: hop; property: "y"; to: 0; duration: 200; easing.type: Easing.InQuad }
                PauseAnimation { duration: 400 }
              }
            }
          }
        }
      }
      PlainText { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 90; text: root.job ? root.job.title : "" }
      PlainText {
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        visible: !!root.job && root.job.progress >= 0
        text: root.job ? Math.round(root.job.progress * 100) + "%" : ""
      }
    }

    Layer {
      active: root.mode === "term"
      // a ring going round while the command runs
      Rectangle {
        x: 12; anchors.verticalCenter: parent.verticalCenter
        width: 13; height: 13; radius: 6.5; color: "transparent"; border.width: 2; border.color: "#33ffffff"
        Rectangle {
          width: 5; height: 5; radius: 2.5; color: root.accent; x: 4; y: -1.5
          transform: Rotation { origin.x: 2.5; origin.y: 8; RotationAnimation on angle { running: root.mode === "term" && root.animate; from: 0; to: 360; duration: 1100; loops: Animation.Infinite } }
        }
      }
      PlainText { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 34 - termClock.width - 24; elide: Text.ElideRight; text: root.term ? root.term.title : "" }
      PlainText { id: termClock; anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; color: root.accent; text: root.term ? root.clock(root.now - root.term.at) : "" }
    }

    Layer {
      active: root.mode === "idle" && root.on("shelf") && root.shelf.length > 0
      MoveIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "󰉋"; color: root.accent; font.pixelSize: 14; motion: "hop"; trigger: root.shelf.length + root.mode }
      PlainText { x: 34; anchors.verticalCenter: parent.verticalCenter; text: String(root.shelf.length) }
    }

    Layer {
      active: root.mode === "claude"
      ClaudeStar {
        x: 9; anchors.verticalCenter: parent.verticalCenter
        busy: root.mode === "claude" && !root.claudeNeeds
        knocking: root.mode === "claude" && !!root.claudeNeeds
        tint: root.claudeNeeds ? "#ff9f0a" : "#d97757"
      }
      PlainText { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 120; text: root.claudeTop ? root.claudeTop.name : "" }
      PlainText {
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        color: root.claudeNeeds ? "#ff9f0a" : root.dim
        text: root.claudeNeeds ? "needs you" : "working"
        SequentialAnimation on opacity {
          running: root.mode === "claude" && !root.claudeNeeds; loops: Animation.Infinite
          onRunningChanged: if (!running) parent.opacity = 1
          NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
          NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
      }
    }

    Layer {
      active: root.mode === "search"
      onActiveChanged: if (active) { field.text = ""; field.forceActiveFocus() }
      Glyph {
        id: lens
        x: 18; y: 18; text: root.level ? "󰁍" : "󰍉"; font.pixelSize: 18; color: root.accent
        MouseArea { anchors.fill: parent; anchors.margins: -8; enabled: root.level !== ""; onClicked: root.back() }
        transform: Translate { id: peer }
        // leans towards what you type
        Connections { target: field; function onTextChanged() { if (root.animate) look.restart() } }
        SequentialAnimation {
          id: look
          ParallelAnimation {
            NumberAnimation { target: peer; property: "x"; to: 3; duration: 70 }
            NumberAnimation { target: lens; property: "scale"; to: 1.2; duration: 70 }
          }
          ParallelAnimation {
            NumberAnimation { target: peer; property: "x"; to: 0; duration: 220; easing.type: Easing.OutBack }
            NumberAnimation { target: lens; property: "scale"; to: 1; duration: 220; easing.type: Easing.OutBack }
          }
        }
      }
      TextInput {
        id: field
        x: 48; y: 16; width: parent.width - 68; height: 24
        focus: root.searching
        clip: true
        color: "#ffffff"
        selectionColor: root.accent
        font.family: Style.font.family
        font.pixelSize: 16
        verticalAlignment: TextInput.AlignVCenter
        onTextChanged: root.query = text
        // A held Enter repeats; only real presses count.
        Keys.onReturnPressed: function(e) { if (!e.isAutoRepeat) root.run(root.results[root.picked]) }
        Keys.onEnterPressed: function(e) { if (!e.isAutoRepeat) root.run(root.results[root.picked]) }
        Keys.onEscapePressed: if (root.level) root.back(); else root.searching = false
        // Backspace or Left in an empty box steps out; Right steps in.
        Keys.onPressed: function(e) {
          var row = root.results[root.picked]
          if ((e.key === Qt.Key_Backspace || e.key === Qt.Key_Left) && field.text === "" && root.level) { root.back(); e.accepted = true }
          else if (e.key === Qt.Key_Right && field.text === "" && row && row.folder) { root.run(row); e.accepted = true }
        }
        Keys.onUpPressed: { root.settleRows(); root.picked = Math.max(0, root.picked - 1) }
        Keys.onDownPressed: { root.settleRows(); root.picked = Math.max(0, Math.min(root.results.length - 1, root.picked + 1)) }
        Keys.onTabPressed: { root.settleRows(); root.picked = (root.picked + 1) % Math.max(1, root.results.length) }
        PlainText { anchors.fill: parent; visible: field.text === ""; color: root.dim; font.pixelSize: 16; text: root.levelName ? "Search " + root.levelName : "Search, or do math" }
      }
      // behind the rows, clipped to the list
      Item {
        x: rows.x; y: rows.y; width: rows.width; height: rows.height
        clip: true
        MotionBar {
          width: parent.width
          color: "#2c2c2e"
          visible: root.picked < root.listed.length
          index: root.picked
          list: root.listed
          offset: rows.originY - rows.contentY
          flourish: !root.hurried && !calm.running
        }
      }
      ListView {
        id: rows
        x: 10; y: 56; width: parent.width - 20; height: Math.min(9, root.listed.length) * 40
        clip: true
        model: root.listed
        currentIndex: root.picked
        boundsBehavior: Flickable.StopAtBounds
        // A new list resets the view's own index, so bind it again.
        onModelChanged: {
          currentIndex = Qt.binding(function() { return root.picked })
          positionViewAtIndex(root.picked, ListView.Contain)
        }
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Item {
          id: line
          required property var modelData
          required property int index
          width: rows.width; height: 40
          // Only the drawing moves in; the row is where it will be from the start.
          readonly property real dealt: Math.max(0, Math.min(1, (root.deal * 240 - Math.min(8, index) * 16) / 112))
          opacity: dealt * (2 - dealt)
          transform: Translate { x: 14 * (1 - line.dealt) * (1 - line.dealt) }
          Glyph {
            x: 14; anchors.verticalCenter: parent.verticalCenter; width: 24; visible: !line.modelData.entry
            text: line.modelData.file ? (line.modelData.folder_ ? "󰉋" : "󰈔") : line.modelData.glyph || "󰃬"
            font.pixelSize: 18; color: root.armed && root.armed === line.modelData.menu ? "#ff453a" : root.accent
            font.family: line.modelData.font || Style.font.family
          }
          Image {
            x: 14; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24
            sourceSize: Qt.size(48, 48); asynchronous: true
            source: line.modelData.entry ? Quickshell.iconPath(line.modelData.entry.icon, "application-x-executable") : ""
          }
          Rectangle { anchors.fill: parent; radius: 14; color: "#66ff453a"; visible: root.armed !== "" && root.armed === line.modelData.menu; z: -1 }
          PlainText {
            x: 50; anchors.verticalCenter: parent.verticalCenter; width: parent.width * 0.55
            text: root.armed && root.armed === line.modelData.menu ? line.modelData.name + "? Press again" : line.modelData.name
          }
          PlainText {
            anchors.right: parent.right; anchors.rightMargin: line.modelData.folder ? 30 : 14; anchors.verticalCenter: parent.verticalCenter
            width: parent.width * 0.3; horizontalAlignment: Text.AlignRight
            color: root.dim; font.pixelSize: Style.font.bodySmall; elide: line.modelData.file ? Text.ElideLeft : Text.ElideRight
            text: line.modelData.file ? line.modelData.where : line.modelData.detail || ""
          }
          PlainText { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; visible: !!line.modelData.folder; color: root.dim; text: "›"; font.pixelSize: 18 }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            // A row appearing under a resting pointer must not take the highlight.
            onPositionChanged: function(m) {
              var p = mapToItem(root, m.x, m.y)
              if (!root.pointerAt) root.pointerAt = p
              else if (Math.abs(p.x - root.pointerAt.x) > 2 || Math.abs(p.y - root.pointerAt.y) > 2) { root.picked = line.index; root.pointerAt = p }
            }
            onClicked: root.run(line.modelData)
          }
        }
      }
      PlainText { x: 24; y: 68; visible: root.listed.length === 0; color: root.dim; text: files.pending ? "Searching files…" : "Nothing found" }
    }

    Layer {
      active: root.mode === "download"
      Liquid {
        anchors.fill: parent; anchors.margins: 2; radius: height / 2
        running: root.mode === "download"; tint: root.accent
        level: root.download && root.download.progress >= 0 ? root.download.progress : 1
        opacity: root.download && root.download.progress >= 0 ? 1 : 0.4
      }
      Arrow { x: 11; anchors.verticalCenter: parent.verticalCenter; running: root.mode === "download" }
      PlainText { x: 34; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 148; text: root.download ? root.plain(root.download.name, 60) : "" }
      PlainText {
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Style.font.bodySmall
        text: !root.download ? "" : root.download.progress >= 0 ? Math.round(root.download.progress * 100) + "%"
          : root.bytes(root.download.bytes) + (root.download.speed > 0 ? " · " + root.bytes(root.download.speed) + "/s" : "")
      }
    }

    Layer {
      active: root.mode === "settings"
      Settings {
        anchors.fill: parent
        disabled: root.disabled; theme: root.theme; accent: root.accent
        onToggle: function(feature) { root.flip(feature) }
        onPick: function(name) { root.look(name) }
        onClosed: root.settingsOpen = false
      }
    }

    // the way into settings, on the opened island
    Layer {
      active: root.mode === "expanded"
      Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 16; y: root.hasMedia ? 118 : 44
        width: 24; height: 24; radius: 12
        color: cog.containsMouse ? "#3a3a3c" : "transparent"
        PlainText { anchors.centerIn: parent; text: "󰒓"; color: root.dim; rotation: cog.containsMouse ? 90 : 0; Behavior on rotation { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutBack } } }
        MouseArea { id: cog; anchors.fill: parent; hoverEnabled: true; onClicked: root.settingsOpen = true }
      }
    }

    Layer {
      id: batteryLayer
      active: root.mode === "battery"
      Liquid {
        anchors.fill: parent; anchors.margins: 2; radius: 28
        running: batteryLayer.active; tint: "#ff453a"
        level: root.warnAt / 100
      }
      Rectangle {
        anchors.fill: parent; radius: 30; color: "transparent"
        border.width: 2; border.color: "#ff453a"
        SequentialAnimation on opacity {
          running: batteryLayer.active && root.animate; loops: Animation.Infinite
          NumberAnimation { from: 0.1; to: 1; duration: 500; easing.type: Easing.InOutSine }
          NumberAnimation { to: 0.1; duration: 500; easing.type: Easing.InOutSine }
        }
      }
      MoveIcon { x: 20; y: 28; width: 34; font.pixelSize: 30; color: "#ff453a"; text: "󰂃"; motion: "shake"; trigger: root.warnAt }
      PlainText { x: 68; y: 24; font.bold: true; font.pixelSize: Style.font.subtitle; text: "Low battery" }
      PlainText { x: 68; y: 48; text: root.warnAt + "% left" }
      Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
        width: 108; height: 32; radius: 16
        color: saver.containsMouse ? "#3a3a3c" : "#1c1c1e"
        scale: saver.pressed ? 0.92 : 1
        PlainText { anchors.centerIn: parent; text: "Power saver"; color: "#ffd60a" }
        MouseArea {
          id: saver
          anchors.fill: parent
          hoverEnabled: true
          onClicked: {
            Quickshell.execDetached(["powerprofilesctl", "set", "power-saver"])
            root.warnAt = 0
            root.announce("󰌪", "Power saver on", -1, 2500, "done")
          }
        }
      }
    }

    Layer {
      active: root.mode === "drive"
      MoveIcon { x: 18; y: 24; width: 40; font.pixelSize: 34; color: root.accent; text: "󰕓"; motion: "drop"; trigger: root.card }
      PlainText { x: 72; y: 14; width: parent.width - 90; font.bold: true; text: root.card ? root.plain(root.card.name, 40) : "" }
      PlainText {
        x: 72; y: 33; width: 170; color: root.dim; font.pixelSize: Style.font.bodySmall
        text: !root.card ? "" : root.card.free >= 0 ? root.bytes(root.card.free) + " free of " + root.bytes(root.card.size) : root.bytes(root.card.size)
      }
      Meter {
        x: 72; y: 62; width: 140
        visible: !!root.card && root.card.free >= 0
        value: root.card && root.card.size > 0 ? 1 - root.card.free / root.card.size : 0
      }
      Row {
        anchors.right: parent.right; anchors.rightMargin: 14; y: 46; spacing: 8
        Repeater {
          model: ["Open", "Eject"]
          Rectangle {
            required property string modelData
            width: 66; height: 28; radius: 14
            visible: modelData === "Eject" || (!!root.card && root.card.mount !== "")
            color: press.containsMouse ? "#3a3a3c" : "#1c1c1e"
            scale: press.pressed ? 0.9 : 1
            PlainText { anchors.centerIn: parent; text: parent.modelData }
            MouseArea {
              id: press
              anchors.fill: parent
              hoverEnabled: true
              onClicked: {
                if (parent.modelData === "Eject") drives.eject(root.card)
                else { Quickshell.execDetached(["xdg-open", root.card.mount]); root.card = null }
              }
            }
          }
        }
      }
    }

    Layer {
      active: root.mode === "expanded"
      Repeater {
        model: root.driveList.slice(0, 2)
        Item {
          id: entry
          required property var modelData
          required property int index
          x: 22; y: root.baseHeight + root.claudeHeight + index * 34; width: parent.width - 44; height: 30
          PlainText { anchors.verticalCenter: parent.verticalCenter; text: "󰕓"; color: root.accent; font.pixelSize: 16 }
          PlainText { x: 26; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; text: root.plain(entry.modelData.name, 40) }
          Rectangle {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            width: 62; height: 24; radius: 12; color: out.containsMouse ? "#3a3a3c" : "#1c1c1e"
            PlainText { anchors.centerIn: parent; text: "Eject" }
            MouseArea { id: out; anchors.fill: parent; hoverEnabled: true; onClicked: drives.eject(entry.modelData) }
          }
        }
      }
    }

    Layer {
      active: root.mode === "scan"
      PlainText { x: 22; y: 14; font.bold: true; text: scanner.secret ? "󰐲  Sign-in setup code" : scanner.link ? "󰐲  Link found" : "󰐲  QR code" }
      PlainText {
        x: 22; y: 38; width: parent.width - 44; color: root.dim
        wrapMode: Text.WrapAnywhere; maximumLineCount: 3; elide: Text.ElideRight
        text: scanner.secret ? "Hidden because it holds a secret. Copy it if you need it." : scanner.result
      }
      Row {
        anchors.right: parent.right; anchors.rightMargin: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; spacing: 8
        Repeater {
          model: scanner.link ? ["Dismiss", "Copy", "Open"] : ["Dismiss", "Copy"]
          Rectangle {
            id: choice
            required property string modelData
            width: 84; height: 28; radius: 14
            color: modelData === "Open" ? root.accent : press.containsMouse ? "#3a3a3c" : "#1c1c1e"
            PlainText { anchors.centerIn: parent; text: choice.modelData; color: choice.modelData === "Open" ? "#000000" : "#ffffff" }
            MouseArea {
              id: press; anchors.fill: parent; hoverEnabled: true
              onClicked: if (choice.modelData === "Open") scanner.open(); else if (choice.modelData === "Copy") scanner.copy(); else scanner.close()
            }
          }
        }
      }
    }

    Layer {
      active: root.mode === "qr"
      MouseArea { anchors.fill: parent; onClicked: qr.close() }
      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter; y: 18; width: 244; height: 244; radius: 14; color: "#ffffff"
        Image { anchors.fill: parent; anchors.margins: 6; source: qr.source; cache: false; smooth: false; fillMode: Image.PreserveAspectFit }
      }
      PlainText { x: 18; y: 272; width: parent.width - 36; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: qr.label }
      PlainText { x: 18; y: 290; width: parent.width - 36; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 9; color: root.dim; text: "Scan it, then click to close" }
    }

    Layer {
      active: root.mode === "shot"
      ShotCard { id: shot; anchors.fill: parent; extras: root.on("shotextras"); onFinished: root.shotShown = false; onSaid: function(icon, text) { root.announce(icon, text, -1, 2600) } }
    }

    Layer {
      active: root.mode === "notify"
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // left click opens it up; right click throws it away
        onClicked: function(m) {
          if (m.button === Qt.RightButton) root.closeNote(false)
          else if (!root.noteOpen) root.openedNote = root.note.key
        }
      }
      ClippingRectangle {
        x: 16; y: 16; width: 40; height: 40; radius: 11; color: "#2c2c2e"
        Bell {
          anchors.centerIn: parent; font.pixelSize: 20; color: root.urgent ? "#ff453a" : root.accent
          text: root.note && root.note.glyph ? root.note.glyph : "󰂚"
          running: root.mode === "notify"; trigger: root.note
        }
        Image {
          anchors.fill: parent; asynchronous: true; sourceSize: Qt.size(80, 80); fillMode: Image.PreserveAspectCrop
          source: root.note ? root.note.image : ""
        }
      }
      PlainText { x: 68; y: 14; width: parent.width - 86; font.bold: true; text: root.note ? root.note.title : "" }
      PlainText { x: 68; y: 36; width: parent.width - 86; visible: root.noteOpen; color: root.dim; font.pixelSize: Style.font.bodySmall; text: root.note ? root.note.app : "" }
      Flickable {
        id: noteWords
        x: 16; y: 66; width: parent.width - 32; height: Math.min(240, noteText.implicitHeight)
        visible: root.noteOpen
        contentHeight: noteText.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        PlainText { id: noteText; width: noteWords.width; wrapMode: Text.Wrap; text: root.note ? root.note.full || root.note.body || root.note.app : "" }
      }
      Flow {
        id: noteButtons
        visible: root.noteOpen
        x: 14; width: parent.width - 28
        anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        layoutDirection: Qt.RightToLeft
        spacing: 8
        Repeater {
          // right to left: Open sits at the end, the sender's own in order before it
          model: [{ label: "Open", at: -1 }].concat((root.note ? root.note.buttons : []).map(function(b, i) { return { label: b, at: i } }).reverse(),
            [{ label: "Dismiss", at: -2 }])
          Rectangle {
            id: key
            required property var modelData
            readonly property bool main: modelData.at === -1
            width: Math.min(200, Math.max(96, caption.implicitWidth + 28)); height: 30; radius: 15
            color: main ? (root.urgent ? "#ff453a" : root.accent) : "#1c1c1e"
            border.width: modelData.at >= 0 ? 1 : 0
            border.color: root.urgent ? "#ff453a" : root.accent
            opacity: noteGuard.running ? 0.45 : choose.containsMouse ? 0.85 : 1
            scale: choose.pressed ? 0.95 : 1
            PlainText { id: caption; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 20); text: key.modelData.label; font.pixelSize: Style.font.bodySmall }
            MouseArea {
              id: choose
              anchors.fill: parent; hoverEnabled: true
              onClicked: {
                if (noteGuard.running) return
                if (key.modelData.at >= 0) root.pressNote(key.modelData.at)
                else root.closeNote(key.main)
              }
            }
          }
        }
      }
      PlainText {
        x: 68; y: 34; width: parent.width - 86; height: 32
        visible: !root.noteOpen
        verticalAlignment: Text.AlignTop; wrapMode: Text.Wrap; maximumLineCount: 2
        color: root.dim; font.pixelSize: Style.font.bodySmall
        text: root.note ? root.note.body || root.note.app : ""
      }
    }

    // Claude sessions and the shelf sit under the player or the clock.
    Layer {
      active: root.mode === "expanded"
      Column {
        x: 22; y: root.baseHeight; width: parent.width - 44
        Repeater {
          model: root.claudeList.slice(0, 3)
          Item {
            required property var modelData
            width: parent.width; height: 24
            ClaudeStar {
              x: -4; anchors.verticalCenter: parent.verticalCenter; size: 13
              busy: root.mode === "expanded" && parent.modelData.state !== "needs"
              knocking: root.mode === "expanded" && parent.modelData.state === "needs"
              tint: parent.modelData.state === "needs" ? "#ff9f0a" : "#d97757"
            }
            PlainText { x: 22; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; text: parent.modelData.name }
            PlainText {
              anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
              color: parent.modelData.state === "needs" ? "#ff9f0a" : root.dim
              text: parent.modelData.state === "needs" ? "needs you" : "working"
            }
          }
        }
      }
      Column {
        x: 22; y: root.baseHeight + root.claudeHeight + root.driveHeight; width: parent.width - 44
        Repeater {
          model: root.useList
          Item {
            required property var modelData
            width: parent.width; height: 22
            Rectangle { x: 3; anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: parent.modelData.tint }
            PlainText { x: 22; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 100; elide: Text.ElideRight; text: parent.modelData.app }
            PlainText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; color: root.dim; text: parent.modelData.what }
          }
        }
      }
      Rectangle {
        visible: root.shelfHeight > 0
        x: 12; y: root.baseHeight + root.claudeHeight + root.driveHeight + root.useHeight; width: parent.width - 24; height: 68
        radius: 16
        color: root.dropping ? "#2c2c2e" : "#141416"
        border.width: 1
        border.color: root.dropping ? root.accent : "#2c2c2e"
        PlainText { anchors.centerIn: parent; visible: root.shelf.length === 0 && !root.dropping; color: root.dim; text: "Drop to hold" }
        Row {
          anchors.fill: parent; anchors.margins: 4; spacing: 4
          visible: root.dropping
          Repeater {
            model: [{ name: "󰉋  Hold", send: false }].concat(root.on("phone") ? [{ name: "󰄜  Send to phone", send: true }] : [])
            Rectangle {
              required property var modelData
              readonly property bool aimed: root.overSend === modelData.send
              width: root.on("phone") ? (parent.width - 4) / 2 : parent.width; height: parent.height; radius: 13
              color: aimed ? "#3a3a3c" : "transparent"
              border.width: 1; border.color: aimed ? root.accent : "#3a3a3c"
              PlainText { anchors.centerIn: parent; text: parent.modelData.name; color: parent.aimed ? "#ffffff" : root.dim }
            }
          }
        }
        Row {
          visible: !root.dropping
          x: 8; y: 6; spacing: 3
          Repeater {
            model: root.shelf.slice(0, 6)
            Item {
              id: chip
              required property string modelData
              width: 54; height: 58
              NumberAnimation on y { running: root.animate; from: -14; to: 0; duration: 420; easing.type: Easing.OutBounce }
              Drag.active: grab.drag.active
              Drag.dragType: Drag.Automatic
              Drag.supportedActions: Qt.CopyAction
              Drag.mimeData: ({ "text/uri-list": chip.modelData + "\r\n" })
              Drag.onDragStarted: root.draggingOut = true
              Drag.onDragFinished: root.draggingOut = false
              Item { id: ghost }
              MouseArea {
                id: grab
                anchors.fill: parent
                hoverEnabled: true
                drag.target: ghost
                onClicked: Quickshell.execDetached(["xdg-open", chip.modelData])
              }
              ClippingRectangle {
                x: 9; y: 2; width: 36; height: 36; radius: 9; color: "#2c2c2e"
                Glyph { anchors.centerIn: parent; font.pixelSize: 18; text: chip.modelData.indexOf("http") === 0 ? "󰌹" : "󰈔" }
                Image {
                  anchors.fill: parent; asynchronous: true; sourceSize: Qt.size(72, 72); fillMode: Image.PreserveAspectCrop
                  source: /^file:.*\.(png|jpe?g|webp|gif)$/i.test(chip.modelData) ? chip.modelData : ""
                }
              }
              PlainText { y: 40; width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: 9; color: root.dim; text: root.nameOf(chip.modelData) }
              Rectangle {
                visible: grab.containsMouse || remove.containsMouse
                x: 38; y: -2; width: 16; height: 16; radius: 8; color: "#636366"
                Glyph { anchors.centerIn: parent; font.pixelSize: 9; text: "󰅖" }
                MouseArea { id: remove; anchors.fill: parent; hoverEnabled: true; onClicked: root.setShelf(root.shelf.filter(function(u) { return u !== chip.modelData })) }
              }
            }
          }
        }
      }
    }

    Layer {
      active: root.mode === "expanded" && root.hasMedia
      Art { x: 18; y: 18; width: 64; height: 64 }
      Karaoke {
        visible: lyrics.available
        x: 18; y: 154; width: parent.width - 36; height: 22
        text: lyrics.line; fraction: lyrics.fraction; tint: root.accent; size: Style.font.subtitle
      }
      PlainText {
        visible: lyrics.available
        x: 18; y: 178; width: parent.width - 36; horizontalAlignment: Text.AlignHCenter
        color: "#4a4a4e"; font.pixelSize: Style.font.bodySmall; text: lyrics.next
      }
      PlainText { x: 96; y: 28; width: parent.width - 150; font.bold: true; font.pixelSize: Style.font.subtitle; text: root.player ? root.player.trackTitle : "" }
      PlainText { x: 96; y: 52; width: parent.width - 150; color: root.dim; text: root.player ? root.player.trackArtist : "" }
      Bars { x: parent.width - 42; y: 34; height: 22; playing: root.playing; tint: root.accent }
      Meter {
        x: 18; y: 98; width: parent.width - 36
        value: root.player && root.player.length > 0 ? root.player.position / root.player.length : 0
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 112
        spacing: 16
        Control { motion: "left"; text: "󰒮"; onPressed: if (root.player && root.player.canGoPrevious) root.player.previous() }
        Control { motion: "flip"; text: root.playing ? "󰏤" : "󰐊"; glyphSize: 30; onPressed: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
        Control { motion: "right"; text: "󰒭"; onPressed: if (root.player && root.player.canGoNext) root.player.next() }
      }
    }

    Layer {
      active: root.mode === "expanded"
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.toggleTop
        spacing: 6
        Repeater {
          model: toggles.list.length
          Rectangle {
            id: knob
            required property int index
            readonly property var item: toggles.list[index] || ({})
            width: 34; height: 34; radius: 17
            color: item.warn ? "#ff453a" : item.on ? root.accent : tap.containsMouse ? "#3a3a3c" : "#1c1c1e"
            scale: tap.pressed ? 0.88 : tap.containsMouse ? 1.1 : 1
            Behavior on color { enabled: root.animate; ColorAnimation { duration: 180 } }
            Behavior on scale { enabled: root.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            PlainText { anchors.centerIn: parent; font.pixelSize: 15; text: knob.item.icon || ""; color: knob.item.on ? "#000000" : "#ffffff" }
            MouseArea {
              id: tap
              anchors.fill: parent
              hoverEnabled: true
              onContainsMouseChanged: root.hint = containsMouse ? knob.item.name : ""
              onClicked: toggles.press(knob.item.id)
            }
          }
        }
      }
      // the name of the toggle under the pointer, when music has the top
      PlainText {
        visible: root.hasMedia && root.hint !== ""
        anchors.horizontalCenter: parent.horizontalCenter; y: root.toggleTop - 14
        font.pixelSize: Style.font.bodySmall; color: root.dim; text: root.hint
      }
      Rectangle {
        visible: root.hasTimer
        x: 16; y: root.toggleTop + 42; width: parent.width - 32; height: 26; radius: 13
        color: stopper.containsMouse ? "#3a3a3c" : "#1c1c1e"
        PlainText { anchors.centerIn: parent; color: "#ff9f0a"; text: "Cancel timer · " + root.clock(root.timerEnd - root.now) }
        MouseArea { id: stopper; anchors.fill: parent; hoverEnabled: true; onClicked: root.startTimer(0) }
      }
    }

    Layer {
      active: root.mode === "expanded" && !root.hasMedia
      PlainText {
        x: 22; y: 18
        font.pixelSize: 24; font.bold: true
        text: Qt.formatTime(time.date, "h:mm AP")
      }
      PlainText { x: 22; y: 50; width: parent.width - 80; color: root.dim; text: root.hint || Qt.formatDate(time.date, "dddd, MMMM d") }
      PlainText { anchors.right: parent.right; anchors.rightMargin: 22; y: 22; color: root.dim; visible: root.hasBattery; text: "󰁹 " + root.charge + "%" }
    }
  }

  GlowSweep {
    id: glow
    x: pill.x - pad; y: pill.y - pad
    width: pill.width + 2 * pad; height: pill.height + 2 * pad
    corner: pill.radius
    tint: root.accent
  }
  MotionRipple { id: launched; tint: root.accent }

  // Second activity, split off like iOS does.
  Rectangle {
    id: bubble
    width: root.small; height: root.small; radius: width / 2
    y: root.atBottom ? root.height - height - 1 : 1
    property real sep: root.bubbled ? 1 : 0
    Behavior on sep { enabled: root.animate; NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
    x: pill.x + pill.width - width + sep * (width + 8)
    color: root.fill
    border.width: 1
    border.color: root.edge
    visible: sep > 0.02
    HoverHandler { id: bubbleHover; margin: 4 }
    Arrow { anchors.centerIn: parent; visible: root.secondary === "download"; running: visible && bubble.visible; tint: root.accent }
    ClaudeStar { anchors.centerIn: parent; size: 14; visible: root.secondary === "claude"; busy: visible && bubble.visible; opacity: Math.max(0, Math.min(1, bubble.sep * 2 - 1)) }
    TimerRing { anchors.centerIn: parent; visible: root.secondary === "timer"; opacity: Math.max(0, Math.min(1, bubble.sep * 2 - 1)); remaining: root.timerLength > 0 ? (root.timerEnd - root.now) / root.timerLength : 0 }
    Glyph {
      anchors.centerIn: parent
      opacity: Math.max(0, Math.min(1, bubble.sep * 2 - 1))
      visible: root.secondary !== "claude" && root.secondary !== "timer" && root.secondary !== "download"
      text: root.secondary === "record" ? "󰑊" : root.secondary === "timer" ? "󰔛" : root.secondary === "job" ? "󰒓" : root.secondary === "term" ? "󰆍" : "󰎇"
      color: root.secondary === "claude" ? "#d97757" : root.secondary === "record" ? "#ff453a" : root.secondary === "timer" ? "#ff9f0a" : root.accent
    }
  }

  // Privacy dots: orange for the microphone, green for the camera.
  Row {
    x: pill.x + pill.width + (root.bubbled ? bubble.width + 8 : 0) + 3
    y: root.atBottom ? root.height - 1 - (root.small + height) / 2 : 1 + (root.small - height) / 2
    spacing: 3
    Repeater {
      model: [{ on: root.on("privacy") && privacy.mic, tint: "#ff9f0a" }, { on: root.on("privacy") && privacy.camera, tint: "#30d158" }]
      Rectangle {
        required property var modelData
        visible: modelData.on
        width: 7; height: 7; radius: 3.5; color: modelData.tint
        Ripple { anchors.centerIn: parent; size: 7; tint: parent.color; running: false }
        NumberAnimation on scale { running: modelData.on && root.animate; from: 0; to: 1; duration: 380; easing.type: Easing.OutBack }
      }
    }
  }

  SystemClock { id: time; precision: SystemClock.Minutes }
}
