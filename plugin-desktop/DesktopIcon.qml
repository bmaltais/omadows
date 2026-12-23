// One icon of the desktop: the picture, and its label under it (two lines at most, with a shadow so it reads on any
// wallpaper). A click selects, a double click opens, a right click asks for the icon's menu; while it is renamed the
// label is a text field. With the left button held and the pointer moved a few pixels (`dragEnabled`), it is a drag instead:
// the icon only reports where the pointer is (dragStarted, dragMoved, dragEnded) and the service draws the ghost and
// decides where the icon lands. A `ghost` is the copy that follows the pointer: the same drawing, semi-transparent, no mouse.
import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "DesktopModel.js" as Model

Item {
  id: icon
  opacity: ghost ? 0.6 : 1

  property var entry: ({})
  property string label: ""
  property bool selected: false
  property bool renaming: false
  property bool ghost: false          // the semi-transparent copy that follows the pointer while an icon is dragged
  property bool dragEnabled: false    // a press and a move with the left button drags (the service turns it off for auto arrange)
  readonly property int dragThreshold: 5   // pixels: a press that moves less is still a click
  property bool renameFailed: false   // the last name was refused: a red border and a hint under the editor
  property string failedHint: ""
  property string hint: ""            // a refused move: in place of the name, in red, until the service clears it
  property int resets: 0              // counts up when a refused rename starts the editor over
  onResetsChanged: beginEdit()
  property int iconSize: 48
  property var iconMap: ({})          // generic icon name -> file, found by the service in the icon theme
  readonly property alias pointer: mouse
  // A launcher's own name and icon, read from its .desktop file.
  readonly property var launcher: entry.kind === "launcher" ? Model.parseLauncher(launcherFile.text) : null
  readonly property string title: launcher && launcher.name !== "" ? launcher.name : label
  // A launcher's own icon (an absolute file, or a name Quickshell's theme has: the shell's app icons), then the generic ones for
  // what it is, from the icon theme the service searched. Nothing at all is better than Qt's magenta checkerboard.
  readonly property string iconSource: {
    var own = launcher && launcher.icon !== "" ? launcher.icon : ""
    if (own !== "") {
      var found = own.charAt(0) === "/" ? own : Quickshell.iconPath(own, true)
      if (found) return found
    }
    for (var i = 0; i < entry.icons.length; i++) {
      var path = iconMap[entry.icons[i]] || Quickshell.iconPath(entry.icons[i], true)
      if (path) return path
    }
    return ""
  }

  signal pressed(var mouse)
  signal released(bool dragged)       // the button came up; `dragged`: after a drag, which is not a click
  // The pointer is reported in the frame of the icon's parent (the icon area), live: if this icon's cell moves in the middle of a
  // drag the pointer's place stays right, which a delta from the press in the icon's own frame would not.
  signal dragStarted(real ax, real ay)   // where the pointer went down
  signal dragMoved(real ax, real ay)     // where it is now
  signal dragEnded(real ax, real ay)     // where it was released
  signal dragCancelled()
  signal opened()
  signal menuRequested(real x, real y)
  signal renamed(string name)
  signal renameCancelled()

  Commons.WatchedFile { id: launcherFile; path: icon.entry.kind === "launcher" ? icon.entry.path : "" }

  // The selection and hover plate, behind both the picture and the label.
  Rectangle {
    anchors.fill: parent
    anchors.margins: 2
    radius: 4
    color: icon.selected ? Commons.Util.alpha(Commons.Color.accent, 0.14)
         : mouse.containsMouse ? Commons.Util.alpha("#ffffff", 0.07) : "transparent"
    border.width: icon.selected ? 1 : 0
    border.color: Commons.Util.alpha(Commons.Color.accent, 0.40)
  }

  Image {
    id: picture
    anchors.horizontalCenter: parent.horizontalCenter
    y: Style.space(8)
    width: icon.iconSize
    height: icon.iconSize
    sourceSize: Qt.size(icon.iconSize * 2, icon.iconSize * 2)
    source: icon.iconSource
    asynchronous: true
    fillMode: Image.PreserveAspectFit
    smooth: true
  }

  Text {
    id: caption
    visible: !icon.renaming
    anchors { top: picture.bottom; topMargin: Style.space(4); horizontalCenter: parent.horizontalCenter }
    width: parent.width - Style.space(8)
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: icon.hint !== "" ? icon.hint : icon.title
    wrapMode: Text.Wrap
    maximumLineCount: 2
    elide: Text.ElideRight
    color: icon.hint !== "" ? "#ff6b6b" : "#ffffff"
    style: Text.Raised
    styleColor: "#d0000000"
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  // The name being typed. Enter keeps it, Escape or a click elsewhere gives it up.
  Rectangle {
    id: editor
    visible: icon.renaming
    anchors { top: picture.bottom; topMargin: Style.space(2); horizontalCenter: parent.horizontalCenter }
    width: parent.width - Style.space(4)
    height: field.implicitHeight + Style.space(6)
    radius: 4
    color: Commons.Color.popups.background
    border.width: 2
    border.color: icon.renameFailed ? "#e5484d" : Commons.Color.accent

    TextInput {
      id: field
      anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Style.space(4) }
      horizontalAlignment: TextInput.AlignHCenter
      clip: true
      color: Commons.Color.popups.text
      selectionColor: Commons.Color.accent
      selectedTextColor: Commons.Color.background
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      Keys.onReturnPressed: icon.renamed(field.text)
      Keys.onEnterPressed: icon.renamed(field.text)
      Keys.onEscapePressed: icon.renameCancelled()
      // The keyboard went elsewhere (a click on a window): the name typed so far is kept, as a file manager does.
      property bool hadFocus: false
      onActiveFocusChanged: {
        if (activeFocus) hadFocus = true
        else if (hadFocus && icon.renaming) icon.renamed(field.text)
      }
    }
  }

  Text {
    visible: icon.renaming && icon.renameFailed
    anchors { top: editor.bottom; topMargin: Style.space(2); horizontalCenter: parent.horizontalCenter }
    width: parent.width - Style.space(4)
    horizontalAlignment: Text.AlignHCenter
    textFormat: Text.PlainText
    text: icon.failedHint
    wrapMode: Text.Wrap
    maximumLineCount: 2
    elide: Text.ElideRight
    color: "#ff6b6b"
    style: Text.Raised
    styleColor: "#d0000000"
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  onRenamingChanged: beginEdit()
  // An icon made while its rename is already on (the list was rebuilt) starts its editor too.
  Component.onCompleted: beginEdit()
  function beginEdit() {
    if (!renaming) return
    field.text = entry.name || label
    field.hadFocus = false
    field.forceActiveFocus()
    // Everything but the extension is selected, as file managers do.
    var dot = field.text.lastIndexOf(".")
    field.select(0, entry.kind !== "dir" && dot > 0 ? dot : field.text.length)
  }

  // For a script that wants to point at the editor, and to read what is typed.
  function typed() { return field.text }

  MouseArea {
    id: mouse
    anchors.fill: parent
    enabled: !icon.ghost
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    property real downX: 0
    property real downY: 0
    property real lastAx: 0
    property real lastAy: 0
    property bool dragging: false
    property bool openPending: false   // a double click opens when the button comes up, and only if it was not a drag
    onPressed: function (event) {
      if (icon.renaming) return
      downX = event.x; downY = event.y; dragging = false
      icon.pressed(event)
    }
    onPositionChanged: function (event) {
      if (!pressed || !(pressedButtons & Qt.LeftButton) || !icon.dragEnabled || icon.renaming) return
      var dx = event.x - downX, dy = event.y - downY
      if (!dragging) {
        if (dx * dx + dy * dy < icon.dragThreshold * icon.dragThreshold) return
        dragging = true
        var origin = mouse.mapToItem(icon.parent, downX, downY)
        icon.dragStarted(origin.x, origin.y)
      }
      var at = mouse.mapToItem(icon.parent, event.x, event.y)
      lastAx = at.x; lastAy = at.y
      icon.dragMoved(at.x, at.y)
    }
    onReleased: function (event) {
      var wasDragging = dragging
      dragging = false
      if (wasDragging) icon.dragEnded(lastAx, lastAy)
      if (!icon.renaming) icon.released(wasDragging)
      if (openPending) { openPending = false; if (!wasDragging) icon.opened() }
    }
    onCanceled: {
      openPending = false
      if (dragging) { dragging = false; icon.dragCancelled() }
    }
    onClicked: function (event) {
      if (event.button === Qt.RightButton && !icon.renaming) icon.menuRequested(event.x, event.y)
    }
    onDoubleClicked: function (event) {
      if (event.button === Qt.LeftButton && !icon.renaming) openPending = true
    }
  }
}
