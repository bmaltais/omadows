// One window of the switcher: its live picture (or, until there is one, its app's icon) above the app icon and title.
import QtQuick
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: tile

  property var entry: ({})
  property bool current: false
  property var toplevel: null     // the Hyprland toplevel, for the picture
  property bool capturing: false  // true while the card is up: nothing is captured before
  property string iconSource: ""
  property string badge: ""       // "Minimized", "Scratchpad" or ""
  readonly property real pictureWidth: width - 2 * Style.space(8)
  readonly property real pictureHeight: Math.round(pictureWidth * 9 / 16)
  readonly property alias pointer: mouse

  signal pointerMoved()
  signal picked()

  implicitWidth: 208
  implicitHeight: pictureHeight + Style.space(8) * 2 + Style.space(30)
  radius: 8
  color: current ? Commons.Util.alpha(Commons.Color.accent, 0.20)
                 : mouse.containsMouse ? Commons.Util.alpha(Commons.Color.foreground, 0.07) : "transparent"
  border.width: current ? 2 : 0
  border.color: Commons.Color.accent

  Rectangle {
    id: picture
    x: Style.space(8)
    y: Style.space(8)
    width: tile.pictureWidth
    height: tile.pictureHeight
    radius: 4
    clip: true
    color: Commons.Util.alpha(Commons.Color.foreground, 0.06)

    ScreencopyView {
      id: capture
      anchors.centerIn: parent
      constraintSize: Qt.size(picture.width, picture.height)
      // Live only until the first frame is in: a switcher shows what the windows looked like a moment ago.
      live: tile.capturing && !hasContent
      captureSource: tile.capturing && tile.toplevel ? tile.toplevel.wayland : null
    }

    // Until a frame is in (a window on a hidden workspace may give none), the app's icon, large.
    Image {
      anchors.centerIn: parent
      visible: !capture.hasContent
      width: Math.min(picture.height * 0.55, 64)
      height: width
      sourceSize: Qt.size(128, 128)
      source: tile.iconSource
      asynchronous: true
      fillMode: Image.PreserveAspectFit
    }

    // "Minimized" or "Scratchpad" over the corner of its picture.
    Rectangle {
      visible: tile.badge !== ""
      anchors { left: parent.left; bottom: parent.bottom; margins: 4 }
      radius: 4
      width: badgeText.implicitWidth + 10
      height: badgeText.implicitHeight + 4
      color: Commons.Util.alpha(Commons.Color.background, 0.85)
      Text {
        id: badgeText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: tile.badge
        color: Commons.Color.foreground
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  Row {
    anchors { left: parent.left; right: parent.right; top: picture.bottom; margins: Style.space(8) }
    anchors.topMargin: Style.space(8)
    spacing: Style.space(6)

    Image {
      anchors.verticalCenter: parent.verticalCenter
      width: 18
      height: 18
      sourceSize: Qt.size(36, 36)
      source: tile.iconSource
      asynchronous: true
      fillMode: Image.PreserveAspectFit
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - 18 - parent.spacing
      textFormat: Text.PlainText
      text: tile.entry.title || ""
      elide: Text.ElideRight
      maximumLineCount: 1
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.ArrowCursor
    // Only a real movement selects: a pointer resting where the card appears must not take the choice from Tab.
    onPositionChanged: tile.pointerMoved()
    onClicked: tile.picked()
  }
}
