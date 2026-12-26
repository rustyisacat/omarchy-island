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
    // Open once, without following links, and cap the read itself: checking
    // the path first and reopening it would let a swapped file slip past.
    reader.command = ["timeout", "3", "python3", "-c",
      "import os,stat,sys\n"
      + "p=sys.argv[1]\n"
      + "try:\n"
      + " fd=os.open(p,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)\n"
      + "except OSError:\n"
      + " try:\n"
      + "  if os.path.islink(p):\n"
      + "   os.unlink(p)\n"
      + " except OSError:\n"
      + "  pass\n"
      + " sys.exit(1)\n"
      + "st=None\n"
      + "try:\n"
      + " st=os.fstat(fd)\n"
      + " if not stat.S_ISREG(st.st_mode) or st.st_size>65536:\n"
      + "  sys.exit(1)\n"
      + " data=b''\n"
      + " while len(data)<=65536:\n"
      + "  chunk=os.read(fd,65537-len(data))\n"
      + "  if not chunk:\n"
      + "   break\n"
      + "  data+=chunk\n"
      + " if len(data)>65536:\n"
      + "  sys.exit(1)\n"
      + " sys.stdout.buffer.write(data)\n"
      + "finally:\n"
      + " os.close(fd)\n"
      + " try:\n"
      + "  if st is not None and os.stat(p,follow_symlinks=False).st_ino==st.st_ino:\n"
      + "   os.unlink(p)\n"
      + " except OSError:\n"
      + "  pass\n",
      doing.path]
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
