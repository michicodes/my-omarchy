import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "SwitcherModel.js" as Model

// macOS-style window switcher. Hyprland binds Super+Tab (and Super+Shift+Tab)
// to the global shortcuts below and the release of Super to "commit":
//
//   o.rebind("SUPER + TAB", "Switch windows", hl.dsp.global("michi.switcher:next"))
//   o.rebind("SUPER + SHIFT + TAB", "Switch windows back", hl.dsp.global("michi.switcher:prev"))
//   + a release bind on SUPER_L / SUPER_R dispatching "michi.switcher:commit"
//
// A quick Super+Tab goes straight back to the previous window without showing
// anything; holding Super shows every window, most recently used first, with
// a live preview.
Item {
  id: root

  property var shell: null

  // Most recently used window addresses, without "0x", newest first.
  property var mru: []

  property bool active: false      // a Super+Tab is in progress
  property bool shown: false       // the switcher is on screen
  property var windows: []         // snapshot taken when the switch started
  property int index: 0

  readonly property var current: active && index < windows.length ? windows[index] : null

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ----------------------------------------------------------- history

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name === "activewindowv2") {
        if (!root.active) root.mru = Model.touch(root.mru, event.data)
      } else if (event.name === "closewindow") {
        root.mru = Model.forget(root.mru, event.data)
      }
    }
  }

  // Hyprland already knows the focus order of the windows that were open
  // before the shell (re)started.
  Process {
    running: true
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        try {
          var clients = JSON.parse(text)
          clients.sort(function(a, b) { return a.focusHistoryID - b.focusHistoryID })
          var seeded = clients.map(function(c) { return Model.normalizeAddress(c.address) }).filter(Boolean)
          for (var i = 0; i < root.mru.length; i++)
            if (seeded.indexOf(root.mru[i]) < 0) seeded.push(root.mru[i])
          root.mru = seeded
        } catch (e) {
          console.warn("michi.switcher: could not read the window history:", e)
        }
      }
    }
  }

  // ----------------------------------------------------------- windows

  function snapshot() {
    var list = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      var wayland = toplevel.wayland
      if (!wayland) continue
      var workspace = toplevel.workspace
      var workspaceName = workspace ? workspace.name : ""
      if (!Model.switchable(workspaceName, !!wayland.parent)) continue
      var key = Model.normalizeAddress(toplevel.address)
      if (!key) continue
      list.push({
        key: key,
        toplevel: toplevel,
        wayland: wayland,
        appId: wayland.appId || "",
        title: toplevel.title || wayland.title || wayland.appId || "",
        minimized: workspaceName === Model.MINIMIZED_WORKSPACE
      })
    }
    return Model.order(list, root.mru)
  }

  function iconFor(window) {
    if (!window) return ""
    var entry = DesktopEntries.heuristicLookup(window.appId)
    var names = Model.iconCandidates(entry ? entry.icon : "", window.appId)
    for (var i = 0; i < names.length; i++) {
      var path = Quickshell.iconPath(names[i], true)
      if (path.length > 0) return path
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  // ----------------------------------------------------------- actions

  function advance(reverse) {
    if (!root.active) {
      var list = root.snapshot()
      if (list.length === 0) return
      root.windows = list
      root.index = Model.firstIndex(list.length, reverse)
      root.active = true
      showDelay.restart()
    } else {
      root.index = Model.step(root.index, root.windows.length, reverse)
      root.reveal()
    }
  }

  function reveal() {
    showDelay.stop()
    root.shown = true
  }

  function commit() {
    if (!root.active) return
    var target = root.current
    root.close()
    if (target) root.activate(target)
  }

  // Super+Q while the switcher is up: close the selected window and keep
  // going with the rest, like Cmd+Q in the macOS switcher.
  function quitSelected() {
    var target = root.current
    if (!target) return
    target.wayland.close()
    root.mru = Model.forget(root.mru, target.key)
    var list = root.windows.slice()
    list.splice(root.index, 1)
    if (list.length === 0) { root.close(); return }
    root.windows = list
    root.index = Math.min(root.index, list.length - 1)
  }

  function close() {
    showDelay.stop()
    root.active = false
    root.shown = false
    root.windows = []
  }

  function activate(window) {
    var address = "0x" + window.key
    var target = "window = \"address:" + address + "\""
    if (window.minimized) {
      var monitor = Hyprland.focusedMonitor
      var workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (workspace >= 1)
        Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + workspace + "\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
    root.mru = Model.touch(root.mru, window.key)
  }

  // A quick tap switches without flashing the switcher, like Cmd+Tab.
  Timer {
    id: showDelay
    interval: 140
    onTriggered: root.shown = true
  }

  GlobalShortcut {
    appid: "michi.switcher"
    name: "next"
    description: "Switch to the next window"
    onPressed: root.advance(false)
  }

  GlobalShortcut {
    appid: "michi.switcher"
    name: "prev"
    description: "Switch to the previous window"
    onPressed: root.advance(true)
  }

  GlobalShortcut {
    appid: "michi.switcher"
    name: "commit"
    description: "Switch to the selected window"
    onPressed: root.commit()
  }

  GlobalShortcut {
    appid: "michi.switcher"
    name: "quit"
    description: "Close the selected window"
    onPressed: root.quitSelected()
  }

  GlobalShortcut {
    appid: "michi.switcher"
    name: "cancel"
    description: "Close the switcher without switching"
    onPressed: root.close()
  }

  IpcHandler {
    target: "michi.switcher"
    function next(): void { root.advance(false) }
    function prev(): void { root.advance(true) }
    function commit(): void { root.commit() }
    function cancel(): void { root.close() }
    function quit(): void { root.quitSelected() }
    function show(): void { root.advance(false); root.reveal() }
  }

  // ----------------------------------------------------------- the switcher

  readonly property var focusedScreen: {
    var monitor = Hyprland.focusedMonitor
    var screens = Quickshell.screens
    for (var i = 0; i < screens.length; i++)
      if (monitor && screens[i].name === monitor.name) return screens[i]
    return screens.length > 0 ? screens[0] : null
  }

  LazyLoader {
    active: root.shown

    PanelWindow {
      id: overlay
      screen: root.focusedScreen
      color: "transparent"
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      // The switcher takes the keyboard while it is up, so letting go of
      // Super reaches it even if Hyprland's release bind doesn't fire, and
      // Return, Escape and the arrows work. Super+Left/Right arrive as
      // Home/End (see bindings.lua), so those step too.
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      WlrLayershell.namespace: "michi-switcher"

      Item {
        anchors.fill: parent
        focus: true

        Keys.onPressed: function(event) {
          switch (event.key) {
          case Qt.Key_Q:
            root.quitSelected(); break
          case Qt.Key_Escape:
            root.close(); break
          case Qt.Key_Return:
          case Qt.Key_Enter:
            root.commit(); break
          case Qt.Key_Left:
          case Qt.Key_Home:
          case Qt.Key_Up:
          case Qt.Key_Backtab:
            root.advance(true); break
          case Qt.Key_Right:
          case Qt.Key_End:
          case Qt.Key_Down:
          case Qt.Key_Tab:
            root.advance(false); break
          default:
            return
          }
          event.accepted = true
        }

        Keys.onReleased: function(event) {
          if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta) {
            root.commit()
            event.accepted = true
          }
        }
      }

      // A click outside the switcher closes it without switching.
      MouseArea {
        anchors.fill: parent
        onClicked: root.close()
      }

      Switcher {
        anchors.centerIn: parent
        maxWidth: overlay.width - Style.space(80)
        maxHeight: overlay.height - Style.space(80)
        windows: root.windows
        index: root.index
        emptyText: strings.t("empty")
        iconFor: root.iconFor
        onHovered: function(i) { root.index = i }
        onChosen: function(i) { root.index = i; root.commit() }
      }
    }
  }
}
