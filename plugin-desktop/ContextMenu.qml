// A Windows 11-style menu: a rounded card with a hairline edge, rows inset by a few pixels that light up under the pointer,
// thin separators, and a chevron on a row that opens a submenu. It only draws and reports: `items` come from DesktopModel.js
// ({ id, key } rows, { separator }, or { key, children }), `strings` turns a key into a word, and a click on a row says
// `picked(id)` (a row with a `checked` is a switch, and is drawn with a tick when it is on; the text of every row then makes room
// for the tick); a row with children says `branch(index, y)` instead (y is its top, in the card's own coordinates).
import QtQuick
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: card

  property var items: []
  property var strings: null
  property int activeBranch: -1            // the row whose submenu is open
  readonly property int rowHeight: Style.space(32)
  readonly property int separatorHeight: Style.space(9)
  readonly property int inset: Style.space(4)
  property int menuWidth: Style.space(220)
  readonly property bool hasChecks: items.some(function (item) { return item.checked !== undefined })
  readonly property real contentHeight: {
    var h = 2 * inset
    for (var i = 0; i < items.length; i++) h += items[i].separator ? separatorHeight : rowHeight
    return h
  }

  signal picked(string id)
  signal branch(int index, real y)

  width: menuWidth
  height: contentHeight
  radius: 8
  color: Commons.Util.alpha(Commons.Color.popups.background, 0.97)
  border.width: 1
  border.color: Commons.Util.alpha(Commons.Color.foreground, 0.16)

  // Where row `index` starts, for a script that wants to click it (and for the submenu to line up with it).
  function rowTop(index) {
    var y = inset
    for (var i = 0; i < index; i++) y += items[i].separator ? separatorHeight : rowHeight
    return y
  }

  Column {
    anchors { fill: parent; margins: card.inset }

    Repeater {
      model: card.items

      delegate: Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool isBranch: !!modelData.children
        width: parent.width
        height: modelData.separator ? card.separatorHeight : card.rowHeight

        Rectangle {
          visible: !!row.modelData.separator
          anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Style.space(8); rightMargin: Style.space(8) }
          height: 1
          color: Commons.Util.alpha(Commons.Color.foreground, 0.14)
        }

        Rectangle {
          visible: !row.modelData.separator
          anchors.fill: parent
          radius: 4
          color: mouse.containsMouse || card.activeBranch === row.index ? Commons.Util.alpha(Commons.Color.foreground, 0.09) : "transparent"

          Text {
            visible: row.modelData.checked === true
            anchors { left: parent.left; leftMargin: Style.space(10); verticalCenter: parent.verticalCenter }
            textFormat: Text.PlainText
            text: "✓"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Text {
            anchors { left: parent.left; leftMargin: Style.space(card.hasChecks ? 32 : 12); right: chevron.left; verticalCenter: parent.verticalCenter }
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: card.strings && row.modelData.key ? card.strings.t(row.modelData.key) : ""
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          Text {
            id: chevron
            visible: row.isBranch
            anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            width: visible ? implicitWidth : 0
            textFormat: Text.PlainText
            text: Commons.I18n.rightToLeft ? "‹" : "›"
            color: Commons.Util.alpha(Commons.Color.popups.text, 0.7)
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            // A hover over a row with a submenu opens it, over any other row closes it.
            onContainsMouseChanged: if (containsMouse && !row.modelData.separator) card.branch(row.isBranch ? row.index : -1, card.rowTop(row.index))
            onClicked: { if (row.isBranch) card.branch(row.index, card.rowTop(row.index)); else card.picked(row.modelData.id) }
          }
        }
      }
    }
  }
}
