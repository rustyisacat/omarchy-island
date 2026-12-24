import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// The widget only holds a gap in the bar. The island itself is drawn by a
// window above the bar, so it can grow past the bar's edge.
BarWidget {
  id: root
  moduleName: "rustyisacat.island"

  readonly property var hostWindow: root.QsWindow.window
  // Top or bottom: the island lives in the bar. A side bar is too narrow to hold
  // it, so there it sits at the top middle of the screen, like a notch.
  readonly property bool usable: !!bar
    && !bar.barHidden && !bar.sessionLocked && !underFullscreen

  // Search has to answer over a fullscreen window too.
  readonly property bool searchable: !!bar && !bar.sessionLocked

  implicitWidth: vertical ? barSize : usable ? island.reservedWidth : 0
  implicitHeight: vertical ? 0 : barSize

  Behavior on implicitWidth {
    enabled: Style.duration(1) > 0
    SpringAnimation { spring: 4; damping: 0.34; epsilon: 0.5 }
  }

  PanelWindow {
    id: panel
    screen: root.hostWindow ? root.hostWindow.screen : null
    visible: (root.usable || island.searching && root.searchable) && root.hostWindow !== null
    // Always the whole screen: resizing the window makes Hyprland animate it,
    // which stretches the island. The mask decides what takes clicks.
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rustyisacat-island"
    WlrLayershell.keyboardFocus: island.searching ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region { item: island.searching || island.settingsOpen ? catcher : island.hitbox }

    MouseArea {
      id: catcher
      anchors.fill: parent
      enabled: island.searching || island.settingsOpen
      onClicked: { island.searching = false; island.settingsOpen = false }
    }

    Island {
      id: island
      anchors.fill: parent
      barHeight: root.vertical ? 26 : root.barSize
      atBottom: !!root.bar && root.bar.position === "bottom"
      widget: root
    }
  }
}
