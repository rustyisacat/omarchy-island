import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire

// Clipboard, emoji, sound, Bluetooth and Wi-Fi as pages of the island's search.
// A row is { key, name, detail, glyph, act, keep }; keep leaves the page open.
Item {
  id: root
  property string level: ""           // "@clipboard" and so on, "" when not showing one
  readonly property var pages: [
    { id: "@clipboard", name: "Clipboard", glyph: "󰅌", words: "clipboard history paste copy" },
    { id: "@emoji", name: "Emoji", glyph: "󰞅", words: "emoji emojis smiley symbols" },
    { id: "@audio", name: "Audio", glyph: "󰕾", words: "audio sound volume speakers headphones microphone output input" },
    { id: "@bluetooth", name: "Bluetooth", glyph: "󰂯", words: "bluetooth devices headphones" },
    { id: "@wifi", name: "Wi-Fi", glyph: "󰖩", words: "wifi wi-fi network internet" }
  ]
  function title(id) { var p = pages.find(function(x) { return x.id === id }); return p ? p.name : "" }
  property bool qrOn: true
  signal showQr()
  signal scanQr()
  function matching(q) {
    var qr = q === "qr" || (q.length >= 3 && ["qrcode", "qr code", "phone"].some(function(w) { return w.indexOf(q) === 0 }))
    var first = qr ? [{ key: "qr", name: "QR code of clipboard", detail: "Scan it with your phone", glyph: "󰐲", act: function() { showQr() } }] : []
    if (q.length >= 3 && ["scan", "qr code"].some(function(w) { return w.indexOf(q) === 0 }) || q === "qr")
      first = first.concat([{ key: "scan", name: "Scan a QR code on screen", detail: "Drag a box around it", glyph: "󰐲", act: function() { scanQr() } }])
    if (!qrOn) first = []
    if (q.length < 3) return first
    return first.concat(pages.filter(function(p) { return p.words.split(" ").some(function(w) { return w.indexOf(q) === 0 }) })
      .map(function(p) { return { key: p.id, folder: true, target: p.id, name: p.name, glyph: p.glyph, detail: "Island" } }))
  }
  function rows(q) {
    var all = level === "@clipboard" ? clips() : level === "@emoji" ? emoji(q) : level === "@audio" ? audio()
      : level === "@bluetooth" ? bluetooth() : level === "@wifi" ? wifi() : []
    if (q && level !== "@emoji") all = all.filter(function(r) { return (r.name + " " + r.detail + " " + (r.words || "")).toLowerCase().indexOf(q) >= 0 })
    return all.slice(0, 50)
  }
  function row(key, name, detail, glyph, act, keep) { return { key: key, name: name, detail: detail || "", glyph: glyph, act: act, keep: !!keep } }
  // Typing into another window has to wait until the island has let go of the keyboard.
  function later(argv) { Quickshell.execDetached(["sh", "-c", "sleep 0.25; exec \"$@\"", "sh"].concat(argv)) }
  function panel(id) { Quickshell.execDetached(["omarchy-shell", "shell", "toggle", id]) }

  // ---- clipboard (Omarchy's own history) ----
  property var history: []
  FileView {
    path: root.level === "@clipboard" ? Quickshell.env("HOME") + "/.local/state/omarchy/clipboard-history.json" : ""
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: { try { root.history = JSON.parse(text()) } catch (e) { root.history = [] } }
    onLoadFailed: root.history = []
  }
  function clips() {
    var out = []
    // the index is the place in the file, which is what Omarchy's paste script takes
    for (var i = 0; i < history.length && out.length < 200; i++) {
      var e = history[i]
      if (e && e.type === "image" && e.path) out.push(imageRow(i, e))
      else {
        var text = typeof e === "string" ? e : e && e.type === "text" ? String(e.text) : ""
        if (text.trim()) out.push(textRow(i, text))
      }
    }
    return out
  }
  function textRow(i, text) {
    var r = row("clip" + i, text.slice(0, 200).replace(/\s+/g, " ").trim(), "", "󰦨",
      function() { root.later(["omarchy-clipboard-paste-text", "--shift-insert", "--history-index", String(i)]) })
    r.words = text.slice(0, 2000)
    return r
  }
  function imageRow(i, e) {
    return row("clip" + i, "Image", "", "󰋩", function() { root.later(["omarchy-clipboard-paste-file", String(e.mime || "image/png"), String(e.path)]) })
  }

  // ---- emoji ----
  property var emojis: []
  FileView {
    path: root.level === "@emoji" ? "/usr/share/omarchy/shell/plugins/emojis/emojis.json" : ""
    printErrors: false
    onLoaded: { try { root.emojis = JSON.parse(text()) } catch (e) {} }
  }
  function emoji(q) {
    var out = []
    for (var i = 0; i < emojis.length && out.length < 50; i++) {
      var e = emojis[i]
      if (q && String(e.k).toLowerCase().indexOf(q) < 0) continue
      out.push(emojiRow(e))
    }
    return out
  }
  function emojiRow(e) {
    return row("emoji" + e.e, String(e.k).split(" ").slice(0, 4).join(" "), "", e.e, function() { root.later(["omarchy-menu-emoji-insert", e.e]) })
  }

  // ---- sound ----
  readonly property var devices: level === "@audio" ? Pipewire.nodes.values.filter(function(n) { return !n.isStream && !!n.audio }) : []
  PwObjectTracker { objects: root.devices }
  function audio() {
    var out = []
    function add(sink) {
      var current = sink ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
      root.devices.filter(function(n) { return n.isSink === sink }).forEach(function(n) {
        out.push(root.row("node" + n.id, n.description || n.nickname || n.name, n === current ? "✓ " + (sink ? "Output" : "Input") : sink ? "Output" : "Input",
          sink ? "󰓃" : "󰍬", function() { if (sink) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n }, true))
      })
      if (current && current.audio) out.push(root.row(sink ? "mute" : "micmute", (current.audio.muted ? "Unmute " : "Mute ") + (sink ? "sound" : "microphone"),
        sink ? Math.round(current.audio.volume * 100) + "%" : "", current.audio.muted ? "󰝟" : "󰕾", function() { current.audio.muted = !current.audio.muted }, true))
    }
    add(true)
    add(false)
    out.push(row("audiopanel", "Volume sliders and apps", "", "󰒓", function() { root.panel("omarchy.audio") }))
    return out
  }

  // ---- Bluetooth ----
  function bluetooth() {
    var a = Bluetooth.defaultAdapter
    if (!a) return [row("noadapter", "No Bluetooth adapter", "", "󰂲", function() {}, true)]
    var out = [row("btpower", a.enabled ? "Turn Bluetooth off" : "Turn Bluetooth on", "", a.enabled ? "󰂯" : "󰂲", function() { a.enabled = !a.enabled }, true)]
    if (a.enabled) Bluetooth.devices.values.filter(function(d) { return d.paired || d.connected })
      .sort(function(x, y) { return (y.connected ? 1 : 0) - (x.connected ? 1 : 0) })
      .forEach(function(d) {
        out.push(root.row("bt" + d.address, d.name || d.address, d.connected ? "✓ Connected" : d.state === BluetoothDeviceState.Connecting ? "Connecting…" : "",
          d.connected ? "󰂱" : "󰂯", function() { if (d.connected) d.disconnect(); else d.connect() }, true))
      })
    out.push(row("btpanel", "Pair a new device", "", "󰐕", function() { root.panel("omarchy.bluetooth") }))
    return out
  }

  // ---- Wi-Fi ----
  readonly property var radio: Networking.devices.values.find(function(d) { return d.type === DeviceType.Wifi }) || null
  // look for networks only while the page is open
  onLevelChanged: scan(level === "@wifi")
  onRadioChanged: scan(level === "@wifi")
  property var scanning: null
  function scan(on) {
    if (scanning && (!on || scanning !== radio)) { scanning.scannerEnabled = false; scanning = null }
    if (on && radio && !radio.scannerEnabled) { radio.scannerEnabled = true; scanning = radio }
  }
  function wifi() {
    var on = Networking.wifiEnabled
    var out = [row("wifipower", on ? "Turn Wi-Fi off" : "Turn Wi-Fi on", "", on ? "󰖩" : "󰖪",
      function() { Quickshell.execDetached(["omarchy-network-wifi", on ? "off" : "on"]) }, true)]
    if (on && radio) radio.networks.values.slice()
      .sort(function(x, y) { return (y.connected ? 1 : 0) - (x.connected ? 1 : 0) || y.signalStrength - x.signalStrength })
      .forEach(function(n) {
        if (!n.name) return
        var open = n.security === WifiSecurityType.Open
        var detail = n.connected ? "✓ Connected" : n.stateChanging ? "Connecting…" : Math.round(n.signalStrength * 100) + "%" + (n.known ? " · saved" : open ? "" : " · password")
        out.push(root.row("wifi" + n.name, n.name, detail, n.signalStrength > 0.66 ? "󰤨" : n.signalStrength > 0.33 ? "󰤢" : "󰤟", function() {
          if (n.connected) return                       // no accidental drop
          if (n.known || open) n.connect()
          else root.panel("omarchy.network")            // Omarchy asks for the password
        }, n.known || open || n.connected))
      })
    out.push(row("wifipanel", "Passwords, details and disconnect", "", "󰒓", function() { root.panel("omarchy.network") }))
    return out
  }
}
