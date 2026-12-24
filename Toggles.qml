import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "file:///usr/share/omarchy/shell/plugins/services/remote-session/RemoteSessionModel.js" as Remote

// Everything Omarchy's bar indicators show: five switches, and three warnings
// that appear only while something is on.
Item {
  id: root
  property bool recording: false
  // True while the card is up, so the switches follow changes made elsewhere.
  property bool watching: false
  signal chooseRecording()

  // Plugins cannot reach Omarchy's services, so read and switch by command.
  property bool dnd: false
  property bool awake: false
  property bool night: false
  property bool remoteOn: false

  property bool sudo: false
  property bool sudoButton: true   // off: only the warning while it is on
  property bool autologin: false
  property int reminders: 0
  readonly property bool warning: sudo || autologin || remoteOn

  readonly property var list: {
    var out = []
    if (sudo || sudoButton) out.push({ id: "sudo", icon: "󰟵", name: sudo ? "Passwordless sudo is on. Click to turn off" : "Passwordless sudo", on: sudo, warn: sudo })
    if (autologin) out.push({ id: "login", icon: "󰌿", name: "Passwordless login is on. Click to turn off", on: true, warn: true })
    if (remoteOn) out.push({ id: "remote", icon: "󰢹", name: "Someone is connected remotely", on: true, warn: true })
    out.push({ id: "dnd", icon: "󰂛", name: "Do Not Disturb", on: dnd })
    out.push({ id: "awake", icon: "󰅶", name: "Stay Awake", on: awake })
    out.push({ id: "night", icon: "󰔎", name: "Night Light", on: night })
    out.push({ id: "record", icon: "󰻂", name: recording ? "Stop recording" : "Screen Record", on: recording })
    out.push({ id: "reminder", icon: "󰢌", name: reminders > 0 ? reminders + " reminder" + (reminders > 1 ? "s" : "") + " set" : "Set a reminder", on: reminders > 0 })
    return out
  }

  function press(id) {
    var command = id === "dnd" ? "omarchy-toggle-notification-silencing" : id === "awake" ? "omarchy-toggle-idle"
      : id === "night" ? "omarchy-toggle-nightlight" : ""
    if (command) {
      // light up at once; the check that follows corrects it if need be
      if (id === "dnd") dnd = !dnd
      else if (id === "awake") awake = !awake
      else night = !night
      Quickshell.execDetached([command])
      confirm.restart()
    }
    else if (id === "record") {
      if (recording) Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"])
      else chooseRecording()
    }
    else if (id === "reminder") Quickshell.execDetached(["omarchy-reminder", reminders > 0 ? "show" : "-i"])
    // Turning it on goes through Omarchy's own terminal prompt: duration, confirm, password.
    else if (id === "sudo") Quickshell.execDetached(sudo ? ["omarchy-sudo-passwordless", "--disable"] : ["omarchy-launch-floating-terminal-with-presentation", "omarchy-sudo-passwordless"])
    else if (id === "login") Quickshell.execDetached(["omarchy-launch-floating-terminal-with-presentation", "omarchy-setup-security-passwordless-login --disable"])
  }

  // The security checks call sudo, which logs, so they run only at startup and
  // when Omarchy says something changed. Reminders are cheap to ask about.
  function refresh() {
    sudoCheck.running = true
    loginCheck.running = true
    probe.running = true
    count()
    read()
  }
  function read() { if (!states.running) states.running = true }
  onWatchingChanged: if (watching) { read(); count() }
  Timer { id: confirm; interval: 1200; onTriggered: root.read() }
  Timer { interval: 3000; repeat: true; running: root.watching; onTriggered: root.read() }
  Process {
    id: states
    command: ["bash", "-c", '[[ -f $HOME/.local/state/omarchy/indicators/stay-awake ]] && echo awake; [[ $(omarchy-shell notifications isDnd) == on ]] && echo dnd; omarchy-toggle-nightlight --status | grep -q \'"enabled":true\' && echo night; true']
    stdout: StdioCollector {
      onStreamFinished: {
        var on = this.text.split("\n")
        root.awake = on.indexOf("awake") >= 0
        root.dnd = on.indexOf("dnd") >= 0
        root.night = on.indexOf("night") >= 0
      }
    }
  }

  // Remote sessions, watched the way Omarchy does: a probe after screen capture
  // starts or stops, and every few seconds while someone is connected.
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (Remote.isCaptureEvent(event ? event.name : "")) settle.restart() }
  }
  Timer { id: settle; interval: 200; onTriggered: probe.running = true }
  Timer { interval: 2000; repeat: true; running: root.remoteOn; onTriggered: probe.running = true }
  Process {
    id: probe
    command: ["bash", (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/shell/plugins/services/remote-session/probe.sh"]
    stdout: StdioCollector { onStreamFinished: root.remoteOn = !!Remote.stateFromOutput(this.text).active }
  }
  function count() { if (!reminderCheck.running) reminderCheck.running = true }
  Timer { interval: 3000; running: true; onTriggered: root.refresh() }
  Process { id: sudoCheck; command: ["omarchy-sudo-passwordless", "--active"]; onExited: function(code) { root.sudo = code === 0 } }
  Process { id: loginCheck; command: ["omarchy-setup-security-passwordless-login", "--active"]; onExited: function(code) { root.autologin = code === 0 } }
  Process {
    id: reminderCheck
    command: ["omarchy-reminder", "show", "--json"]
    stdout: StdioCollector {
      onStreamFinished: { try { root.reminders = Number(JSON.parse(this.text).count) || 0 } catch (e) { root.reminders = 0 } }
    }
  }
}
