import QtQuick
import Quickshell
import Quickshell.Io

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
  function shown(id) { var e = all[id]; return !!e && !!e.label && !hidden[id] && !standIns[id] && !dimmed[id] }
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
      return id.split(".").length === depth && (!parent || id.indexOf(parent + ".") === 0) && shown(id)
    }).map(row)
  }
  function under(parent) {
    return Object.keys(all).filter(function(id) { return id !== "apps" && (!parent || id.indexOf(parent + ".") === 0) && shown(id) }).map(row)
  }

  // The same trimming Omarchy applies before reading its JSONC.
  function parse(raw) {
    try {
      return JSON.parse(String(raw).replace(/^\s*\/\/[^\n]*(\n|$)/gm, "").replace(/,(\s*[}\]])/g, "$1"))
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

  // Rows carry shell conditions (hidden, ticked, already installed); run them
  // all at once.
  function check() {
    if (guards.running) return
    var script = ""
    for (var id in all) {
      var e = all[id]
      if (!/^[A-Za-z0-9._-]+$/.test(id)) continue
      if (e.when) script += "( " + e.when + " ) >/dev/null 2>&1 || echo h " + id + " &\n"
      if (e.checked) script += "( " + e.checked + " ) >/dev/null 2>&1 && echo c " + id + " &\n"
      if (e.disabled) script += "( " + e.disabled + " ) >/dev/null 2>&1 && echo d " + id + " &\n"
    }
    guards.command = ["bash", "-c", script + "wait"]
    guards.running = true
  }
  Process {
    id: guards
    stdout: StdioCollector {
      onStreamFinished: {
        var out = { h: {}, c: {}, d: {} }
        this.text.split("\n").forEach(function(line) {
          var p = line.split(" ")
          if (out[p[0]] && p[1]) out[p[0]][p[1]] = true
        })
        // Whatever sits under a hidden row is hidden with it.
        Object.keys(root.all).forEach(function(id) {
          for (var h in out.h) if (id.indexOf(h + ".") === 0) out.h[id] = true
        })
        root.hidden = out.h
        root.checked = out.c
        root.dimmed = out.d
      }
    }
  }
}
