import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons

// Shows the particle network on every screen after idle.screensaver seconds
// (shell.json), in place of Omarchy's text screensaver, which install.sh
// switches off. Omarchy's idle service still owns locking, and its status
// tells us about stay-awake and apps holding an inhibit (video, calls).
//
// It is also the desktop background: a live layer just above Omarchy's
// wallpaper and below every window, paused while the screensaver or the lock
// screen covers it. Off by default (the QML Canvas costs a lot of CPU while
// visible): `omarchy-shell michi.screensaver wallpaper on` turns it on.
//
// `omarchy-shell michi.screensaver lock` (the keyboard's lock key) shows it
// right away and locks the session on the first key or mouse move, before the
// screensaver goes, so the desktop never shows in between.
Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool shown: false
  property bool lockOnLeave: false

  // idle.screensaver from shell.json, the same setting Omarchy's screensaver uses.
  property int timeout: 150
  function readTimeout() {
    var config
    try { config = JSON.parse(shellConfig.text()) } catch (error) { return }
    var value = config && config.idle ? config.idle.screensaver : undefined
    var seconds = Number(value)
    root.timeout = value === undefined || !isFinite(seconds) ? 150 : Math.round(seconds)
  }

  FileView {
    id: shellConfig
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.readTimeout()
    onFileChanged: reload()
  }

  readonly property bool locked: !!(shell && shell.sessionLocked)

  onLockedChanged: if (locked) hide()

  function hide() {
    root.shown = false
    root.lockOnLeave = false
    lockFallback.stop()
  }

  function dismissed() {
    if (!root.lockOnLeave) { hide(); return }
    // Stay up until the lock screen is, so nothing shows in between.
    if (!lockProcess.running) lockProcess.running = true
    lockFallback.restart()
  }

  Process { id: lockProcess; command: ["omarchy-system-lock"] }
  Timer { id: lockFallback; interval: 4000; onTriggered: root.hide() }

  function maybeShow(text) {
    var status
    try { status = JSON.parse(text) } catch (error) { return }
    if (!status || status.enabled !== true) return
    if (Array.isArray(status.appInhibitors) && status.appInhibitors.length > 0) return
    if (root.locked || !idleMonitor.isIdle) return
    root.shown = true
  }

  IdleMonitor {
    id: idleMonitor
    enabled: root.timeout > 0 && !root.shown && !root.locked && !rearm.running
    timeout: Math.max(1, root.timeout)
    respectInhibitors: true
    onIsIdleChanged: if (isIdle && !statusProbe.running) statusProbe.running = true
  }

  // A retimed IdleMonitor keeps its old timeout until it is switched off and on
  // again (Omarchy's idle service does the same).
  onTimeoutChanged: rearm.restart()
  Timer { id: rearm; interval: 150 }

  Process {
    id: statusProbe
    command: ["omarchy-shell", "idle", "status"]
    stdout: StdioCollector { onStreamFinished: root.maybeShow(text) }
  }

  // The live wallpaper is on only while this file exists.
  readonly property string wallpaperOnPath: Quickshell.env("HOME") + "/.local/state/michi.screensaver/wallpaper-on"
  property bool wallpaperOn: false

  FileView {
    id: wallpaperFlag
    path: root.wallpaperOnPath
    watchChanges: true
    printErrors: false
    onLoaded: root.wallpaperOn = true
    onLoadFailed: root.wallpaperOn = false
    onFileChanged: reload()
  }

  function setWallpaper(on) {
    wallpaperWriter.command = on
      ? ["bash", "-c", "mkdir -p \"$(dirname \"$1\")\" && touch \"$1\"", "_", root.wallpaperOnPath]
      : ["rm", "-f", root.wallpaperOnPath]
    wallpaperWriter.running = true
    root.wallpaperOn = on
  }
  Process { id: wallpaperWriter }


  Variants {
    model: root.wallpaperOn ? Quickshell.screens : []

    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "black"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.namespace: "michi-wallpaper"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      Network {
        anchors.fill: parent
        wallpaper: true
        running: !root.shown && !root.locked
      }
    }
  }

  Variants {
    model: root.shown ? Quickshell.screens : []

    PanelWindow {
      required property var modelData
      screen: modelData
      anchors { top: true; bottom: true; left: true; right: true }
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "michi-screensaver"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      Network {
        anchors.fill: parent
        holdOnLeave: root.lockOnLeave
        onDismissed: root.dismissed()
      }
    }
  }

  ShellIpc {
    target: "michi.screensaver"
    function show(): string { root.shown = true; return "ok" }
    function lock(): string { root.lockOnLeave = true; root.shown = true; return "ok" }
    function hide(): string { root.hide(); return "ok" }
    function wallpaper(mode: string): string {
      root.setWallpaper(mode === "toggle" ? !root.wallpaperOn : mode !== "off")
      return root.wallpaperOn ? "on" : "off"
    }
    function state(): string {
      return JSON.stringify({ shown: root.shown, wallpaper: root.wallpaperOn, lockOnLeave: root.lockOnLeave, idle: idleMonitor.isIdle, timeout: root.timeout, locked: root.locked })
    }
  }
}
