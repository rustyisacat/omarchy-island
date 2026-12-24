import QtQuick
import Quickshell
import Quickshell.Io

// The clipboard's text as a QR code, for a phone camera. Nothing leaves the laptop.
Item {
  id: root
  property bool shown: false
  property string source: ""
  property string label: ""
  signal ready()
  signal failed(string why)
  readonly property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/island-qr.png"

  function make() { if (!maker.running) maker.running = true }
  function close() { shown = false; label = ""; source = ""; Quickshell.execDetached(["rm", "-f", file]) }

  Process {
    id: maker
    // Exit 3: a password manager marked it secret. 4: no text. 5: too long for a code.
    command: ["bash", "-c", 'types=$(wl-paste --list-types 2>/dev/null); [[ $types == *x-kde-passwordManagerHint* ]] && exit 3; [[ $types == *text* ]] || exit 4; t=$(wl-paste --no-newline --type text 2>/dev/null); [[ -n $t ]] || exit 4; (( ${#t} <= 1200 )) || exit 5; umask 077; printf %s "$t" | qrencode -o "$1" -s 8 -m 2 || exit 5; printf %s "$t" | head -c 200 | tr "\\n\\t" "  "', "bash", root.file]
    stdout: StdioCollector { id: out }
    onExited: function(code) {
      if (code === 0) {
        root.label = out.text
        root.source = "file://" + root.file + "?" + Date.now()
        root.shown = true
        root.ready()
      } else root.failed(code === 3 ? "That's a password, not shown" : code === 5 ? "Too long for a QR code" : "No text on the clipboard")
    }
  }
}
