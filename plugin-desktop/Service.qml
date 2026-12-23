// Desktop icons and a right-click desktop menu, Windows 11 style. A layer-shell surface on the Bottom layer (above the
// wallpaper, below every window) over the leftmost monitor draws Files, Trash and the files of the desktop folder as a grid;
// the menus are drawn on a second surface on the Overlay layer so that they can lie over windows. Neither takes the
// keyboard, except while an icon is being renamed. What is decided (the folder, the grid, the menus, every command's argv)
// lives in DesktopModel.js, which has no Quickshell in it and is tested under Node. See README.md "Desktop icons".
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "DesktopModel.js" as Model

Item {
  id: root

  property var shell: null

  readonly property string pluginId: "io.github.bmaltais.omadows-desktop"
  readonly property string home: Quickshell.env("HOME")
  readonly property string trashPath: Model.trashDir(home, Quickshell.env("XDG_DATA_HOME"))
  readonly property int iconSize: Style.space(48)
  readonly property int cellWidth: Style.space(88)
  readonly property int cellHeight: Style.space(100)
  readonly property int margin: Style.space(8)

  property string desktopDir: ""            // "" until xdg-user-dir has answered
  property var files: []                    // the entries of the desktop folder, sorted
  property bool trashFull: false
  property var selected: []                 // the paths of the selected icons
  property string renamingPath: ""
  property bool grabbing: false             // the first moments of a rename (see the keyboard focus below)
  property string pendingRename: ""         // a folder just made: renamed as soon as it is listed
  property var reserved: ({ left: 0, top: 0, right: 0, bottom: 0 })   // room taken by bars on this monitor

  property bool menuOpen: false
  property real menuX: 0
  property real menuY: 0
  property var menuItems: []
  property var menuEntries: []              // the selected entries an icon menu acts on; none for the desktop's
  property int branchIndex: -1
  property real branchY: 0

  property var iconMap: ({})                // generic icon name -> file, found in the icon theme (see "the icons" below)

  readonly property var items: Model.builtins(home, trashPath, trashFull).concat(files)
  readonly property int screenIndex: {
    var list = []
    for (var i = 0; i < Quickshell.screens.length; i++) list.push({ name: Quickshell.screens[i].name, x: Quickshell.screens[i].x, y: Quickshell.screens[i].y })
    return Model.primaryScreen(list)
  }
  readonly property var screenInfo: screenIndex >= 0 ? Quickshell.screens[screenIndex] : null
  readonly property var positions: Model.layout(items.length, { width: area.width, height: area.height }, { width: cellWidth, height: cellHeight }, margin)

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ data

  Process {
    id: dirQuery
    command: ["xdg-user-dir", "DESKTOP"]
    running: true
    stdout: StdioCollector { onStreamFinished: root.desktopDir = Model.resolveDesktopDir(text, root.home) }
    onExited: function (code) { if (code !== 0 && root.desktopDir === "") root.desktopDir = Model.resolveDesktopDir("", root.home) }
  }

  property string watchedFolder: desktopDir !== "" ? Commons.Util.fileUrl(desktopDir) : ""

  FolderListModel {
    id: folderList
    folder: root.watchedFolder
    showDirs: true
    showFiles: true
    showHidden: false
    showDotAndDotDot: false
    sortField: FolderListModel.Name
    onCountChanged: rebuildTimer.restart()
    onStatusChanged: rebuildTimer.restart()
    onFolderChanged: rebuildTimer.restart()
  }
  Connections {
    target: folderList
    function onModelReset() { rebuildTimer.restart() }
    function onRowsInserted() { rebuildTimer.restart() }
    function onRowsRemoved() { rebuildTimer.restart() }
    function onDataChanged() { rebuildTimer.restart() }
  }
  Timer { id: rebuildTimer; interval: 60; onTriggered: root.rebuild() }

  // Only whether it holds anything: that is what the Trash icon shows.
  FolderListModel {
    id: trashList
    folder: Commons.Util.fileUrl(root.trashPath)
    showDirs: true
    showFiles: true
    showHidden: true
    showDotAndDotDot: false
    onCountChanged: root.trashFull = count > 0
  }

  function rebuild() {
    var list = []
    for (var i = 0; i < folderList.count; i++) {
      list.push(Model.entryFor({
        name: folderList.get(i, "fileName"), path: folderList.get(i, "filePath"), isDir: folderList.get(i, "fileIsDir"),
      }))
    }
    root.files = Model.sortEntries(list)
    // Icons that went away leave the selection.
    root.selected = root.selected.filter(function (p) { return root.entryFor(p) !== null })
    if (root.pendingRename !== "" && root.entryFor(root.pendingRename) !== null) {
      root.selected = [root.pendingRename]
      root.renamingPath = root.pendingRename
      root.pendingRename = ""
    }
  }

  // ------------------------------------------------------------ the icons

  // The desktop's icon theme from GNOME's setting, then the files by name in that theme, Adwaita and hicolor.
  property var iconDirs: []
  Process {
    id: themeQuery
    command: ["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"]
    stdout: StdioCollector { onStreamFinished: root.findIcons(Model.themeFromGsettings(text)) }
    onExited: function (code) { if (code !== 0) root.findIcons("") }
  }
  function findIcons(theme) {
    if (iconFinder.running) return
    var dataHome = Quickshell.env("XDG_DATA_HOME") || (root.home + "/.local/share")
    var bases = [root.home + "/.icons", dataHome + "/icons"]
    var data = (Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share").split(":")
    for (var i = 0; i < data.length; i++) if (data[i] !== "") bases.push(data[i] + "/icons")
    root.iconDirs = Model.iconDirs(Model.iconThemes(theme), bases)
    iconFinder.command = Model.findArgv(root.iconDirs, Model.wantedIcons())
    iconFinder.running = true
  }
  Process {
    id: iconFinder
    stdout: StdioCollector { onStreamFinished: root.iconMap = Model.pickIcons(text, root.iconDirs) }
  }
  function loadIcons() { if (!themeQuery.running) themeQuery.running = true }

  // Everything is read again: the folder, the trash, and the room the bars take.
  function refresh() {
    root.watchedFolder = ""
    Qt.callLater(function () { root.watchedFolder = Qt.binding(function () { return root.desktopDir !== "" ? Commons.Util.fileUrl(root.desktopDir) : "" }); root.reloadReserved(); root.loadIcons() })
    var t = trashList.folder
    trashList.folder = ""
    Qt.callLater(function () { trashList.folder = t })
  }

  // The bars' room, from Hyprland: layer-shell margins are not visible to a plugin, and the icons must not hide under a bar.
  function reloadReserved() { if (!monitors.running) monitors.running = true }
  Process {
    id: monitors
    command: ["hyprctl", "-j", "monitors"]
    stdout: StdioCollector {
      onStreamFinished: {
        var list = []
        try { list = JSON.parse(text) } catch (error) { console.warn("omadows-desktop: could not read the monitors: " + error) }
        var name = root.screenInfo ? root.screenInfo.name : ""
        for (var i = 0; i < list.length; i++)
          if (list[i].name === name) root.reserved = Model.reservedOf(list[i])
      }
    }
  }
  onScreenInfoChanged: reloadReserved()
  Component.onCompleted: { reloadReserved(); loadIcons() }
  Connections {
    target: Hyprland
    // A bar appearing or going away: its layer opens or closes.
    function onRawEvent(event) { if (event.name === "openlayer" || event.name === "closelayer") reservedTimer.restart() }
  }
  Timer { id: reservedTimer; interval: 400; onTriggered: root.reloadReserved() }

  // ------------------------------------------------------------ commands

  // One job at a time, each with what to do when it ends: the file changes (a folder, a rename, a trash) are ordered.
  property var jobs: []
  function run(argv, then) {
    if (!argv) return
    root.jobs = root.jobs.concat([{ argv: argv, then: then || null }])
    root.pump()
  }
  function pump() {
    if (worker.running || root.jobs.length === 0) return
    worker.job = root.jobs[0]
    root.jobs = root.jobs.slice(1)
    worker.command = worker.job.argv
    worker.running = true
  }
  Process {
    id: worker
    property var job: null
    onExited: function (code) {
      var then = job ? job.then : null
      if (code !== 0 && job) console.warn("omadows-desktop: " + job.argv[0] + " " + (job.argv[1] || "") + " failed (" + code + ")")
      job = null
      if (then) then(code)
      root.pump()
    }
  }

  function context(extra) {
    var c = { home: root.home, desktopDir: root.desktopDir, trashDir: root.trashPath, terminalDir: root.desktopDir, entries: root.menuEntries }
    for (var key in extra) c[key] = extra[key]
    return c
  }

  function entryFor(path) {
    for (var i = 0; i < root.items.length; i++) if (root.items[i].path === path) return root.items[i]
    return null
  }
  function entriesOf(paths) {
    var out = []
    for (var i = 0; i < paths.length; i++) { var e = root.entryFor(paths[i]); if (e) out.push(e) }
    return out
  }

  function open(entry) {
    var argv = Model.argvFor("open", root.context({ entries: [entry] }))
    if (argv) Quickshell.execDetached(argv)
  }

  function newFolder() {
    var attempt = function (tries) {
      var names = root.files.map(function (e) { return e.name })
      var name = Model.uniqueName(names, strings.t("name.new-folder"))
      var path = root.desktopDir + "/" + name
      root.run(Model.argvFor("mkdir-desktop", root.context()), function () {
        root.run(Model.argvFor("mkdir", root.context({ path: path })), function (code) {
          if (code === 0) {
            root.pendingRename = path
            // A desktop folder that did not exist is watched only from now on.
            if (root.files.length === 0) root.refresh()
          } else if (tries > 0) {
            root.refresh()
            Qt.callLater(function () { attempt(tries - 1) })
          }
        })
      })
    }
    attempt(1)
  }

  function commitRename(entry, text) {
    root.renamingPath = ""
    if (!entry || text === entry.name) return
    root.run(Model.argvFor("rename", root.context({ entries: [entry], name: text })), function (code) { if (code === 0) root.selected = [root.desktopDir + "/" + text] })
  }
  function cancelRename() { root.renamingPath = "" }
  onRenamingPathChanged: { grabbing = renamingPath !== ""; if (grabbing) grabTimer.restart() }
  Timer { id: grabTimer; interval: 300; onTriggered: root.grabbing = false }
  // A click elsewhere keeps the name that was typed, as a file manager does.
  function finishRename() {
    var path = root.renamingPath
    if (path === "") return
    for (var i = 0; i < iconRepeater.count; i++) {
      var icon = iconRepeater.itemAt(i)
      if (icon && icon.entry.path === path) { root.commitRename(icon.entry, icon.typed()); return }
    }
    root.renamingPath = ""
  }

  // A menu item chosen.
  function act(id) {
    var entries = root.menuEntries
    root.closeMenu()
    switch (id) {
      case "refresh": root.refresh(); break
      case "new-folder": root.newFolder(); break
      case "terminal": case "personalize": { var argv = Model.argvFor(id, root.context({ entries: [] })); if (argv) Quickshell.execDetached(argv); break }
      case "open": for (var i = 0; i < entries.length; i++) root.open(entries[i]); break
      case "rename": if (entries.length === 1) root.renamingPath = entries[0].path; break
      case "delete": root.run(Model.argvFor("delete", root.context({ entries: entries })), function () { root.selected = [] }); break
    }
  }

  // ------------------------------------------------------------ menus

  function openMenu(x, y, items, entries) {
    root.menuX = x
    root.menuY = y
    root.menuItems = items
    root.menuEntries = entries
    root.branchIndex = -1
    root.menuOpen = true
  }
  function closeMenu() { root.menuOpen = false; root.branchIndex = -1 }

  IpcHandler {
    target: root.pluginId
    function refresh(): void { root.refresh() }
    // What is drawn, and where (pixels of the monitor), for a script that wants to point at an icon or a menu row.
    function state(): string {
      var icons = []
      for (var i = 0; i < iconRepeater.count; i++) {
        var item = iconRepeater.itemAt(i)
        if (!item) continue
        var p = item.mapToItem(null, 0, 0)
        icons.push({ label: item.title, icon: item.iconSource, kind: item.entry.kind, path: item.entry.path, x: Math.round(p.x), y: Math.round(p.y), width: Math.round(item.width), height: Math.round(item.height), selected: item.selected, renaming: item.renaming })
      }
      var menu = null
      if (root.menuOpen) {
        var rows = []
        for (var r = 0; r < root.menuItems.length; r++)
          if (!root.menuItems[r].separator) rows.push({ id: root.menuItems[r].id || "", key: root.menuItems[r].key, x: Math.round(mainMenu.x), y: Math.round(mainMenu.y + mainMenu.rowTop(r)), width: Math.round(mainMenu.width), height: Math.round(mainMenu.rowHeight) })
        var subs = []
        if (subMenu.visible)
          for (var s = 0; s < root.menuItems[root.branchIndex].children.length; s++)
            subs.push({ id: root.menuItems[root.branchIndex].children[s].id, x: Math.round(subMenu.x), y: Math.round(subMenu.y + subMenu.rowTop(s)), width: Math.round(subMenu.width), height: Math.round(subMenu.rowHeight) })
        menu = { x: Math.round(mainMenu.x), y: Math.round(mainMenu.y), width: Math.round(mainMenu.width), height: Math.round(mainMenu.height), rows: rows, submenu: subs }
      }
      return JSON.stringify({
        desktopDir: root.desktopDir, screen: root.screenInfo ? root.screenInfo.name : "", window: { width: desk.width, height: desk.height },
        reserved: root.reserved, selected: root.selected, renaming: root.renamingPath, icons: icons, menu: menu,
      })
    }
  }

  // ------------------------------------------------------------ the icons: Bottom layer

  PanelWindow {
    id: desk
    visible: root.screenInfo !== null && root.desktopDir !== ""
    screen: root.screenInfo
    color: "transparent"
    WlrLayershell.namespace: "omadows-desktop"
    // Above the wallpaper, below every window: a window always covers an icon, and a click on a window never reaches this.
    WlrLayershell.layer: WlrLayer.Bottom
    // The keyboard is taken only while a name is being typed: for a moment exclusively, so that it arrives without a click, then
    // on demand, so that a click on a window takes it back at once.
    WlrLayershell.keyboardFocus: root.renamingPath === "" ? WlrKeyboardFocus.None : root.grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // The empty desktop: a click clears the selection, a drag draws a band that selects what it touches, a right click
    // opens the desktop's menu, a double click is what Omarchy's own background does with one (it opens the wallpaper picker;
    // this surface lies over the background's, so it passes that on).
    MouseArea {
      id: backdrop
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      property bool banding: false
      property point origin: Qt.point(0, 0)
      onPressed: function (event) {
        root.finishRename()
        root.selected = []
        if (event.button !== Qt.LeftButton) return
        origin = backdrop.mapToItem(area, event.x, event.y)
        band.x = origin.x; band.y = origin.y; band.width = 0; band.height = 0
        banding = true
      }
      onPositionChanged: function (event) {
        if (!banding) return
        var p = backdrop.mapToItem(area, event.x, event.y)
        band.x = Math.min(origin.x, p.x); band.y = Math.min(origin.y, p.y)
        band.width = Math.abs(p.x - origin.x); band.height = Math.abs(p.y - origin.y)
        var found = Model.hits(root.positions, { width: root.cellWidth, height: root.cellHeight }, { x: band.x, y: band.y, width: band.width, height: band.height })
        root.selected = found.map(function (i) { return root.items[i].path })
      }
      onReleased: banding = false
      onClicked: function (event) {
        if (event.button === Qt.RightButton) root.openMenu(event.x, event.y, Model.desktopMenu(), [])
      }
      onDoubleClicked: function (event) {
        if (event.button !== Qt.LeftButton) return
        var argv = Model.argvFor("wallpaper", root.context())
        if (argv) Quickshell.execDetached(argv)
      }
    }

    // The room left by the bars.
    Item {
      id: area
      x: root.reserved.left
      y: root.reserved.top
      width: desk.width - root.reserved.left - root.reserved.right
      height: desk.height - root.reserved.top - root.reserved.bottom

      Rectangle {
        id: band
        z: 2
        visible: backdrop.banding && (width > 2 || height > 2)
        color: Commons.Util.alpha(Commons.Color.accent, 0.20)
        border.width: 1
        border.color: Commons.Util.alpha(Commons.Color.accent, 0.8)
      }

      Repeater {
        id: iconRepeater
        model: root.items
        delegate: DesktopIcon {
          required property var modelData
          required property int index
          readonly property var place: root.positions[index] || { x: 0, y: 0 }
          x: place.x
          y: place.y
          width: root.cellWidth
          height: root.cellHeight
          iconSize: root.iconSize
          iconMap: root.iconMap
          entry: modelData
          label: modelData.key ? strings.t(modelData.key) : modelData.label
          selected: root.selected.indexOf(modelData.path) >= 0
          renaming: root.renamingPath === modelData.path
          onPressed: function (event) {
            root.finishRename()
            root.selected = event.button === Qt.RightButton ? Model.menuSelection(root.selected, modelData.path)
                                                            : Model.clickSelection(root.selected, modelData.path, (event.modifiers & Qt.ControlModifier) !== 0)
          }
          onOpened: root.open(modelData)
          onMenuRequested: function (x, y) {
            var at = mapToItem(null, x, y)
            var entries = root.entriesOf(root.selected)
            root.openMenu(at.x, at.y, Model.iconMenu(entries), entries)
          }
          onRenamed: function (name) { root.commitRename(modelData, name) }
          onRenameCancelled: root.cancelRename()
        }
      }
    }
  }

  // ------------------------------------------------------------ the menus: Overlay layer, so they lie over windows

  PanelWindow {
    id: menuWindow
    visible: root.menuOpen && root.screenInfo !== null
    screen: root.screenInfo
    color: "transparent"
    WlrLayershell.namespace: "omadows-desktop-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // A click anywhere outside the menu puts it away.
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      onPressed: root.closeMenu()
    }

    ContextMenu {
      id: mainMenu
      strings: strings
      items: root.menuItems
      activeBranch: root.branchIndex
      x: Math.max(4, Math.min(root.menuX, menuWindow.width - width - 4))
      y: Math.max(4, Math.min(root.menuY, menuWindow.height - height - 4))
      onPicked: function (id) { root.act(id) }
      onBranch: function (index, y) { root.branchIndex = index; root.branchY = y }
    }

    ContextMenu {
      id: subMenu
      strings: strings
      menuWidth: Style.space(160)
      visible: root.branchIndex >= 0 && root.branchIndex < root.menuItems.length && !!root.menuItems[root.branchIndex].children
      items: visible ? root.menuItems[root.branchIndex].children : []
      // To the right of the menu, level with its row; to the left when there is no room.
      x: mainMenu.x + mainMenu.width + width + 4 <= menuWindow.width ? mainMenu.x + mainMenu.width - 2 : mainMenu.x - width + 2
      y: Math.max(4, Math.min(mainMenu.y + root.branchY - mainMenu.inset, menuWindow.height - height - 4))
      onPicked: function (id) { root.act(id) }
    }
  }
}
