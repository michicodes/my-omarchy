import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Microphone state and low device batteries, shown only when there is
// something to say: Voxtype dictating, an app recording, the mic muted, or a
// battery at or below the threshold.
BarWidget {
  id: root
  moduleName: "michi.status"

  readonly property int batteryThreshold: Math.max(1, Math.min(100, Number(setting("batteryThreshold", 20)) || 20))
  readonly property int batteryIntervalSec: Math.max(120, Number(setting("batteryIntervalSec", 600)) || 600)
  readonly property bool showMuted: setting("showMuted", true) !== false

  readonly property string feedPath: Qt.resolvedUrl("status-feed.py").toString().replace(/^file:\/\//, "")
  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property int linePx: Math.max(8, Math.round(root.barSize * 0.36))
  readonly property int glyphPx: Math.max(12, Math.round(root.barSize * 0.6))
  readonly property real blockGap: Style.spaceReal(17)
  readonly property real iconGap: Style.spaceReal(5)

  property color rosa: "#f74f9e"
  readonly property string colorsTomlPath: (Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "") + "/.local/state")) + "/omarchy/current/theme/colors.toml"

  // Off only to preview states with `omarchy agent look plugin --set`.
  property bool feedEnabled: true
  property bool muted: false
  property var micApps: []
  property string voxtype: ""
  property var batteries: []

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FileView {
    path: root.colorsTomlPath
    watchChanges: true
    onLoaded: {
      var m = String(text() || "").match(/^\s*magenta\s*=\s*"(#[0-9a-fA-F]{6})"/m)
      if (m && m[1]) root.rosa = m[1]
    }
    onFileChanged: reload()
  }

  Process {
    id: feed
    running: root.feedEnabled && !root.vertical
    stdinEnabled: true
    command: ["python3", "-I", root.feedPath, String(root.batteryIntervalSec)]
    stdout: SplitParser { onRead: function(line) { root.apply(line) } }
    onExited: if (root.feedEnabled && !root.vertical) restart.restart()
  }
  Timer { id: restart; interval: 10000; onTriggered: if (!feed.running) feed.running = true }

  function apply(line) {
    if (!line || line.length > 100000) return
    try {
      var d = JSON.parse(line)
      var mic = d.mic || {}
      root.muted = mic.muted === true
      root.voxtype = String(mic.voxtype || "")
      var apps = []
      if (Array.isArray(mic.apps)) for (var i = 0; i < mic.apps.length && i < 8; i++) apps.push(String(mic.apps[i]).slice(0, 60))
      root.micApps = apps
      var bats = []
      if (Array.isArray(d.batteries)) {
        for (var j = 0; j < d.batteries.length && j < 12; j++) {
          var b = d.batteries[j] || {}
          bats.push({
            name: String(b.name || "").slice(0, 60),
            percent: Math.max(0, Math.min(100, parseInt(b.percent, 10) || 0)),
            charging: b.charging === true,
            kind: String(b.kind || "")
          })
        }
      }
      root.batteries = bats
    } catch (e) {}
  }

  readonly property bool dictating: voxtype === "recording"
  readonly property bool transcribing: voxtype === "transcribing"
  readonly property bool micInUse: micApps.length > 0
  readonly property bool micVisible: dictating || transcribing || micInUse || (muted && showMuted)
  readonly property var lowBatteries: {
    var out = []
    for (var i = 0; i < batteries.length; i++)
      if (batteries[i].percent <= root.batteryThreshold && !batteries[i].charging) out.push(batteries[i])
    return out
  }

  function batteryGlyph(kind) {
    var k = String(kind).toLowerCase()
    if (k.indexOf("audio") !== -1 || k.indexOf("headset") !== -1 || k.indexOf("headphone") !== -1) return "\u{F02CB}"
    if (k.indexOf("keyboard") !== -1) return "\u{F030C}"
    return "\u{F037D}"
  }

  // Tooltips go through the bar's shared tooltip: keep app names inert.
  function inert(text) { return String(text).replace(/[<>&]/g, "") }

  readonly property string tooltip: {
    var lines = []
    if (dictating) lines.push(strings.t("recording"))
    else if (transcribing) lines.push(strings.t("transcribing"))
    if (micInUse) lines.push(strings.t("inUse").arg(inert(micApps.join(", "))))
    lines.push(muted ? strings.t("muted") : strings.t("live"))
    lines.push("")
    lines.push(strings.t("batteries") + ":")
    if (batteries.length === 0) lines.push("  " + strings.t("noBatteries"))
    for (var i = 0; i < batteries.length; i++)
      lines.push("  " + inert(batteries[i].name) + " " + batteries[i].percent + "%" + (batteries[i].charging ? " (" + strings.t("charging") + ")" : ""))
    lines.push("")
    lines.push(strings.t("hint"))
    return lines.join("\n")
  }

  visible: !root.vertical && (micVisible || lowBatteries.length > 0)
  implicitWidth: visible ? row.implicitWidth + root.blockGap : 0
  implicitHeight: root.barSize

  Rectangle {
    anchors.fill: parent
    anchors.topMargin: 2
    anchors.bottomMargin: 2
    radius: 4
    color: mouseArea.containsMouse ? Util.alpha(root.barFg, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  Row {
    id: row
    anchors.centerIn: parent
    spacing: root.blockGap

    // Microphone
    Item {
      visible: root.micVisible
      anchors.verticalCenter: parent.verticalCenter
      width: micGlyph.implicitWidth
      height: micGlyph.implicitHeight

      Text {
        id: micGlyph
        textFormat: Text.PlainText
        text: root.muted && !root.dictating ? "\u{F036D}" : "\u{F036C}"
        font.family: root.fontFamily
        font.pixelSize: root.glyphPx
        color: root.dictating ? Commons.Color.urgent
          : (root.transcribing ? Commons.Color.accent
          : (root.micInUse ? (root.muted ? Util.alpha(root.barFg, 0.5) : root.rosa)
          : Util.alpha(root.barFg, 0.5)))
      }

      // Recording dot while Voxtype listens.
      Rectangle {
        visible: root.dictating
        width: Math.max(5, Math.round(root.glyphPx * 0.38))
        height: width
        radius: width / 2
        color: Commons.Color.urgent
        border.width: 1
        border.color: Commons.Color.bar.background
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: -2
        SequentialAnimation on opacity {
          running: root.dictating
          loops: Animation.Infinite
          NumberAnimation { to: 0.35; duration: Style.duration(600); easing.type: Easing.InOutSine }
          NumberAnimation { to: 1.0; duration: Style.duration(600); easing.type: Easing.InOutSine }
        }
      }
    }

    // Low batteries
    Repeater {
      model: root.lowBatteries
      delegate: Row {
        required property var modelData
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.iconGap
        readonly property color levelColor: modelData.percent <= 10 ? Commons.Color.urgent : root.rosa

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.batteryGlyph(modelData.kind)
          font.family: root.fontFamily
          font.pixelSize: root.glyphPx
          color: parent.levelColor
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(modelData.percent, 0) + "%"
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          color: parent.levelColor
        }
      }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: {
      if (root.bar) {
        root.bar.hideTooltip(root)
        root.bar.run("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")
      }
    }
    onEntered: if (root.bar) root.bar.showTooltip(root, root.tooltip)
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }
}
