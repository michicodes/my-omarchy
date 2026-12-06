import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// CodexBar-style AI usage in the bar.
//
// Limits, pace, provider status and local spend come from the CodexBar CLI
// (`codexbar`) through codexbar-feed.py. When codexbar has nothing for a
// provider, the snapshot omarchy.agents keeps in
// ~/.local/state/omarchy/agents/usage/ fills in.
BarWidget {
  id: root
  moduleName: "michi.agents-inline"

  // codexbar provider ids; omarchy.agents calls Antigravity "agy".
  readonly property var defaultProviders: ["claude", "codex", "antigravity"]
  readonly property var providerIds: {
    var raw = setting("providers", defaultProviders)
    var list = Array.isArray(raw) && raw.length > 0 ? raw : defaultProviders
    var out = []
    for (var i = 0; i < list.length; i++) {
      var id = String(list[i] || "").toLowerCase().replace(/[^a-z0-9-]/g, "")
      if (id === "agy") id = "antigravity"
      if (id !== "" && out.indexOf(id) === -1) out.push(id)
    }
    return out
  }
  readonly property bool showUnready: setting("showUnready", false) === true
  readonly property bool showCost: setting("showCost", true) !== false
  readonly property int refreshSec: Math.max(60, Number(setting("refreshSeconds", 180)) || 180)
  readonly property string currency: String(setting("currency", "EUR")).toUpperCase() === "USD" ? "USD" : "EUR"
  // What the feed actually delivered: USD when no exchange rate could be had.
  readonly property string feedCurrency: root.feed && root.feed.currency === "EUR" ? "EUR" : "USD"
  readonly property string currencySymbol: root.feedCurrency === "EUR" ? "€" : "$"

  readonly property var omarchyIds: ({ claude: "claude", codex: "codex", antigravity: "agy" })
  readonly property var displayNames: ({ claude: "Claude", codex: "Codex", antigravity: "Antigravity" })

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string usageDir: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omarchy/agents/usage"
  readonly property string feedPath: Qt.resolvedUrl("codexbar-feed.py").toString().replace(/^file:\/\//, "")

  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property color popupFg: Commons.Color.popups.text
  // Pace colors: teal (theme accent) on pace, rosa (theme magenta) over it.
  readonly property color teal: Commons.Color.accent
  property color rosa: "#f74f9e"
  readonly property string colorsTomlPath: (Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")) + "/omarchy/current/theme/colors.toml"
  // Provider marks drawn in teal; the rest keep their own colors.
  readonly property var tintedIcons: ["claude", "antigravity"]
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property int linePx: Math.max(8, Math.round(root.barSize * 0.36))
  readonly property int iconPx: Math.max(12, Math.round(root.barSize * 0.56))
  // Shared bar rhythm: Omarchy's text widgets pad 8.5px a side, so blocks sit
  // 17px apart everywhere; an icon sits 5px from its own text.
  readonly property real blockPad: Style.spaceReal(8.5)
  readonly property real blockGap: blockPad * 2
  readonly property real iconGap: Style.spaceReal(5)

  property double nowMs: Date.now()
  property var records: ({})
  property int dataRevision: 0
  property var feed: null
  property bool feedAvailable: true
  property bool refreshing: false
  property bool popupOpen: false

  function close() { popupOpen = false }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  FileView {
    path: root.colorsTomlPath
    watchChanges: true
    onLoaded: {
      var m = String(text() || "").match(/^\s*magenta\s*=\s*"(#[0-9a-fA-F]{6})"/m)
      if (m && m[1]) root.rosa = m[1]
    }
    onFileChanged: reload()
  }

  // ---- codexbar feed ------------------------------------------------------

  Process {
    id: feedProc
    running: !root.vertical
    stdinEnabled: true
    command: ["python3", "-I", root.feedPath, String(root.refreshSec), root.providerIds.join(","), root.currency]
    stdout: SplitParser {
      onRead: function(line) { root.applyFeed(line) }
    }
    onExited: {
      root.refreshing = false
      if (!root.vertical) feedRestart.restart()
    }
  }

  Timer {
    id: feedRestart
    interval: 15000
    repeat: false
    onTriggered: if (!root.vertical && !feedProc.running) feedProc.running = true
  }

  function applyFeed(line) {
    if (!line || line.length > 2000000) return
    try {
      var parsed = JSON.parse(line)
      if (!parsed || typeof parsed !== "object") return
      root.feedAvailable = parsed.available !== false
      root.feed = parsed
      root.refreshing = false
      root.nowMs = Date.now()
      root.dataRevision++
    } catch (e) {}
  }

  function refreshNow() {
    root.refreshing = true
    if (feedProc.running) feedProc.write("\n")
    if (root.bar) root.bar.run("omarchy-agent-usage-update limits")
  }

  // ---- omarchy.agents fallback ------------------------------------------

  Timer {
    interval: 60000
    running: !root.vertical
    repeat: true
    onTriggered: {
      root.nowMs = Date.now()
      for (var i = 0; i < watcherInstantiator.count; i++) {
        var obj = watcherInstantiator.objectAt(i)
        if (obj) obj.reloadFile()
      }
    }
  }

  Instantiator {
    id: watcherInstantiator
    model: root.providerIds

    delegate: QtObject {
      id: entry
      required property string modelData
      readonly property string omarchyId: String(root.omarchyIds[modelData] || modelData).replace(/[^a-z0-9_-]/gi, "")

      property FileView fileView: FileView {
        path: entry.omarchyId !== "" ? (root.usageDir + "/" + entry.omarchyId + ".json") : ""
        watchChanges: true
        onLoaded: entry.parse(text())
        onFileChanged: reload()
      }

      function reloadFile() {
        if (fileView.path !== "") fileView.reload()
      }

      function parse(raw) {
        if (!raw || raw.length > 2000000) return
        try {
          var parsed = JSON.parse(raw)
          if (parsed && typeof parsed === "object") {
            var next = Object.assign({}, root.records)
            next[entry.modelData] = parsed
            root.records = next
            root.dataRevision++
          }
        } catch (e) {
          // Partial write while the collector updates the file.
        }
      }
    }
  }

  // ---- formatting ----------------------------------------------------------

  function formatDuration(isoStr, nowVal) {
    if (!isoStr) return ""
    var target = Date.parse(String(isoStr))
    if (!isFinite(target)) return ""
    var diffMin = Math.round((target - nowVal) / 60000)
    if (diffMin <= 0) return ""

    var days = Math.floor(diffMin / 1440)
    var hours = Math.floor((diffMin % 1440) / 60)
    var mins = diffMin % 60
    var parts = []
    if (days > 0) {
      parts.push(Commons.I18n.formatNumber(days, 0) + strings.t("unitDay"))
      if (hours > 0) parts.push(Commons.I18n.formatNumber(hours, 0) + strings.t("unitHour"))
    } else if (hours > 0) {
      parts.push(Commons.I18n.formatNumber(hours, 0) + strings.t("unitHour"))
      if (mins > 0) parts.push(Commons.I18n.formatNumber(mins, 0) + strings.t("unitMin"))
    } else {
      parts.push(Commons.I18n.formatNumber(mins, 0) + strings.t("unitMin"))
    }
    return parts.join(" ")
  }

  function initialsTag(label) {
    var words = String(label || "").replace(/\//g, " ").split(/\s+/)
    var skip = ["and", "models", "model", "the", "&", "+"]
    var out = ""
    for (var i = 0; i < words.length && out.length < 3; i++) {
      var w = words[i]
      if (w === "" || skip.indexOf(w.toLowerCase()) !== -1 || !/^[A-Za-z0-9]/.test(w)) continue
      out += w.charAt(0).toUpperCase()
    }
    return out || "·"
  }

  function omarchyTag(id, label, index) {
    var l = String(label || "").toLowerCase()
    if (l.indexOf("5") !== -1 || l.indexOf("session") !== -1) return "5h"
    if (l.indexOf("week") !== -1 || l.indexOf("7") !== -1) return "W"
    return index === 0 ? "5h" : "W"
  }

  // Over pace (spending faster than the window allows) is rosa, close to
  // the even-spend line is teal, comfortably in reserve keeps the base color.
  // Without a pace (idle window, omarchy fallback) only near-full warns.
  function paceColor(w, base) {
    if (!w) return base
    if (w.paceState === "over") return root.rosa
    if (w.paceState === "onPace") return root.teal
    if (w.paceState === "reserve") return base
    if (w.percent >= 95) return Commons.Color.urgent
    if (w.percent >= 80) return Commons.Color.warning
    return base
  }

  function statusColor(indicator) {
    var s = String(indicator || "")
    if (s === "major" || s === "critical") return Commons.Color.urgent
    if (s === "minor") return Commons.Color.warning
    if (s === "maintenance") return Commons.Color.accent
    return "transparent"
  }

  function money(value) {
    var v = Number(value) || 0
    return root.currencySymbol + Commons.I18n.formatNumber(v, v >= 100 ? 0 : 2)
  }

  function iconFor(id) {
    if (id === "claude" || id === "codex") return Qt.resolvedUrl("assets/" + id + ".svg")
    if (id === "antigravity") return Qt.resolvedUrl("assets/agy.svg")
    return Qt.resolvedUrl("assets/claude.svg")
  }

  // One normalized entry per provider: { id, name, plan, windows[], status, error, source }
  function providerEntry(id) {
    var f = root.feed && root.feed.providers ? root.feed.providers[id] : null
    var entry = {
      id: id,
      name: root.displayNames[id] || id,
      plan: "",
      windows: [],
      statusIndicator: "",
      statusText: "",
      error: "",
      source: ""
    }
    if (f && typeof f === "object") {
      if (f.status && typeof f.status === "object") {
        entry.statusIndicator = String(f.status.indicator || "")
        entry.statusText = String(f.status.description || "")
      }
      entry.error = String(f.error || "")
      if (f.ok === true && Array.isArray(f.windows) && f.windows.length > 0) {
        entry.plan = String(f.plan || "")
        entry.source = "codexbar"
        for (var i = 0; i < f.windows.length && i < 4; i++) {
          var w = f.windows[i] || {}
          entry.windows.push({
            tag: String(w.tag || "·"),
            label: String(w.label || ""),
            percent: Math.max(0, Math.min(100, Number(w.percent) || 0)),
            resetsAt: String(w.resetsAt || ""),
            pace: String(w.pace || ""),
            paceState: String(w.paceState || "")
          })
        }
        return entry
      }
    }
    var rec = root.records[id]
    if (rec && typeof rec === "object" && Array.isArray(rec.limits) && rec.limits.length > 0) {
      entry.plan = String(rec.tierLabel || "")
      entry.source = "omarchy"
      for (var j = 0; j < rec.limits.length && j < 4; j++) {
        var lim = rec.limits[j] || {}
        var raw = Number(lim.percent)
        var pct = isFinite(raw) ? (raw <= 1 ? raw * 100 : raw) : 0
        entry.windows.push({
          tag: root.omarchyTag(id, lim.label, j),
          label: String(lim.label || ""),
          percent: Math.max(0, Math.min(100, pct)),
          resetsAt: String(lim.resetsAt || ""),
          pace: "",
          paceState: ""
        })
      }
      entry.error = ""
    } else if (rec && entry.error === "") {
      entry.error = String(rec.usageStatusText || rec.authHelpText || "")
    }
    return entry
  }

  function windowLine(w, nowVal) {
    var line = w.tag + " " + Commons.I18n.formatNumber(Math.round(w.percent), 0) + "%"
    var reset = root.formatDuration(w.resetsAt, nowVal)
    return reset !== "" ? (line + " " + strings.t("inPrefix") + " " + reset) : line
  }

  readonly property var entries: {
    var _rev = root.dataRevision
    var out = []
    for (var i = 0; i < root.providerIds.length; i++) out.push(root.providerEntry(root.providerIds[i]))
    return out
  }

  readonly property var visibleItems: {
    var _now = root.nowMs
    var out = []
    for (var i = 0; i < root.entries.length; i++) {
      var e = root.entries[i]
      if (e.windows.length === 0 && !root.showUnready) continue
      var item = {
        id: e.id,
        icon: root.iconFor(e.id),
        dot: root.statusColor(e.statusIndicator),
        topText: e.name,
        botText: strings.t("notSignedIn"),
        topColor: root.barFg,
        botColor: Util.alpha(root.barFg, 0.6)
      }
      if (e.windows.length > 0) {
        item.topText = root.windowLine(e.windows[0], _now)
        item.topColor = root.paceColor(e.windows[0], root.barFg)
        if (e.windows.length > 1) {
          item.botText = root.windowLine(e.windows[1], _now)
          item.botColor = root.paceColor(e.windows[1], Util.alpha(root.barFg, 0.85))
        } else {
          item.botText = e.plan !== "" ? e.plan : e.name
          item.botColor = Util.alpha(root.barFg, 0.85)
        }
      }
      out.push(item)
    }
    return out
  }

  readonly property var costRows: {
    var _rev = root.dataRevision
    var out = []
    var cost = root.feed && root.feed.cost ? root.feed.cost : {}
    for (var i = 0; i < root.providerIds.length; i++) {
      var id = root.providerIds[i]
      var c = cost[id]
      if (!c || typeof c !== "object") continue
      var today = Number(c.today) || 0
      var last30 = Number(c.last30) || 0
      if (today <= 0 && last30 <= 0) continue
      out.push({ id: id, name: root.displayNames[id] || id, today: today, last30: last30 })
    }
    return out
  }
  readonly property real costToday: {
    var t = 0
    for (var i = 0; i < costRows.length; i++) t += costRows[i].today
    return t
  }
  readonly property real cost30: {
    var t = 0
    for (var i = 0; i < costRows.length; i++) t += costRows[i].last30
    return t
  }
  readonly property bool costVisible: root.showCost && root.costRows.length > 0

  visible: !root.vertical && (visibleItems.length > 0 || costVisible)
  implicitWidth: visible ? itemsRow.implicitWidth + root.blockGap : 0
  implicitHeight: root.barSize

  // ---- bar -----------------------------------------------------------------

  Rectangle {
    anchors.fill: parent
    anchors.topMargin: 2
    anchors.bottomMargin: 2
    radius: 4
    color: (mouseArea.containsMouse || root.popupOpen) ? Util.alpha(root.barFg, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  Row {
    id: itemsRow
    anchors.centerIn: parent
    spacing: root.blockGap

    Repeater {
      model: root.visibleItems

      delegate: Row {
        required property var modelData
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.iconGap

        Item {
          anchors.verticalCenter: parent.verticalCenter
          width: root.iconPx
          height: root.iconPx

          ProviderIcon {
            anchors.fill: parent
            providerId: modelData.id
          }

          // Provider incident badge (status page indicator).
          Rectangle {
            visible: modelData.dot !== "transparent" && String(modelData.dot) !== "#00000000"
            width: Math.max(5, Math.round(root.iconPx * 0.42))
            height: width
            radius: width / 2
            color: modelData.dot
            border.width: 1
            border.color: Commons.Color.bar.background
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: -2
            anchors.bottomMargin: -2
          }
        }

        Column {
          anchors.verticalCenter: parent.verticalCenter
          spacing: 0

          Text {
            textFormat: Text.PlainText
            text: modelData.topText
            color: modelData.topColor
            font.family: root.fontFamily
            font.pixelSize: root.linePx
          }

          Text {
            textFormat: Text.PlainText
            text: modelData.botText
            color: modelData.botColor
            font.family: root.fontFamily
            font.pixelSize: root.linePx
          }
        }
      }
    }

    // Local spend (codexbar cost, list-price estimate from native logs).
    Row {
      visible: root.costVisible
      anchors.verticalCenter: parent.verticalCenter
      spacing: root.iconGap

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: root.currencySymbol
        color: Commons.Color.accent
        font.family: root.fontFamily
        font.pixelSize: Math.round(root.iconPx * 1.3)
        font.bold: true
      }

      Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Text {
          textFormat: Text.PlainText
          text: strings.t("costToday").arg(Commons.I18n.formatNumber(root.costToday, root.costToday >= 100 ? 0 : 2))
          color: root.barFg
          font.family: root.fontFamily
          font.pixelSize: root.linePx
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("cost30").arg(Commons.I18n.formatNumber(root.cost30, root.cost30 >= 100 ? 0 : 2))
          color: Util.alpha(root.barFg, 0.85)
          font.family: root.fontFamily
          font.pixelSize: root.linePx
        }
      }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor

    onClicked: function(mouse) {
      if (root.bar) root.bar.hideTooltip(root)
      if (mouse.button === Qt.RightButton) root.refreshNow()
      else if (mouse.button === Qt.MiddleButton) root.toggleAgentsPanel()
      else root.popupOpen = !root.popupOpen
    }
    onEntered: if (root.bar && !root.popupOpen) root.bar.showTooltip(root, strings.t("tooltip"))
    onExited: if (root.bar) root.bar.hideTooltip(root)
  }

  function toggleAgentsPanel() {
    root.popupOpen = false
    if (!root.bar) return
    var panel = typeof root.bar.findPanelWidget === "function" ? root.bar.findPanelWidget("omarchy.agents") : null
    if (panel && typeof panel.open === "function") {
      if (panel.opened) panel.close()
      else panel.open()
    } else {
      root.bar.run("omarchy-shell -q shell toggle omarchy.agents")
    }
  }

  // ---- popup ---------------------------------------------------------------

  // A provider mark; teal ones are painted through the SVG's alpha, the way
  // the tray recolors symbolic icons, so they follow the theme's accent.
  component ProviderIcon: Item {
    id: iconRoot
    property string providerId: ""
    readonly property bool tinted: root.tintedIcons.indexOf(providerId) !== -1

    Image {
      id: iconImage
      anchors.fill: parent
      source: root.iconFor(iconRoot.providerId)
      sourceSize.width: Math.round(Math.min(width, height) * 2)
      sourceSize.height: Math.round(Math.min(width, height) * 2)
      fillMode: Image.PreserveAspectFit
      smooth: true
      visible: !iconRoot.tinted
      layer.enabled: iconRoot.tinted
    }

    Rectangle {
      anchors.fill: iconImage
      color: root.teal
      visible: iconRoot.tinted
      layer.enabled: iconRoot.tinted
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: iconImage
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }
    }
  }

  component PlainText: Text {
    textFormat: Text.PlainText
    color: root.popupFg
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(cardCol.implicitHeight)

    Column {
      id: cardCol
      width: parent.width
      spacing: Style.space(12)

      Repeater {
        model: root.entries

        delegate: Column {
          id: provCol
          required property var modelData
          readonly property var e: modelData
          width: cardCol.width
          spacing: Style.space(6)
          visible: e.windows.length > 0 || root.showUnready

          Row {
            width: parent.width
            spacing: Style.space(8)

            ProviderIcon {
              anchors.verticalCenter: parent.verticalCenter
              providerId: provCol.e.id
              width: Style.space(16)
              height: Style.space(16)
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              text: provCol.e.name
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            PlainText {
              anchors.verticalCenter: parent.verticalCenter
              visible: text !== ""
              text: provCol.e.plan
              color: Util.alpha(root.popupFg, 0.6)
            }
          }

          PlainText {
            visible: provCol.e.statusIndicator !== "" && provCol.e.statusIndicator !== "none"
            width: parent.width
            text: "● " + provCol.e.statusText
            color: root.statusColor(provCol.e.statusIndicator)
          }

          PlainText {
            visible: provCol.e.windows.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            text: provCol.e.error !== "" ? provCol.e.error : strings.t("notSignedIn")
            color: Util.alpha(root.popupFg, 0.6)
          }

          Repeater {
            model: provCol.e.windows

            delegate: Column {
              required property var modelData
              readonly property var w: modelData
              width: provCol.width
              spacing: Style.space(3)

              Item {
                width: parent.width
                height: labelText.implicitHeight

                PlainText {
                  id: labelText
                  anchors.left: parent.left
                  width: parent.width - pctText.implicitWidth - Style.space(8)
                  text: w.label
                }
                PlainText {
                  id: pctText
                  anchors.right: parent.right
                  text: Commons.I18n.formatNumber(Math.round(w.percent), 0) + "%"
                  font.bold: true
                  color: root.paceColor(w, root.popupFg)
                }
              }

              Rectangle {
                width: parent.width
                height: Style.space(5)
                radius: height / 2
                color: Util.alpha(root.popupFg, 0.12)

                Rectangle {
                  width: Math.max(w.percent > 0 ? height : 0, parent.width * w.percent / 100)
                  height: parent.height
                  radius: height / 2
                  color: root.paceColor(w, Util.alpha(root.popupFg, 0.55))
                }
              }

              PlainText {
                readonly property string reset: root.formatDuration(w.resetsAt, root.nowMs)
                visible: reset !== ""
                width: parent.width
                font.pixelSize: Style.font.bodySmall
                color: Util.alpha(root.popupFg, 0.6)
                text: strings.t("resetsIn").arg(reset)
              }

              PlainText {
                visible: w.pace !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                font.pixelSize: Style.font.bodySmall
                color: Util.alpha(root.popupFg, 0.6)
                text: w.pace.replace(/ \| /g, " · ")
              }
            }
          }
        }
      }

      // Spend
      Column {
        visible: root.costRows.length > 0
        width: parent.width
        spacing: Style.space(4)

        Rectangle { width: parent.width; height: 1; color: Util.alpha(root.popupFg, 0.12) }

        Item {
          width: parent.width
          height: spendTitle.implicitHeight
          PlainText {
            id: spendTitle
            anchors.left: parent.left
            text: strings.t("spendTitle")
            font.bold: true
          }
          PlainText {
            anchors.right: parent.right
            text: strings.t("spendColumns")
            color: Util.alpha(root.popupFg, 0.6)
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        Repeater {
          model: root.costRows
          delegate: Item {
            required property var modelData
            width: parent ? parent.width : 0
            height: costName.implicitHeight
            PlainText { id: costName; anchors.left: parent.left; text: modelData.name }
            PlainText {
              anchors.right: parent.right
              text: root.money(modelData.today) + "  /  " + root.money(modelData.last30)
            }
          }
        }

        PlainText {
          width: parent.width
          wrapMode: Text.WordWrap
          font.pixelSize: Style.font.bodySmall
          color: Util.alpha(root.popupFg, 0.5)
          text: root.feedCurrency === "EUR" && root.feed && root.feed.fxRate
            ? strings.t("spendNoteEur").arg(Commons.I18n.formatNumber(1 / root.feed.fxRate, 4)).arg(String(root.feed.fxDate || ""))
            : strings.t("spendNote")
        }
      }

      Rectangle { width: parent.width; height: 1; color: Util.alpha(root.popupFg, 0.12) }

      Item {
        width: parent.width
        height: Math.max(updatedText.implicitHeight, actionsRow.implicitHeight)

        PlainText {
          id: updatedText
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          font.pixelSize: Style.font.bodySmall
          color: Util.alpha(root.popupFg, 0.5)
          text: {
            if (!root.feedAvailable) return strings.t("noCodexbar")
            if (root.refreshing) return strings.t("refreshing")
            if (!root.feed || !root.feed.ts) return strings.t("loading")
            return strings.t("updated").arg(Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.feed.ts), "HH:mm"))
          }
        }

        Row {
          id: actionsRow
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(12)

          PlainText {
            text: strings.t("refresh")
            color: refreshMouse.containsMouse ? Commons.Color.accent : root.popupFg
            font.pixelSize: Style.font.bodySmall
            MouseArea {
              id: refreshMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.refreshNow()
            }
          }
          PlainText {
            text: strings.t("agentsPanel")
            color: panelMouse.containsMouse ? Commons.Color.accent : root.popupFg
            font.pixelSize: Style.font.bodySmall
            MouseArea {
              id: panelMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.toggleAgentsPanel()
            }
          }
        }
      }
    }
  }
}
