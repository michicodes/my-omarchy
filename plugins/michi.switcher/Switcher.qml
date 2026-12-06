import QtQuick
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// The switcher card: a row of live window previews, wrapping onto more rows
// when there are many windows.
Rectangle {
  id: card

  property var windows: []
  property int index: 0
  property string emptyText: ""
  property var iconFor: function(window) { return "" }
  property real maxWidth: 1600
  property real maxHeight: 900

  signal hovered(int index)
  signal chosen(int index)

  // Previews shrink as the window count grows, so a busy session still fits.
  readonly property int previewHeight: Style.space(windows.length <= 4 ? 260 : windows.length <= 8 ? 210 : 150)
  readonly property int previewMaxWidth: Math.round(previewHeight * 2.0)
  readonly property int previewMinWidth: Math.round(previewHeight * 0.7)
  readonly property int pad: Style.space(14)
  readonly property int gap: Style.space(10)

  implicitWidth: Math.min(maxWidth, (windows.length > 0 ? flow.usedWidth : empty.implicitWidth) + pad * 2)
  implicitHeight: Math.min(maxHeight, (windows.length > 0 ? flow.childrenRect.height : empty.implicitHeight) + pad * 2)
  width: implicitWidth
  height: implicitHeight

  radius: Style.space(20)
  color: Commons.Util.alpha(Commons.Color.background, 0.94)
  border.width: 1
  border.color: Commons.Util.alpha(Commons.Color.foreground, 0.12)

  // Swallow clicks on the card so they don't reach the close-on-click scrim.
  MouseArea { anchors.fill: parent }

  Text {
    id: empty
    visible: card.windows.length === 0
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: card.emptyText
    color: Commons.Color.foreground
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    padding: Style.space(18)
  }

  Flow {
    id: flow
    x: card.pad
    y: card.pad
    width: card.maxWidth - card.pad * 2
    spacing: card.gap

    // Flow takes the full width; the width actually used lets the card hug
    // a single short row.
    readonly property real usedWidth: {
      var used = 0
      for (var i = 0; i < repeater.count; i++) {
        var item = repeater.itemAt(i)
        if (item) used = Math.max(used, item.x + item.width)
      }
      return used
    }

    Repeater {
      id: repeater
      model: card.windows

      Item {
        id: tile
        required property var modelData
        required property int index
        readonly property bool selected: tile.index === card.index

        width: frame.width
        height: frame.height + label.height + Style.space(6)

        Rectangle {
          id: frame
          width: Math.max(card.previewMinWidth, preview.width) + Style.space(10)
          height: card.previewHeight + Style.space(10)
          radius: Style.space(14)
          color: tile.selected ? Commons.Util.alpha(Commons.Color.accent, 0.16) : Commons.Util.alpha(Commons.Color.foreground, hover.containsMouse ? 0.08 : 0.04)
          border.width: tile.selected ? Style.space(2) : 0
          border.color: Commons.Color.accent

          ScreencopyView {
            id: preview
            anchors.centerIn: parent
            captureSource: tile.modelData.wayland
            live: true
            paintCursor: false
            // Fit the window's own shape into the preview box.
            readonly property real aspect: sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.4
            readonly property real fitWidth: Math.min(card.previewMaxWidth, card.previewHeight * aspect)
            width: fitWidth
            height: fitWidth / aspect
            visible: hasContent
            layer.enabled: true
            layer.smooth: true
          }

          // The app icon sits on the preview's corner, or alone in the middle
          // while there is no picture (minimized, or not captured yet).
          Image {
            id: icon
            readonly property bool alone: !preview.hasContent
            source: card.iconFor(tile.modelData)
            sourceSize: Qt.size(size, size)
            readonly property int size: alone ? Style.space(64) : Style.space(40)
            width: size
            height: size
            smooth: true
            asynchronous: true
            anchors.centerIn: alone ? parent : undefined
            x: alone ? 0 : frame.width - width - Style.space(10)
            y: alone ? 0 : frame.height - height - Style.space(10)
          }

          MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: card.hovered(tile.index)
            onClicked: card.chosen(tile.index)
          }
        }

        Text {
          id: label
          anchors.top: frame.bottom
          anchors.topMargin: Style.space(6)
          width: frame.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          elide: Text.ElideRight
          text: tile.modelData.title
          color: tile.selected ? Commons.Color.foreground : Commons.Util.alpha(Commons.Color.foreground, 0.6)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
