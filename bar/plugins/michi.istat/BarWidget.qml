import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "michi.istat"

  readonly property int intervalSec: Math.max(1, Math.min(10, parseInt(setting("intervalSec", 2), 10) || 2))
  readonly property string pingHost: String(setting("pingHost", "1.1.1.1") || "1.1.1.1")
  readonly property string diskPath: String(setting("diskPath", "/") || "/")
  readonly property string powerBottom: String(setting("powerBottom", "fan") || "fan")
  // Which fan the bar shows: "cpu" (CPU fan header), "max" (busiest fan) or "gpu".
  readonly property string fanSource: String(setting("fanSource", "cpu") || "cpu")
  property var boardFans: []
  readonly property var shownFan: {
    var fans = root.boardFans
    if (root.fanSource === "gpu" || fans.length === 0) return { label: "GPU", pct: root.gpuFanPct }
    if (root.fanSource === "max") {
      var best = null
      for (var i = 0; i < fans.length; i++)
        if (fans[i].pct !== null && (!best || fans[i].pct > best.pct)) best = fans[i]
      if (best) return best
    }
    for (var j = 0; j < fans.length; j++)
      if (String(fans[j].label).toLowerCase().indexOf("cpu") !== -1 && fans[j].pct !== null) return fans[j]
    return fans[0].pct !== null ? fans[0] : { label: "GPU", pct: root.gpuFanPct }
  }
  readonly property string configuredSecondary: String(setting("secondaryColor", "") || "").trim()

  readonly property bool showPing: setting("showPing", true) !== false
  readonly property bool showNet: setting("showNet", true) !== false
  readonly property bool showCpu: setting("showCpu", true) !== false
  readonly property bool showGpu: setting("showGpu", true) !== false
  readonly property bool showMem: setting("showMem", true) !== false
  readonly property bool showDisk: setting("showDisk", true) !== false
  readonly property bool showPower: setting("showPower", true) !== false
  readonly property bool showTemps: setting("showTemps", true) !== false
  readonly property bool showEnergyCost: setting("showEnergyCost", true) !== false
  // Electricity price in €/kWh, and watts the sensors don't see (board, RAM,
  // drives, PSU losses) added to CPU+GPU for the energy cost.
  readonly property real pricePerKwh: Math.max(0, Number(setting("pricePerKwh", 0.35)) || 0)
  readonly property real extraWatts: Math.max(0, Math.min(1000, Number(setting("extraWatts", 0)) || 0))

  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color primaryAccent: Commons.Color.accent
  property color themeMagenta: "#f74f9e"
  readonly property color secondaryAccent: configuredSecondary !== "" ? configuredSecondary : themeMagenta
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

  readonly property int linePx: Math.max(8, Math.round(root.barSize * 0.36))
  // Shared bar rhythm: Omarchy's text widgets pad 8.5px a side, so blocks sit
  // 17px apart everywhere. Readouts reserve room for their longest usual
  // value in characters (the bar font is monospaced), so numbers don't shift
  // their neighbours every sample without leaving wide holes either.
  readonly property real blockPad: Style.spaceReal(8.5)
  readonly property real blockGap: blockPad * 2
  readonly property real ch: lineMetrics.advanceWidth("0")
  function chars(n) { return Math.ceil(root.ch * n) }

  FontMetrics {
    id: lineMetrics
    font.family: root.fontFamily
    font.pixelSize: root.linePx
  }
  readonly property int graphW: Math.max(26, Math.round(root.barSize * 1.12))
  readonly property int graphH: Math.max(16, root.barSize - 6)
  readonly property int historyMax: 28

  property bool popupOpen: false
  function close() { popupOpen = false }

  // Live telemetry state
  property bool hasSample: false
  property bool pingOk: false
  property real pingMs: -1
  property real rxBps: 0
  property real txBps: 0
  property string iface: ""
  property real cpuUser: 0
  property real cpuSys: 0
  property real cpuTotal: 0
  property real cpuTempC: 0
  property real cpuPowerW: 0
  property real gpuUtil: 0
  property real gpuVramUsed: 0
  property real gpuVramTotal: 0
  property real gpuPowerW: 0
  property real gpuTempC: 0
  property int gpuFanPct: 0
  property string gpuName: ""
  property real totalPowerW: 0
  property real energyTodayWh: 0
  property real energyMonthWh: 0
  property real energyMonthProjectedWh: -1
  readonly property real costToday: energyTodayWh / 1000 * pricePerKwh
  readonly property real costMonth: energyMonthWh / 1000 * pricePerKwh

  function euros(v) { return "€" + Commons.I18n.formatNumber(v, v >= 100 ? 0 : 2) }
  function tempColor(t, warm) {
    if (t >= warm + 10) return Commons.Color.urgent
    if (t >= warm) return root.secondaryAccent
    return root.barFg
  }
  property real memUsedGb: 0
  property real memAvailGb: 0
  property real memTotalGb: 0
  property real diskUsedGb: 0
  property real diskFreeGb: 0
  property real diskTotalGb: 0

  property var cpuHistory: []
  property var gpuHistory: []

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string colorsTomlPath: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omarchy/current/theme/colors.toml"
  readonly property string collectorPath: Qt.resolvedUrl("collector.py").toString().replace(/^file:\/\//, "")

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  FileView {
    id: themeColorsFile
    path: root.colorsTomlPath
    watchChanges: true
    onLoaded: root.parseThemeMagenta(text())
    onFileChanged: reload()
  }

  function parseThemeMagenta(raw) {
    if (!raw) return
    var m = String(raw).match(/^\s*magenta\s*=\s*"(#[0-9a-fA-F]{6})"/m)
    if (m && m[1]) root.themeMagenta = m[1]
  }

  function formatRate(bps) {
    var v = Number(bps) || 0
    // At most three digits, so "999 KB/s" is the longest it gets.
    var units = [" B/s", " KB/s", " MB/s", " GB/s"]
    var u = 0
    while (v >= 999.5 && u < units.length - 1) { v /= 1024; u++ }
    return Commons.I18n.formatNumber(v, (u > 0 && v < 9.95) ? 1 : 0) + units[u]
  }

  function formatGb(gb) {
    var v = Number(gb) || 0
    var decimals = v >= 100 ? 1 : 1
    return Commons.I18n.formatNumber(v, decimals) + " GB"
  }

  function pingDotColor() {
    if (!hasSample) return Util.alpha(barFg, 0.35)
    if (!pingOk || pingMs < 0) return Commons.Color.urgent
    if (pingMs >= 200) return Commons.Color.urgent
    if (pingMs >= 100) return Commons.Color.warning
    return primaryAccent
  }

  function applySample(line) {
    var raw = String(line || "").trim()
    if (!raw || raw[0] !== "{") return
    try {
      var d = JSON.parse(raw)
      hasSample = true
      pingOk = d.pingOk === true
      pingMs = Number(d.pingMs)
      rxBps = Math.max(0, Number(d.rxBps) || 0)
      txBps = Math.max(0, Number(d.txBps) || 0)
      iface = String(d.iface || "").slice(0, 32)
      cpuUser = Math.max(0, Math.min(100, Number(d.cpuUser) || 0))
      cpuSys = Math.max(0, Math.min(100, Number(d.cpuSys) || 0))
      cpuTotal = Math.max(0, Math.min(100, Number(d.cpuTotal) || 0))
      cpuTempC = Number(d.cpuTempC) || 0
      cpuPowerW = Number(d.cpuPowerW) || 0
      gpuUtil = Math.max(0, Math.min(100, Number(d.gpuUtil) || 0))
      gpuVramUsed = Number(d.gpuVramUsed) || 0
      gpuVramTotal = Number(d.gpuVramTotal) || 0
      gpuPowerW = Number(d.gpuPowerW) || 0
      gpuTempC = Number(d.gpuTempC) || 0
      gpuFanPct = Math.max(0, Math.min(100, parseInt(d.gpuFanPct, 10) || 0))
      var fans = []
      if (Array.isArray(d.fans)) {
        for (var fi = 0; fi < d.fans.length && fi < 12; fi++) {
          var fan = d.fans[fi] || {}
          var pct = Number(fan.pct)
          fans.push({
            label: String(fan.label || "").slice(0, 40),
            rpm: Math.max(0, parseInt(fan.rpm, 10) || 0),
            pct: isFinite(pct) && fan.pct !== null ? Math.max(0, Math.min(100, Math.round(pct))) : null
          })
        }
      }
      boardFans = fans
      gpuName = String(d.gpuName || "").slice(0, 64)
      totalPowerW = Number(d.totalPowerW) || 0
      energyTodayWh = Math.max(0, Number(d.energyTodayWh) || 0)
      energyMonthWh = Math.max(0, Number(d.energyMonthWh) || 0)
      energyMonthProjectedWh = Number(d.energyMonthProjectedWh)
      if (!isFinite(energyMonthProjectedWh)) energyMonthProjectedWh = -1
      memUsedGb = Number(d.memUsedGb) || 0
      memAvailGb = Number(d.memAvailGb) || 0
      memTotalGb = Number(d.memTotalGb) || 0
      diskUsedGb = Number(d.diskUsedGb) || 0
      diskFreeGb = Number(d.diskFreeGb) || 0
      diskTotalGb = Number(d.diskTotalGb) || 0

      var nextCpu = cpuHistory.slice()
      nextCpu.push({ u: cpuUser, s: cpuSys })
      if (nextCpu.length > historyMax) nextCpu.shift()
      cpuHistory = nextCpu

      var nextGpu = gpuHistory.slice()
      nextGpu.push(gpuUtil)
      if (nextGpu.length > historyMax) nextGpu.shift()
      gpuHistory = nextGpu

      cpuCanvas.requestPaint()
      gpuCanvas.requestPaint()
    } catch (e) {
      // Ignore malformed lines
    }
  }

  Process {
    id: collector
    running: !root.vertical
    command: ["python3", root.collectorPath, String(root.intervalSec), root.pingHost, root.diskPath, String(root.extraWatts)]

    stdout: SplitParser {
      onRead: function(line) { root.applySample(line) }
    }

    onExited: {
      if (!root.vertical) restartTimer.restart()
    }
  }

  Timer {
    id: restartTimer
    interval: 5000
    repeat: false
    onTriggered: {
      if (!root.vertical && !collector.running) collector.running = true
    }
  }

  visible: !root.vertical
  implicitWidth: visible ? stripRow.implicitWidth + root.blockGap : 0
  implicitHeight: root.barSize

  Rectangle {
    anchors.fill: parent
    anchors.topMargin: 2
    anchors.bottomMargin: 2
    radius: 4
    color: mouseArea.containsMouse || root.popupOpen ? Util.alpha(root.barFg, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  Row {
    id: stripRow
    anchors.centerIn: parent
    spacing: root.blockGap

    // 1. Ping dot + latency
    Column {
      visible: root.showPing
      anchors.verticalCenter: parent.verticalCenter
      spacing: 1
      width: Math.max(root.chars(5), pingText.implicitWidth)

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 7
        height: 7
        radius: 3.5
        color: root.pingDotColor()
      }

      Text {
        id: pingText
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: !root.hasSample
          ? "…"
          : (root.pingOk && root.pingMs >= 0
              ? (Commons.I18n.formatNumber(Math.round(root.pingMs), 0) + "ms")
              : strings.t("offline"))
        color: Util.alpha(root.barFg, 0.88)
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        lineHeight: 1.0
      }
    }

    // 2. Network Up / Down
    Column {
      visible: root.showNet
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      width: Math.max(lineMetrics.advanceWidth("↑") + 3 + root.chars(8), Math.max(txRow.implicitWidth, rxRow.implicitWidth))

      Row {
        id: txRow
        anchors.right: parent.right
        spacing: 3
        Text {
          textFormat: Text.PlainText
          text: "↑"
          color: Util.alpha(root.barFg, 0.72)
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
        Text {
          textFormat: Text.PlainText
          text: root.formatRate(root.txBps)
          color: root.barFg
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
      }

      Row {
        id: rxRow
        anchors.right: parent.right
        spacing: 3
        Text {
          textFormat: Text.PlainText
          text: "↓"
          color: Util.alpha(root.barFg, 0.72)
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
        Text {
          textFormat: Text.PlainText
          text: root.formatRate(root.rxBps)
          color: root.barFg
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
      }
    }

    // 3. CPU + GPU history sparkline pair (tightly grouped like iStat Menus)
    Row {
      visible: root.showCpu || root.showGpu
      anchors.verticalCenter: parent.verticalCenter
      spacing: 3

      // CPU stacked area graph (rosa sys bottom + teal user top)
      Rectangle {
        visible: root.showCpu
        width: root.graphW
        height: root.graphH
        radius: 2
        color: Qt.rgba(0, 0, 0, 0.24)
        border.width: 1
        border.color: Util.alpha(root.barFg, 0.34)
        clip: true

        Canvas {
          id: cpuCanvas
          anchors.fill: parent
          anchors.margins: 1

          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var hist = root.cpuHistory
            var n = hist.length
            if (n === 0) return

            var colW = width / Math.max(1, root.historyMax)
            var drawW = Math.max(1, Math.ceil(colW))
            var startX = width - n * colW

            for (var i = 0; i < n; i++) {
              var u = Math.min(100, Math.max(0, hist[i].u || 0))
              var s = Math.min(100, Math.max(0, hist[i].s || 0))
              var tot = Math.min(100, u + s)
              var x = Math.floor(startX + i * colW)

              var totH = Math.max(tot > 0 ? 1.5 : 0, (tot / 100.0) * height)
              var sysH = Math.max(s > 0 ? 1.0 : 0, (s / 100.0) * height)
              if (sysH > totH) sysH = totH

              if (totH > 0) {
                ctx.fillStyle = root.primaryAccent
                ctx.fillRect(x, height - totH, drawW, totH)
              }
              if (sysH > 0) {
                ctx.fillStyle = root.secondaryAccent
                ctx.fillRect(x, height - sysH, drawW, sysH)
              }
            }
          }
        }
      }

      // GPU area graph (teal util + thin rosa VRAM bar at bottom)
      Rectangle {
        visible: root.showGpu
        width: root.graphW
        height: root.graphH
        radius: 2
        color: Qt.rgba(0, 0, 0, 0.24)
        border.width: 1
        border.color: Util.alpha(root.barFg, 0.34)
        clip: true

        Canvas {
          id: gpuCanvas
          anchors.fill: parent
          anchors.margins: 1

          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var hist = root.gpuHistory
            var n = hist.length
            if (n === 0) return

            var colW = width / Math.max(1, root.historyMax)
            var drawW = Math.max(1, Math.ceil(colW))
            var startX = width - n * colW

            for (var i = 0; i < n; i++) {
              var val = Math.min(100, Math.max(0, hist[i] || 0))
              var barH = Math.max(val > 0 ? 1.5 : 0, (val / 100.0) * height)
              if (barH > 0) {
                var x = Math.floor(startX + i * colW)
                ctx.fillStyle = root.primaryAccent
                ctx.fillRect(x, height - barH, drawW, barH)
              }
            }

            // Subtle 1.5px VRAM usage indicator along bottom edge
            if (root.gpuVramTotal > 0) {
              var vramFrac = Math.min(1, root.gpuVramUsed / root.gpuVramTotal)
              ctx.fillStyle = root.secondaryAccent
              ctx.fillRect(0, height - 1.5, width * vramFrac, 1.5)
            }
          }
        }
      }
    }

    // 4. Memory (used rosa / avail teal)
    Column {
      visible: root.showMem
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      width: Math.max(root.chars(7), Math.max(memUsedText.implicitWidth, memAvailText.implicitWidth))

      Text {
        id: memUsedText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: root.formatGb(root.memUsedGb)
        color: root.secondaryAccent
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        font.bold: true
        lineHeight: 1.0
      }

      Text {
        id: memAvailText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: root.formatGb(root.memAvailGb)
        color: root.primaryAccent
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        font.bold: true
        lineHeight: 1.0
      }
    }

    // 5. Disk (used rosa / free teal)
    Column {
      visible: root.showDisk
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      width: Math.max(root.chars(8), Math.max(diskUsedText.implicitWidth, diskFreeText.implicitWidth))

      Text {
        id: diskUsedText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: root.formatGb(root.diskUsedGb)
        color: root.secondaryAccent
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        font.bold: true
        lineHeight: 1.0
      }

      Text {
        id: diskFreeText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: root.formatGb(root.diskFreeGb)
        color: root.primaryAccent
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        font.bold: true
        lineHeight: 1.0
      }
    }

    // 6. Temperatures: CPU over GPU
    Column {
      visible: root.showTemps
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      width: Math.max(root.chars(5), Math.max(cpuTempText.implicitWidth, gpuTempText.implicitWidth))

      Text {
        id: cpuTempText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: "C " + Commons.I18n.formatNumber(Math.round(root.cpuTempC), 0) + "°"
        color: root.tempColor(root.cpuTempC, 80)
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        lineHeight: 1.0
      }
      Text {
        id: gpuTempText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: "G " + Commons.I18n.formatNumber(Math.round(root.gpuTempC), 0) + "°"
        color: root.tempColor(root.gpuTempC, 75)
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        lineHeight: 1.0
      }
    }

    // 7. Power / Fan (or Temp)
    Column {
      visible: root.showPower
      anchors.verticalCenter: parent.verticalCenter
      spacing: 0
      width: Math.max(root.chars(4), Math.max(powerTopText.implicitWidth, powerBotText.implicitWidth))

      Text {
        id: powerTopText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: Commons.I18n.formatNumber(Math.round(root.totalPowerW), 0) + "W"
        color: root.barFg
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        lineHeight: 1.0
      }

      Text {
        id: powerBotText
        anchors.right: parent.right
        textFormat: Text.PlainText
        text: root.powerBottom === "temp"
          ? (Commons.I18n.formatNumber(Math.round(root.cpuTempC), 0) + "°")
          : (Commons.I18n.formatNumber(root.shownFan.pct, 0) + "%")
        color: Util.alpha(root.barFg, 0.8)
        font.family: root.fontFamily
        font.pixelSize: root.linePx
        lineHeight: 1.0
      }
    }

    // 8. Electricity cost: today over this month (measured watts × price)
    Row {
      visible: root.showEnergyCost && root.pricePerKwh > 0
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.spaceReal(5)

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: "\u{F0241}"
        color: Commons.Color.accent
        font.family: root.fontFamily
        font.pixelSize: Math.round(root.barSize * 0.6)
      }
      Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        Text {
          textFormat: Text.PlainText
          text: strings.t("energyToday").arg(root.euros(root.costToday))
          color: root.barFg
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
        Text {
          textFormat: Text.PlainText
          text: strings.t("energyMonth").arg(root.euros(root.costMonth))
          color: Util.alpha(root.barFg, 0.85)
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
      }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor

    onClicked: function(mouse) {
      if (root.bar) root.bar.hideTooltip(root)
      if (mouse.button === Qt.RightButton) {
        if (root.bar) root.bar.run("omarchy-launch-tui btop")
      } else {
        root.popupOpen = !root.popupOpen
      }
    }

    onEntered: {
      if (root.bar && !root.popupOpen) root.bar.showTooltip(root, strings.t("tooltip"))
    }
    onExited: {
      if (root.bar) root.bar.hideTooltip(root)
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(380))
    contentHeight: popup.fittedContentHeight(cardCol.implicitHeight)

    Column {
      id: cardCol
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Grid {
        width: parent.width
        columns: 2
        columnSpacing: Style.space(12)
        rowSpacing: Style.space(5)

        // CPU
        Text {
          textFormat: Text.PlainText
          text: strings.t("cpu")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(root.cpuTotal, 0) + "% ("
                + Commons.I18n.formatNumber(root.cpuUser, 0) + "% / "
                + Commons.I18n.formatNumber(root.cpuSys, 0) + "%) · "
                + Commons.I18n.formatNumber(root.cpuTempC, 0) + "°C"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // GPU
        Text {
          textFormat: Text.PlainText
          text: strings.t("gpu")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(root.gpuUtil, 0) + "% · "
                + Commons.I18n.formatNumber(root.gpuVramUsed, 1) + "/"
                + Commons.I18n.formatNumber(root.gpuVramTotal, 0) + " GB · "
                + Commons.I18n.formatNumber(root.gpuTempC, 0) + "°C"
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Memory
        Text {
          textFormat: Text.PlainText
          text: strings.t("memory")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.formatGb(root.memUsedGb) + " " + strings.t("used") + " · "
                + root.formatGb(root.memAvailGb) + " " + strings.t("avail")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Disk
        Text {
          textFormat: Text.PlainText
          text: strings.t("disk") + " (" + root.diskPath + ")"
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.formatGb(root.diskUsedGb) + " " + strings.t("used") + " · "
                + root.formatGb(root.diskFreeGb) + " " + strings.t("free")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Power
        Text {
          textFormat: Text.PlainText
          text: strings.t("power")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: Commons.I18n.formatNumber(root.totalPowerW, 0) + "W (CPU "
                + Commons.I18n.formatNumber(root.cpuPowerW, 0) + "W + GPU "
                + Commons.I18n.formatNumber(root.gpuPowerW, 0) + "W)"
                + (root.extraWatts > 0 ? (" + " + Commons.I18n.formatNumber(root.extraWatts, 0) + "W " + strings.t("extra")) : "")
                + "\n" + strings.t("energyLine")
                    .arg(Commons.I18n.formatNumber(root.energyTodayWh / 1000, 2)).arg(root.euros(root.costToday))
                    .arg(Commons.I18n.formatNumber(root.energyMonthWh / 1000, 2)).arg(root.euros(root.costMonth))
                + "\n" + (root.energyMonthProjectedWh >= 0
                    ? strings.t("energyProjected").arg(root.euros(root.energyMonthProjectedWh / 1000 * root.pricePerKwh))
                    : strings.t("energyLearning"))
                + "\n" + strings.t("energyPrice").arg(Commons.I18n.formatNumber(root.pricePerKwh, 2))
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Fans
        Text {
          textFormat: Text.PlainText
          text: strings.t("fans")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Column {
          spacing: 0
          Repeater {
            model: root.boardFans
            delegate: Text {
              required property var modelData
              textFormat: Text.PlainText
              text: modelData.label + " · " + Commons.I18n.formatNumber(modelData.rpm, 0) + " rpm"
                    + (modelData.pct !== null ? (" · " + Commons.I18n.formatNumber(modelData.pct, 0) + "%") : "")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }
          Text {
            textFormat: Text.PlainText
            text: "GPU · " + Commons.I18n.formatNumber(root.gpuFanPct, 0) + "%"
                  + (root.gpuFanPct <= 0 ? (" (" + strings.t("fanIdle") + ")") : "")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }
        }

        // Network
        Text {
          textFormat: Text.PlainText
          text: strings.t("network")
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: "↑ " + root.formatRate(root.txBps) + " · ↓ " + root.formatRate(root.rxBps)
                + (root.iface !== "" ? (" (" + root.iface + ")") : "")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }

        // Ping
        Text {
          textFormat: Text.PlainText
          text: strings.t("ping") + " (" + root.pingHost + ")"
          color: Util.alpha(Commons.Color.popups.text, 0.68)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
        Text {
          textFormat: Text.PlainText
          text: root.pingOk && root.pingMs >= 0
                ? (Commons.I18n.formatNumber(root.pingMs, 1) + " ms")
                : strings.t("offline")
          color: root.pingDotColor()
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
        }
      }
    }
  }
}
