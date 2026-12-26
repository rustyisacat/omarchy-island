import QtQuick
import Quickshell.Io

// Reads the small files other programs hand to the island, so that their text
// never appears on a command line. One at a time, off the shell's own thread:
// only ordinary files of a sane size, with a deadline, removed once read.
Item {
  id: root
  property var queue: []
  property var doing: null

  // false when too much is already waiting; `done` gets the text, or null
  function read(path, done) {
    if (queue.length >= 16) return false
    queue = queue.concat([{ path: path, done: done }])
    next()
    return true
  }
  function next() {
    if (doing || !queue.length) return
    doing = queue[0]
    queue = queue.slice(1)
    reader.command = ["timeout", "3", "bash", "-c",
      '[[ -f $1 && ! -L $1 ]] && (( $(stat -c %s -- "$1") <= 65536 )) && cat -- "$1"; r=$?; rm -f -- "$1"; exit $r', "bash", doing.path]
    reader.running = true
  }
  Process {
    id: reader
    stdout: StdioCollector { id: out }
    onExited: function(code) {
      var job = root.doing
      job.done(code === 0 ? out.text : null)
      root.doing = null
      Qt.callLater(root.next)
    }
  }
}
