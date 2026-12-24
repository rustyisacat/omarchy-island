import QtQuick
import Quickshell
import Quickshell.Io
import "file:///usr/share/omarchy/shell/plugins/menu/MenuModel.js" as MenuModel

// Every entry of the Omarchy menu, so search can reach what the menu could.
// Running one is left to Omarchy: `omarchy-menu summon <id>`.
Item {
  id: root
  property var defaults: ({})
  property var extra: ({})
  property var hidden: ({})
  readonly property var all: Object.assign({}, defaults, extra)

  property var checked: ({})
  property var dimmed: ({})

  function trail(id) {
    var parts = id.split("."), path = []
    for (var i = 1; i < parts.length; i++) {
      var parent = all[parts.slice(0, i).join(".")]
      if (parent && parent.label) path.push(parent.label)
    }
    return path
  }
  // Rows that only stand in for another while Alt is held are not listed.
  readonly property var standIns: {
    var out = {}
    for (var id in all) if (all[id] && all[id].alt) out[all[id].alt] = true
    return out
  }
  function shown(id) { var e = all[id]; return !!e && !!e.label && !hidden[id] && !dimmed[id] }
  // Something has to happen on Enter.
  function useful(id) { var e = all[id]; return !!(e.action || e.target || e.provider) || id === "apps" || hasChildren(id) }
  function hasChildren(id) {
    for (var other in all) if (other.indexOf(id + ".") === 0 && shown(other)) return true
    return false
  }
  function row(id) {
    var e = all[id], path = trail(id)
    var folder = id === "apps" || hasChildren(e.target || id)
    return { menu: id, target: e.target || id, folder: folder, glyph: String(e.icon || "󰍉"), font: String(e.iconFont || ""),
             name: String(e.label) + (checked[id] ? "  ✓" : ""), path: path.join(" › "),
             words: (path.join(" ") + " " + (e.aliases || []).join(" ") + " " + (e.description || "")).toLowerCase() }
  }
  // One level of the tree, in the order Omarchy lists it.
  function children(parent) {
    var depth = parent ? parent.split(".").length + 1 : 1
    return Object.keys(all).filter(function(id) {
      return id.split(".").length === depth && (!parent || id.indexOf(parent + ".") === 0) && shown(id) && !standIns[id] && useful(id)
    }).map(row)
  }
  function under(parent) {
    return Object.keys(all).filter(function(id) { return id !== "apps" && (!parent || id.indexOf(parent + ".") === 0) && shown(id) && useful(id) }).map(row)
  }

  // The same trimming Omarchy applies before reading its JSONC.
  function parse(raw) {
    try {
      var v = JSON.parse(String(raw).replace(/^\s*\/\/[^\n]*(\n|$)/gm, "").replace(/,(\s*[}\]])/g, "$1"))
      return v.items && !Array.isArray(v.items) ? v.items : v
    } catch (e) { return {} }
  }
  FileView {
    path: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/default/omarchy/omarchy-menu.jsonc"
    printErrors: false
    onLoaded: root.defaults = root.parse(text())
  }
  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/extensions/omarchy-menu.jsonc"
    printErrors: false
    onLoaded: root.extra = root.parse(text())
  }

  // Rows carry shell conditions (hidden, ticked, already installed). Omarchy's
  // own batch script shares the slow lookups between them. Answers are kept, so
  // the list opens on the last ones while these run.
  function check() {
    if (guards.running) return
    var safe = {}
    for (var id in all) if (/^[A-Za-z0-9._-]+$/.test(id)) safe[id] = all[id]
    var script = MenuModel.guardScript(safe)
    if (!script) return
    guards.command = ["bash", "-c", script]
    guards.running = true
  }
  // Late enough not to compete with an opening animation.
  function checkSoon(ms) { soon.interval = ms; soon.restart() }
  Timer { id: soon; onTriggered: root.check() }
  onAllChanged: checkSoon(2000)

  Process {
    id: guards
    stdout: StdioCollector {
      onStreamFinished: {
        var hide = {}, tick = {}, dim = {}, answered = 0
        this.text.split("\n").forEach(function(line) {
          var p = line.split(":")
          if (p.length !== 3) return
          answered++
          if (p[1] === "w" && p[2] === "0") hide[p[0]] = true
          if (p[1] === "c" && p[2] === "1") tick[p[0]] = true
          if (p[1] === "d" && p[2] === "1") dim[p[0]] = true
        })
        if (!answered) return
        // Whatever sits under a hidden row is hidden with it.
        Object.keys(root.all).forEach(function(id) {
          for (var h in hide) if (id.indexOf(h + ".") === 0) hide[id] = true
        })
        root.hidden = hide
        root.checked = tick
        root.dimmed = dim
      }
    }
  }
}
