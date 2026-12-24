import QtQuick
import Quickshell
import Quickshell.Io

// File names under home matching the query. Hidden and ignored files are left out.
Item {
  id: root
  property string query: ""
  property var found: []
  property string answered: ""
  readonly property bool wanted: query.length >= 3
  readonly property bool pending: wanted && answered !== query
  readonly property string home: Quickshell.env("HOME")

  // Read the length here: `wanted` may not have caught up with `query` yet.
  onQueryChanged: { if (query.length < 3) { settle.stop(); found = []; answered = "" } else settle.restart() }
  // Wait for a pause in typing.
  Timer { id: settle; interval: 180; onTriggered: root.look() }

  function look() {
    if (query.length < 3 || finder.running) return
    finder.asked = query
    finder.command = ["timeout", "3", "fd", "--ignore-case", "--fixed-strings", "--max-results", "1000",
      "-E", "node_modules", "-E", "Android", "--", query, home]
    finder.running = true
  }

  Process {
    id: finder
    property string asked: ""
    stdout: StdioCollector {
      onStreamFinished: {
        var q = finder.asked.toLowerCase()
        var rows = this.text.split("\n").filter(function(p) { return p !== "" }).map(function(p) {
          var bare = p.replace(/\/+$/, ""), cut = bare.lastIndexOf("/")
          var name = bare.slice(cut + 1)
          // Names that start with the query first, then shallow paths.
          return { file: bare, folder_: p !== bare, name: name, where: bare.slice(0, cut).replace(root.home, "~"),
                   score: (name.toLowerCase().indexOf(q) === 0 ? 1000 : 0) - bare.split("/").length }
        })
        rows.sort(function(a, b) { return b.score - a.score })
        root.found = rows.slice(0, 6)
        root.answered = finder.asked
      }
    }
    // Typing moved on while this ran.
    onExited: if (root.wanted && root.query !== finder.asked) settle.restart()
  }
}
