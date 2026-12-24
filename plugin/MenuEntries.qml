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

  readonly property var list: Object.keys(all).filter(function(id) {
    var e = all[id]
    return e && e.label && !hidden[id] && id !== "apps"
  }).map(function(id) {
    var parts = id.split("."), path = []
    for (var i = 1; i < parts.length; i++) {
      var parent = all[parts.slice(0, i).join(".")]
      if (parent && parent.label) path.push(parent.label)
    }
    var e = all[id]
    return { id: id, name: String(e.label), icon: String(e.icon || "󰍉"), path: path.join(" › "),
             words: (path.join(" ") + " " + (e.aliases || []).join(" ") + " " + (e.description || "")).toLowerCase() }
  })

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

  // Rows carry a `when` condition (no hibernate here, say); run them all at once.
  function check() {
    if (guards.running) return
    var script = ""
    for (var id in all)
      if (all[id].when && /^[A-Za-z0-9._-]+$/.test(id)) script += "( " + all[id].when + " ) >/dev/null 2>&1 || echo " + id + " &\n"
    guards.command = ["bash", "-c", script + "wait"]
    guards.running = true
  }
  Process {
    id: guards
    stdout: StdioCollector {
      onStreamFinished: {
        var out = {}
        this.text.split("\n").forEach(function(id) { if (id) out[id] = true })
        // Whatever sits under a hidden row is hidden with it.
        Object.keys(root.all).forEach(function(id) {
          for (var h in out) if (id.indexOf(h + ".") === 0) out[id] = true
        })
        root.hidden = out
      }
    }
  }
}
