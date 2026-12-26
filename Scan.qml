import QtQuick
import Quickshell
import Quickshell.Io

// Drag a box over a QR code on screen; what it says shows in the island.
Item {
  id: root
  property bool shown: false
  property string result: ""
  // with or without https://, so "www.example.org" counts too
  readonly property bool link: /^(https?:\/\/\S+|www\.\S+|([a-z0-9-]+\.)+[a-z]{2,}(\/\S*)?)$/i.test(result.trim())
  // 2FA setup and Wi-Fi codes hold a secret, so they are never written on screen.
  readonly property bool secret: /^(otpauth|WIFI:)/i.test(result)
  signal ready()
  signal failed(string why)

  function pick() { if (!picker.running) picker.running = true }
  function close() { shown = false; result = "" }
  // --sensitive keeps it out of clipboard history, as Omarchy's own scanner does.
  function copy() { Quickshell.execDetached({ command: ["sh", "-c", 'printf %s "$ISLAND_TEXT" | wl-copy --sensitive'], environment: ({ ISLAND_TEXT: result }) }); close() }
  function open() { var url = result.trim(); if (link) Qt.openUrlExternally(/^https?:/i.test(url) ? url : "https://" + url); close() }

  Process {
    id: picker
    // The screen is frozen while you choose. Exit 3: cancelled. 4: no code there.
    command: ["bash", "-c", 'hyprpicker -r -z >/dev/null 2>&1 & p=$!; trap "kill $p 2>/dev/null" EXIT; sleep 0.3; s=$(slurp 2>/dev/null </dev/null); [[ -n $s ]] || exit 3; r=$(grim -g "$s" - | zbarimg -q --raw -Sdisable -Sqrcode.enable - 2>/dev/null); [[ -n $r ]] || exit 4; printf %s "$r" | head -c 4000']
    stdout: StdioCollector { id: out }
    onExited: function(code) {
      if (code === 0) { root.result = out.text; root.shown = true; root.ready() }
      else if (code === 4) root.failed("No QR code there")
    }
  }
}
