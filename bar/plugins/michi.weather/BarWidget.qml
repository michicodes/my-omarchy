import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "michi.weather"

  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
  readonly property int linePx: Math.max(8, Math.round(root.barSize * 0.36))
  readonly property int moonPx: Math.max(14, root.barSize - 10)

  property string previewTemp: ""
  property string previewHumidity: ""
  readonly property string tempNum: previewTemp !== "" ? previewTemp : (panelLoader.item && panelLoader.item.reportTempNum ? String(panelLoader.item.reportTempNum) : "")
  readonly property string humidityText: previewHumidity !== "" ? previewHumidity : (panelLoader.item && panelLoader.item.reportHumidity ? String(panelLoader.item.reportHumidity) : "")
  readonly property string fallbackLabel: panelLoader.item && panelLoader.item.label ? String(panelLoader.item.label) : ""
  readonly property string tempLine: tempNum !== "" ? (tempNum + "°") : fallbackLabel

  // Synodic lunar phase in [0, 1): 0 = new, 0.25 = first quarter, 0.5 = full, 0.75 = last quarter
  property real moonPhase: computeMoonPhase(new Date())

  function computeMoonPhase(date) {
    var knownNewMoon = Date.UTC(2000, 0, 6, 18, 14, 0)
    var synodicDays = 29.53058867
    var days = (date.getTime() - knownNewMoon) / 86400000.0
    var phase = (days % synodicDays) / synodicDays
    if (phase < 0) phase += 1.0
    return phase
  }

  Timer {
    interval: 3600000
    running: true
    repeat: true
    onTriggered: {
      root.moonPhase = root.computeMoonPhase(new Date())
      moonCanvas.requestPaint()
    }
  }

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = root.vertical ? vButton : hContainer
    if ("hostWidget" in target) target.hostWidget = root
  }

  function refresh() {
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  function togglePanel() {
    if (panelLoader.item && panelLoader.item.toggle) panelLoader.item.toggle()
  }

  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false

  function open() {
    if (panelLoader.item && panelLoader.item.openFromHotkey) panelLoader.item.openFromHotkey()
  }

  function close() {
    if (panelLoader.item && panelLoader.item.close) panelLoader.item.close()
  }

  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  visible: tempLine !== ""
  implicitWidth: visible ? (root.vertical ? vButton.implicitWidth : hContainer.implicitWidth) : 0
  implicitHeight: root.vertical ? vButton.implicitHeight : root.barSize

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()
  onVerticalChanged: injectPanel()

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  // Horizontal compact Mac-style readout: 2-line temp/humidity + shaded moon phase
  Item {
    id: hContainer
    visible: !root.vertical
    anchors.fill: parent
    implicitWidth: hRow.implicitWidth + Style.spaceReal(17)  // 8.5px a side, as Omarchy pads its text widgets
    implicitHeight: root.barSize

    Rectangle {
      anchors.fill: parent
      anchors.topMargin: 2
      anchors.bottomMargin: 2
      radius: 4
      color: hMouse.containsMouse || root.opened ? Util.alpha(root.barFg, 0.08) : "transparent"
      Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }

    Row {
      id: hRow
      anchors.centerIn: parent
      spacing: Style.spaceReal(5)

      Column {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0

        Text {
          anchors.right: parent.right
          textFormat: Text.PlainText
          text: root.tempLine
          color: root.barFg
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }

        Text {
          visible: root.humidityText !== ""
          anchors.right: parent.right
          textFormat: Text.PlainText
          text: root.humidityText
          color: Util.alpha(root.barFg, 0.82)
          font.family: root.fontFamily
          font.pixelSize: root.linePx
          lineHeight: 1.0
        }
      }

      Canvas {
        id: moonCanvas
        anchors.verticalCenter: parent.verticalCenter
        width: root.moonPx
        height: root.moonPx
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
          var ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)
          var cx = width / 2.0
          var cy = height / 2.0
          var r = Math.min(cx, cy) - 0.8
          if (r <= 1) return

          var phase = root.moonPhase // 0 = new, 0.5 = full
          var waxing = phase < 0.5
          // Terminator horizontal radius cos(2*pi*phase): +1 at new, 0 at quarter, -1 at full
          var k = Math.cos(phase * 2.0 * Math.PI)

          ctx.save()
          // Clip to moon disc
          ctx.beginPath()
          ctx.arc(cx, cy, r, 0, 2 * Math.PI)
          ctx.clip()

          // Shadowed hemisphere
          ctx.fillStyle = "rgba(95, 105, 120, 0.58)"
          ctx.fillRect(0, 0, width, height)

          // Illuminated hemisphere using scanline-accurate terminator curve
          ctx.fillStyle = "rgba(222, 228, 238, 0.92)"
          ctx.beginPath()
          var steps = 32
          for (var i = 0; i <= steps; i++) {
            var t = -1.0 + (2.0 * i) / steps
            var y = cy + t * r
            var halfW = Math.sqrt(Math.max(0, 1.0 - t * t)) * r
            var limbX = waxing ? (cx + halfW) : (cx - halfW)
            if (i === 0) ctx.moveTo(limbX, y)
            else ctx.lineTo(limbX, y)
          }
          for (var j = steps; j >= 0; j--) {
            var t2 = -1.0 + (2.0 * j) / steps
            var y2 = cy + t2 * r
            var halfW2 = Math.sqrt(Math.max(0, 1.0 - t2 * t2)) * r
            // Terminator x: for waxing, moves from +halfW (new, k=1) to -halfW (full, k=-1)
            var termX = waxing ? (cx + k * halfW2) : (cx - k * halfW2)
            ctx.lineTo(termX, y2)
          }
          ctx.closePath()
          ctx.fill()
          ctx.restore()

          // Subtle rim outline
          ctx.beginPath()
          ctx.arc(cx, cy, r, 0, 2 * Math.PI)
          ctx.strokeStyle = "rgba(210, 220, 232, 0.35)"
          ctx.lineWidth = 0.8
          ctx.stroke()
        }
      }
    }

    MouseArea {
      id: hMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onClicked: function(mouse) {
        if (!root.bar) return
        if (mouse.button === Qt.RightButton) root.bar.run("omarchy-notification-send \"$(omarchy-weather-status)\"")
        else if (mouse.button === Qt.MiddleButton) root.refresh()
        else root.togglePanel()
      }
    }
  }

  // Vertical fallback
  BarIconButton {
    id: vButton
    visible: root.vertical
    anchors.fill: parent
    bar: root.bar
    text: root.fallbackLabel
    slotSize: Style.bar.statusSlot
    tooltipText: ""

    onPressed: function(b) {
      if (!root.bar) return
      if (b === Qt.RightButton) root.bar.run("omarchy-notification-send \"$(omarchy-weather-status)\"")
      else if (b === Qt.MiddleButton) root.refresh()
      else root.togglePanel()
    }
  }
}
