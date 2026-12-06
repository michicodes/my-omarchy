import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "michi.calendar-badge"

  property date today: new Date()
  readonly property var formatLocale: Qt.locale(Commons.I18n.formatLocale)

  readonly property string weekdayShort: {
    var s = today.toLocaleString(formatLocale, "ddd").replace(/\.$/, "")
    return s.slice(0, 2).toUpperCase()
  }
  readonly property string dayNumber: Commons.I18n.formatNumber(today.getDate(), 0)

  readonly property color accentColor: Commons.Color.accent
  readonly property color barFg: root.bar ? root.bar.barForeground : Commons.Color.foreground
  readonly property string fontFamily: root.bar ? root.bar.fontFamily : Style.font.family

  readonly property int badgeW: Math.max(18, Math.round(root.barSize * 0.72))
  readonly property int badgeH: Math.max(18, root.barSize - 6)
  readonly property int headerH: Math.max(6, Math.round(badgeH * 0.36))

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.today = new Date()
  }

  visible: !root.vertical
  implicitWidth: visible ? badgeW + Style.spaceReal(17) : 0  // 8.5px a side, as Omarchy pads its text widgets
  implicitHeight: root.barSize

  Rectangle {
    anchors.fill: parent
    anchors.topMargin: 2
    anchors.bottomMargin: 2
    radius: 4
    color: mouseArea.containsMouse ? Util.alpha(root.barFg, 0.08) : "transparent"
    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }

  Rectangle {
    id: badge
    anchors.centerIn: parent
    width: root.badgeW
    height: root.badgeH
    radius: 3
    color: "#f2f4f8"
    clip: true

    // Teal weekday header strip (like Itsycal / iStat Menus)
    Rectangle {
      id: headerBar
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      height: root.headerH
      color: root.accentColor

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.weekdayShort
        color: "#ffffff"
        font.family: root.fontFamily
        font.pixelSize: Math.max(6, root.headerH - 1)
        font.bold: true
        lineHeight: 1.0
      }
    }

    // Crisp dark day number on white bottom body
    Item {
      anchors.top: headerBar.bottom
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.dayNumber
        color: "#14161e"
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.badgeH - root.headerH - 2)
        font.bold: true
        lineHeight: 1.0
      }
    }
  }

  MouseArea {
    id: mouseArea
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor

    onClicked: {
      if (root.bar) root.bar.hideTooltip(root)
      if (!root.bar) return
      var clockWidget = typeof root.bar.findPanelWidget === "function"
        ? root.bar.findPanelWidget("omarchy.clock")
        : null
      if (clockWidget && typeof clockWidget.togglePanel === "function") {
        clockWidget.togglePanel()
      } else {
        root.bar.run("omarchy-shell -q shell toggle omarchy.clock")
      }
    }

    onEntered: {
      if (root.bar) root.bar.showTooltip(root, strings.t("tooltip"))
    }
    onExited: {
      if (root.bar) root.bar.hideTooltip(root)
    }
  }
}
