import QtQuick
import Quickshell
import Quickshell.Io

// Removable drives. Nothing polls: udev says when to look again.
Item {
  id: root
  property var drives: []
  property var known: null
  signal plugged(var drive)
  signal ejected(string name, bool ok)

  Process {
    running: true
    command: ["udevadm", "monitor", "--udev", "--subsystem-match=block"]
    stdout: SplitParser { onRead: function(line) { soon.restart(); later.restart() } }
  }
  // Once when the event lands, and again after the auto-mounter has had its turn.
  Timer { id: soon; interval: 900; onTriggered: list.running = true }
  Timer { id: later; interval: 4000; onTriggered: list.running = true }
  Component.onCompleted: list.running = true

  Process {
    id: list
    command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,TYPE,RM,HOTPLUG,TRAN,LABEL,MODEL,FSTYPE,MOUNTPOINT,SIZE,FSAVAIL"]
    stdout: StdioCollector { onStreamFinished: root.read(this.text) }
  }

  function read(text) {
    var found = []
    function walk(node, parent) {
      var removable = node.hotplug || node.rm || node.tran === "usb" || (parent && parent.removable)
      var here = { removable: removable, disk: parent ? parent.disk : node.path, model: node.model || (parent ? parent.model : "") }
      // An unlocked encrypted container is shown by what is inside it.
      var opened = node.fstype === "crypto_LUKS" && node.children && node.children.length
      if (removable && node.fstype && node.type !== "loop" && node.fstype !== "swap" && !opened)
        found.push({ path: String(node.path), disk: String(here.disk), name: String(node.label || here.model || "Drive").trim(),
                     size: Number(node.size) || 0, free: node.fsavail === null ? -1 : Number(node.fsavail),
                     mount: String(node.mountpoint || "") })
      var kids = node.children || []
      for (var i = 0; i < kids.length; i++) walk(kids[i], here)
    }
    try {
      var all = JSON.parse(text).blockdevices
      for (var i = 0; i < all.length; i++) walk(all[i], null)
    } catch (e) { return }
    var paths = found.map(function(d) { return d.path })
    var fresh = known === null ? [] : found.filter(function(d) { return known.indexOf(d.path) < 0 })
    known = paths
    drives = found
    if (fresh.length) plugged(fresh[0])
  }

  function eject(drive) {
    if (ejector.running) return
    ejector.drive = drive
    // Unmounts every partition of the disk, locks encrypted ones, then cuts its power.
    ejector.command = ["sh", "-c",
      'for p in $(lsblk -nlo PATH "$1"); do if findmnt -nS "$p" >/dev/null; then udisksctl unmount -b "$p" || exit 1; fi; done; for p in $(lsblk -nlo PATH,FSTYPE "$1" | grep crypto_LUKS | cut -d" " -f1); do udisksctl lock -b "$p" 2>/dev/null; done; udisksctl power-off -b "$1"',
      "sh", drive.disk]
    ejector.running = true
  }
  Process {
    id: ejector
    property var drive: null
    onExited: function(code) {
      root.ejected(drive ? drive.name : "Drive", code === 0)
      soon.restart()
    }
  }
}
