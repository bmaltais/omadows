// Desktop icons and a right-click desktop menu, Windows 11 style. A layer-shell surface on the Bottom layer (above the
// wallpaper, below every window) over the leftmost monitor draws Files, Trash and the files of the desktop folder as a grid;
// the menus are drawn on a second surface on the Overlay layer so that they can lie over windows. Neither takes the
// keyboard, except while an icon is being renamed or dragged (Escape cancels a drag). Icons are dragged to a cell of the grid and
// stay there (a file of the user's state folder, not the desktop folder, one layout per screen size), unless "Auto arrange icons"
// is on; dropped on a folder of the desktop they move into it, dropped on the Trash they are trashed. What is decided (the folder, the grid, the menus, every command's argv)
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
  property bool desktopExists: false        // the folder is there (Qt's folder models show the working directory for a missing one)
  property bool trashExists: false
  property var rawFiles: []                 // what the folder model lists: {name, path, isDir}
  property var executables: ({})            // the executable .desktop files of the desktop folder: path -> true
  property var files: []                    // the entries of the desktop folder, sorted
  property var items: []                    // Files, Trash, then the files: what is drawn (not changed while a name is being typed)
  property bool trashFull: false
  property string renameFailedPath: ""      // the icon whose rename was refused, for a red hint in its editor
  property bool deskShown: true
  property int deskLayer: WlrLayer.Bottom
  property bool remapPending: false
  property var selected: []                 // the paths of the selected icons
  property string renamingPath: ""
  property bool grabbing: false             // the first moments of a rename (see the keyboard focus below)
  property string pendingRename: ""         // a folder just made: renamed as soon as it is listed
  property var reserved: ({ left: 0, top: 0, right: 0, bottom: 0 })   // room taken by bars on this monitor

  // Where the icons sit (see Model.arrange): remembered per entry in the state file, which is read once at the start.
  property bool stateLoaded: false
  property var layouts: ({})                // screen size ("1920x1080") -> entry key -> [col, row]: what the state file says (never trimmed by a smaller screen)
  property var legacyCells: null            // a version 1 file's one memory, until it is filed under the size in use (see adoptLegacy)
  property bool autoArrange: false          // on: the automatic layout and no dragging; the memory is kept for when it goes off
  property var pressRelease: null           // the selection a click settles on when the button comes up (a press on a selected icon); else null
  property bool dragging: false
  property var ghosts: []                   // the icons being dragged: { entry, label, x, y } at the start
  property real dragDx: 0
  property real dragDy: 0
  property real dragOriginX: 0              // where the pointer went down, in the icon area
  property real dragOriginY: 0
  property var hints: ({})                  // icon path -> why its move was refused, shown in place of its name for a moment

  property bool menuOpen: false
  property real menuX: 0
  property real menuY: 0
  property var menuItems: []
  property var menuEntries: []              // the selected entries an icon menu acts on; none for the desktop's
  property int branchIndex: -1
  property real branchY: 0

  property var iconMap: ({})                // generic icon name -> file, found in the icon theme (see "the icons" below)

  readonly property int screenIndex: {
    var list = []
    for (var i = 0; i < Quickshell.screens.length; i++) list.push({ name: Quickshell.screens[i].name, x: Quickshell.screens[i].x, y: Quickshell.screens[i].y })
    return Model.primaryScreen(list)
  }
  readonly property var screenInfo: screenIndex >= 0 ? Quickshell.screens[screenIndex] : null
  readonly property var cellSize: ({ width: cellWidth, height: cellHeight })
  // One layout per screen size: a monitor or a resolution keeps its own places, and going back restores them. A size never seen
  // has nothing remembered, so it starts from the automatic layout.
  readonly property string sizeKey: screenInfo ? Model.sizeKey(screenInfo.width, screenInfo.height) : ""
  readonly property var stored: Model.layoutOf(layouts, sizeKey)
  readonly property string statePath: Model.stateFilePath(home, Quickshell.env("XDG_STATE_HOME"))
  readonly property var grid: Model.gridFor({ width: area.width, height: area.height }, cellSize, margin)
  readonly property var keys: items.map(Model.entryKey)
  readonly property var cells: Model.arrange(keys, stored, autoArrange, grid)
  readonly property var positions: Model.placeCells(cells, cellSize, margin)
  // What a drop would do now, while an icon is dragged: the folder or Trash it is over, or the cell each icon would take.
  readonly property var dragPlan: dragging ? planFor(dragDx, dragDy) : null

  Translations { id: words; directory: Qt.resolvedUrl("i18n") }

  // ------------------------------------------------------------ where the icons sit

  // Read once. A file that is missing, unreadable or not what we wrote counts as none (Model.parseState); the next write replaces it.
  // Written with a temporary file and a rename (FileView's atomicWrites), after the folder is made, and only after it was read, so
  // that a drop can never put defaults over a file that was not read yet.
  FileView {
    id: stateFile
    path: root.statePath
    atomicWrites: true
    printErrors: false
    onLoaded: {
      var state = Model.parseState(text())
      root.layouts = state.layouts
      root.legacyCells = state.legacy
      root.autoArrange = state.autoArrange
      root.adoptLegacy()
      root.stateLoaded = true
    }
    onLoadFailed: root.stateLoaded = true
    onSaveFailed: console.warn("omadows-desktop: could not write " + root.statePath)
  }

  // What is gone from the desktop is forgotten here, but only while the folder is really listed (a missing or still loading
  // folder shows nothing, and that must not wipe the memory).
  function saveState() {
    if (!root.stateLoaded) return
    if (root.desktopExists && folderList.status === FolderListModel.Ready) root.layouts = Model.pruneLayouts(root.layouts, root.keys)
    var text = Model.serializeState(root.autoArrange, root.layouts)
    root.run(["mkdir", "-p", "--", Model.parentOf(root.statePath)], function (code) { if (code === 0) stateFile.setText(text) })
  }

  // The memory of the size in use is replaced (nothing to remember it under without a size).
  function setStored(next) { root.layouts = Model.withLayout(root.layouts, root.sizeKey, next) }

  // A version 1 file kept one memory for any screen: it becomes the one of the size in use, as soon as there is one. (The file is
  // written as version 2 at the next change; until then it is read the same way.)
  function adoptLegacy() {
    if (root.legacyCells === null || root.sizeKey === "") return
    root.layouts = Model.withLayout(root.layouts, root.sizeKey, root.legacyCells)
    root.legacyCells = null
  }
  onSizeKeyChanged: { adoptLegacy(); cancelDrag() }

  function indexOfPath(path) {
    for (var i = 0; i < root.items.length; i++) if (root.items[i].path === path) return i
    return -1
  }

  // A drag of the icon at `path` (the pointer went down at (ox, oy) in the icon area): the whole selection when it is part of it,
  // but only the icons that can be seen (an icon of the overflow, past the screen, may still be selected: it is not dragged). The
  // icons stay where they are, dimmed, and a copy of each follows the pointer. The keyboard is taken for the drag (see `desk`), so
  // so that Escape reaches it, and given back whenever `dragging` goes off, however it does.
  function beginDrag(path, ox, oy) {
    var paths = root.selected.indexOf(path) >= 0 ? root.selected : [path]
    root.ghosts = paths.map(function (p) {
      var i = root.indexOfPath(p)
      return i < 0 || !Model.inGrid(root.cells[i].col, root.cells[i].row, root.grid) ? null : { entry: root.items[i], x: root.positions[i].x, y: root.positions[i].y }
    }).filter(function (g) { return g !== null })
    root.dragOriginX = ox
    root.dragOriginY = oy
    root.dragDx = 0
    root.dragDy = 0
    root.dragging = true
    escapeKey.forceActiveFocus()
  }

  // What dropping after a move of (dx, dy) pixels would do: the pointer's cell decides whether it is a folder, the Trash or a place.
  // The pointer is the live one, in the icon area (not rebuilt from where the drag began), and a cell outside the grid takes nothing.
  function planFor(dx, dy) {
    var moved = root.ghosts.map(function (g) { return g.entry })
    var pointer = Model.cellAt({ x: root.dragOriginX + dx, y: root.dragOriginY + dy }, root.cellSize, root.margin)
    return Model.planDrop(root.items, root.keys, root.cells, moved, pointer, Model.dropDelta(dx, dy, root.cellSize), root.grid)
  }

  function endDrag(ax, ay) {
    if (!root.dragging) return      // cancelled (Escape): the rest of the gesture does nothing
    var dx = ax - root.dragOriginX, dy = ay - root.dragOriginY
    var plan = root.planFor(dx, dy)
    var moved = root.ghosts.map(function (g) { return Model.entryKey(g.entry) })
    root.stopDrag()
    switch (plan.action.kind) {
      case "place": {
        var next = Model.drop(root.stored, root.keys, root.cells, moved, Model.dropDelta(dx, dy, root.cellSize), root.grid)
        if (next === null) return
        root.setStored(next)
        root.saveState()
        break
      }
      case "into": root.moveInto(plan.action.items, plan.action.target); break
      case "trash": root.trashEntries(plan.action.items); break
    }
  }
  // Everything is put back: the icons were never moved, only copies were.
  function cancelDrag() {
    if (!root.dragging) return
    root.stopDrag()
  }
  // The one place a drag ends: `dragging` goes off (which gives the keyboard back: the binding on `desk`) and the item that took the
  // focus for Escape lets it go, so no path can leave the desktop holding the keyboard.
  function stopDrag() {
    root.dragging = false
    root.ghosts = []
    escapeKey.focus = false
  }

  // Dragged icons dropped on a folder are moved into it, one at a time: first the disk (a folder on another one is refused: mv would
  // copy and delete, with no progress and a half-done state on a failure), then a name that is taken is told from any other failure
  // (it is never replaced or merged: mv itself refuses too), then the move. A refused one stays where it is and says why under its
  // name for a moment. The memory of the moved ones is dropped (they are not on the desktop any more).
  function moveInto(entries, target) {
    var moved = []
    var left = entries.length
    var settle = function () {
      if (--left > 0) return
      if (moved.length > 0) {
        root.layouts = Model.forgetKeys(root.layouts, moved.map(Model.entryKey))
        root.saveState()
      }
    }
    entries.forEach(function (entry) {
      var device = Model.argvFor("move-device", root.context({ entries: [entry], target: target }))
      var free = Model.argvFor("move-free", root.context({ entries: [entry], target: target }))
      var move = Model.argvFor("move", root.context({ entries: [entry], target: target }))
      if (!device || !free || !move) { root.showHint(entry.path, "move.failed"); settle(); return }
      root.run(device, function (code, out) {
        var verdict = code === 0 ? Model.deviceVerdict(out) : "unknown"
        if (verdict !== "same") { root.showHint(entry.path, verdict === "different" ? "move.disk" : "move.failed"); settle(); return }
        root.run(free, function (code1) {
          if (code1 !== 0) { root.showHint(entry.path, "move.exists"); settle(); return }
          root.run(move, function (code2) {
            if (code2 === 0) moved.push(entry)
            else root.showHint(entry.path, "move.failed")
            settle()
          })
        }, true)
      }, true, true)
    })
  }

  // Dropped on the Trash: trashed as Delete does, one at a time so that a refusal is told per icon.
  function trashEntries(entries) {
    var moved = []
    var left = entries.length
    entries.forEach(function (entry) {
      var argv = Model.argvFor("delete", root.context({ entries: [entry] }))
      if (!argv) { root.showHint(entry.path, "move.failed"); if (--left === 0) root.trashed(moved); return }
      root.run(argv, function (code) {
        if (code === 0) moved.push(entry)
        else root.showHint(entry.path, "move.failed")
        if (--left === 0) root.trashed(moved)
      })
    })
  }
  function trashed(moved) {
    if (moved.length === 0) return
    root.layouts = Model.forgetKeys(root.layouts, moved.map(Model.entryKey))
    root.saveState()
    root.selected = []
    root.probeExistence()
  }

  // A short red line in place of the icon's name, for a few seconds.
  function showHint(path, key) {
    var next = {}
    for (var p in root.hints) next[p] = root.hints[p]
    next[path] = words.t(key)
    root.hints = next
    hintTimer.restart()
  }
  Timer { id: hintTimer; interval: 3500; onTriggered: root.hints = ({}) }

  // Anything that changes what is under the pointer ends a drag the same way Escape does: the keyboard goes back at once.
  onMenuOpenChanged: if (menuOpen) cancelDrag()
  onDeskShownChanged: if (!deskShown) cancelDrag()

  function toggleAutoArrange() {
    root.autoArrange = !root.autoArrange
    root.saveState()
  }

  // ------------------------------------------------------------ data

  Process {
    id: dirQuery
    command: ["xdg-user-dir", "DESKTOP"]
    running: true
    stdout: StdioCollector { onStreamFinished: root.desktopDir = Model.resolveDesktopDir(text, root.home) }
    onExited: function (code) { if (code !== 0 && root.desktopDir === "") root.desktopDir = Model.resolveDesktopDir("", root.home) }
  }

  // Qt's FolderListModel lists the working directory (probably $HOME) while its folder is empty, not set yet or missing. So a model is
  // pointed at a folder only once that folder is known to exist, and what it lists is trusted only when it lies in that folder
  // (Model.desktopEntries, Model.trashHasEntries).
  property string pointedDesktop: ""
  property string pointedTrash: ""

  FolderListModel {
    id: folderList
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
    showDirs: true
    showFiles: true
    showHidden: true
    showDotAndDotDot: false
    onCountChanged: root.updateTrash()
  }
  function updateTrash() {
    root.trashFull = Model.trashHasEntries(trashList.count > 0 ? trashList.get(0, "filePath") : "", root.trashPath, root.trashExists)
  }

  // Which of the two folders exist. Asked when the desktop folder is known, on Refresh, after a New folder or a Delete, and every
  // 5 s while one is missing (a folder made later, by anything, gets watched then).
  property bool probeQueued: false
  Process {
    id: existsProbe
    stdout: StdioCollector { onStreamFinished: root.applyExistence(Model.parseNulList(text)) }
    onExited: { if (root.probeQueued) { root.probeQueued = false; root.probeExistence() } }
  }
  function probeExistence() {
    if (root.desktopDir === "") return
    if (existsProbe.running) { root.probeQueued = true; return }
    existsProbe.command = Model.existsArgv([root.desktopDir, root.trashPath])
    existsProbe.running = true
  }
  onDesktopDirChanged: probeExistence()
  Timer {
    interval: 5000
    repeat: true
    running: root.desktopDir !== "" && (!root.desktopExists || !root.trashExists)
    onTriggered: root.probeExistence()
  }
  function applyExistence(found) {
    root.desktopExists = found.indexOf(root.desktopDir) >= 0
    root.trashExists = found.indexOf(root.trashPath) >= 0
    if (root.desktopExists && root.pointedDesktop !== root.desktopDir) { folderList.folder = Commons.Util.fileUrl(root.desktopDir); root.pointedDesktop = root.desktopDir }
    if (root.trashExists && root.pointedTrash !== root.trashPath) { trashList.folder = Commons.Util.fileUrl(root.trashPath); root.pointedTrash = root.trashPath }
    if (!root.desktopExists) { root.pointedDesktop = ""; root.rebuild() }
    if (!root.trashExists) root.pointedTrash = ""
    root.updateTrash()
  }

  // The executable launchers, for what a .desktop file is drawn as (Model.entryFor). The double click checks again.
  property bool execQueued: false
  Process {
    id: execProbe
    stdout: StdioCollector { onStreamFinished: { root.executables = Model.toSet(Model.parseNulList(text)); root.applyFiles() } }
    onExited: { if (root.execQueued) { root.execQueued = false; root.probeExecutables() } }
  }
  function probeExecutables() {
    var any = root.rawFiles.some(function (f) { return !f.isDir && /\.desktop$/.test(f.name) && Model.parentOf(f.path) === root.desktopDir })
    if (!any) {
      if (Object.keys(root.executables).length > 0) { root.executables = ({}) }
      return
    }
    if (execProbe.running) { root.execQueued = true; return }
    execProbe.command = Model.executablesArgv(root.desktopDir)
    execProbe.running = true
  }

  function rebuild() {
    var list = []
    for (var i = 0; i < folderList.count; i++) {
      list.push({ name: folderList.get(i, "fileName"), path: folderList.get(i, "filePath"), isDir: folderList.get(i, "fileIsDir") })
    }
    root.rawFiles = list
    root.applyFiles()
    root.probeExecutables()
  }

  function applyFiles() {
    var next = Model.desktopEntries(root.rawFiles, root.desktopDir, root.executables)
    if (!Model.sameEntries(next, root.files)) root.files = next
    root.syncItems()
    // Icons that went away leave the selection.
    root.selected = root.selected.filter(function (p) { return root.entryFor(p) !== null })
    if (root.pendingRename !== "" && root.entryFor(root.pendingRename) !== null) {
      root.selected = [root.pendingRename]
      root.renamingPath = root.pendingRename
      root.pendingRename = ""
    }
  }

  // The icons are recreated whenever the list changes, which would drop the name being typed: while one is renamed the change
  // waits, and is drawn when the rename ends.
  function syncItems() {
    if (root.renamingPath !== "") return
    var next = Model.builtins(root.home, root.trashPath, root.trashFull).concat(root.files)
    if (Model.sameEntries(next, root.items)) return
    // Replacing the list recreates every icon, the one holding the pointer too, and a MouseArea that is destroyed never says
    // "cancelled": the drag is ended here (nothing was touched), so it cannot stay on with the keyboard held.
    root.cancelDrag()
    root.items = next
  }
  onFilesChanged: syncItems()
  onTrashFullChanged: syncItems()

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

  // Everything is read again: the folders (each is pointed at the home folder for a moment and back, which makes Qt list it
  // again; what the home folder lists is never used), the trash, the room the bars take, and the icons.
  function refresh() {
    root.pointedDesktop = ""
    root.pointedTrash = ""
    folderList.folder = Commons.Util.fileUrl(root.home)
    trashList.folder = Commons.Util.fileUrl(root.home)
    Qt.callLater(function () { root.probeExistence(); root.reloadReserved(); root.loadIcons() })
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
  Component.onCompleted: { syncItems(); reloadReserved(); loadIcons() }
  Connections {
    target: Hyprland
    // A bar appearing or going away: its layer opens or closes.
    function onRawEvent(event) {
      if (event.name === "openlayer" || event.name === "closelayer") reservedTimer.restart()
      if (Model.coversIcons(event.name, event.data)) root.remapPending = true
    }
  }
  Timer { id: reservedTimer; interval: 400; onTriggered: root.reloadReserved() }

  // A video wallpaper maps a click layer of Omarchy's over this surface (see Model.coversIcons). The surface goes down to the
  // Background layer and back to Bottom, which Hyprland stacks as the newest of the Bottom layer: no unmapping, so no icon is
  // lost, and it waits while a name is typed, a menu is open or the pointer is dragging.
  Timer {
    interval: 250
    repeat: true
    running: root.remapPending
    onTriggered: {
      if (root.renamingPath !== "" || root.menuOpen || backdrop.banding || root.dragging) return
      root.remapPending = false
      root.deskLayer = WlrLayer.Background
      backToBottom.restart()
    }
  }
  // Not in the same turn of the event loop: the compositor must see the surface on the other layer in between.
  Timer { id: backToBottom; interval: 100; onTriggered: root.deskLayer = WlrLayer.Bottom }

  // ------------------------------------------------------------ commands

  // One job at a time, each with what to do when it ends: the file changes (a folder, a rename, a trash) are ordered.
  property var jobs: []
  // `capture`: what the command printed is given to `then` as its second argument (a job that prints nothing we need does not read it).
  function run(argv, then, quiet, capture) {
    if (!argv) return
    root.jobs = root.jobs.concat([{ argv: argv, then: then || null, quiet: quiet === true, capture: capture === true }])
    root.pump()
  }
  function pump() {
    if (worker.running || prober.running || prober.pending || root.jobs.length === 0) return
    var job = root.jobs[0]
    root.jobs = root.jobs.slice(1)
    if (job.capture) {
      prober.job = job
      prober.exited = false
      prober.printed = null
      prober.pending = true
      prober.command = job.argv
      prober.running = true
    } else {
      worker.job = job
      worker.command = job.argv
      worker.running = true
    }
  }
  Process {
    id: worker
    property var job: null
    onExited: function (code) {
      var then = job ? job.then : null
      if (code !== 0 && job && !job.quiet) console.warn("omadows-desktop: " + job.argv[0] + " " + (job.argv[1] || "") + " failed (" + code + ")")
      job = null
      if (then) then(code)
      root.pump()
    }
  }
  // The same for a job whose output is wanted: it ends when the process has exited AND its output is all read (either may come first).
  Process {
    id: prober
    property var job: null
    property bool pending: false
    property bool exited: false
    property int exitCode: 0
    property var printed: null
    stdout: StdioCollector { onStreamFinished: { prober.printed = text; prober.settle() } }
    onExited: function (code) { exitCode = code; exited = true; settle() }
    function settle() {
      if (!pending || !exited || printed === null) return
      pending = false
      var then = job ? job.then : null
      var code = exitCode, out = printed
      if (code !== 0 && job && !job.quiet) console.warn("omadows-desktop: " + job.argv[0] + " " + (job.argv[1] || "") + " failed (" + code + ")")
      job = null
      if (then) then(code, out)
      root.pump()
    }
  }

  function context(extra) {
    var c = { home: root.home, desktopDir: root.desktopDir, trashDir: root.trashPath, desktopExists: root.desktopExists, entries: root.menuEntries }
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

  // A launcher is run only if its file is executable right now (the icon may be a moment old); otherwise it opens like a file.
  function open(entry) {
    var argv = Model.argvFor("open", root.context({ entries: [entry] }))
    if (!argv) return
    if (entry.kind !== "launcher") { Quickshell.execDetached(argv); return }
    root.run(Model.argvFor("check-exec", root.context({ entries: [entry] })), function (code) {
      if (code === 0) Quickshell.execDetached(argv)
      else { root.rebuild(); Quickshell.execDetached(Model.argvFor("open", root.context({ entries: [Model.entryFor({ name: entry.name, path: entry.path, isDir: false, executable: false })] }))) }
    })
  }

  // The name is picked from the icons on the desktop and from the names already tried: the folder list may not have caught up yet.
  function newFolder() {
    var tried = []
    var attempt = function (tries) {
      var names = root.files.map(function (e) { return e.name }).concat(tried)
      var name = Model.uniqueName(names, words.t("name.new-folder"))
      var path = root.desktopDir + "/" + name
      root.run(Model.argvFor("mkdir-desktop", root.context()), function () {
        root.run(Model.argvFor("mkdir", root.context({ path: path })), function (code) {
          if (code === 0) {
            root.pendingRename = path
            // A desktop folder that did not exist is watched from now on.
            root.probeExistence()
          } else if (tries > 0) {
            tried.push(name)
            attempt(tries - 1)
          }
        })
      })
    }
    attempt(2)
  }

  // A rename that is refused (a name already used, not allowed, no permission) keeps the editor open on the old name, with a red hint.
  // The editor stays up until the command has answered, so nothing is rebuilt under it.
  property bool renameBusy: false
  property int renameResets: 0
  function commitRename(entry, text) {
    if (root.renameBusy) return
    if (!entry || text === entry.name) { root.renamingPath = ""; return }
    root.renameFailedPath = ""
    var argv = Model.argvFor("rename", root.context({ entries: [entry], name: text }))
    if (!argv) { root.renameFailed(entry); return }
    root.renameBusy = true
    root.run(argv, function (code) {
      root.renameBusy = false
      if (code === 0) {
        // The file keeps its place under its new name.
        var index = root.indexOfPath(entry.path)
        var moved = Model.renameLayouts(root.layouts, root.sizeKey, Model.entryKey(entry), Model.entryKey({ builtin: false, name: text }), root.autoArrange || index < 0 ? null : root.cells[index])
        if (moved !== null) { root.layouts = moved; root.saveState() }
        root.selected = [Model.parentOf(entry.path) + "/" + text]
        root.renamingPath = ""
      } else root.renameFailed(entry)
    })
  }
  function renameFailed(entry) {
    root.renameFailedPath = entry.path
    root.renameResets++        // the editor starts again on the old name
    root.grabbing = false      // the keyboard is not taken back from a window the user went to
  }
  function cancelRename() { root.renamingPath = "" }
  onRenamingPathChanged: {
    if (renamingPath === "") { renameFailedPath = ""; syncItems() }
    grabbing = renamingPath !== "" && renameFailedPath === ""
    if (grabbing) grabTimer.restart()
  }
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
      case "auto-arrange": root.toggleAutoArrange(); break
      case "new-folder": root.newFolder(); break
      case "terminal": case "personalize": { var argv = Model.argvFor(id, root.context({ entries: [] })); if (argv) Quickshell.execDetached(argv); break }
      case "open": for (var i = 0; i < entries.length; i++) root.open(entries[i]); break
      case "rename": if (entries.length === 1) root.renamingPath = entries[0].path; break
      case "delete": root.run(Model.argvFor("delete", root.context({ entries: entries })), function () { root.selected = []; root.probeExistence() }); break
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
        icons.push({ label: item.title, icon: item.iconSource, kind: item.entry.kind, path: item.entry.path, x: Math.round(p.x), y: Math.round(p.y), width: Math.round(item.width), height: Math.round(item.height), selected: item.selected, renaming: item.renaming, failed: item.renameFailed, col: root.cells[i] ? root.cells[i].col : -1, row: root.cells[i] ? root.cells[i].row : -1 })
      }
      var menu = null
      if (root.menuOpen) {
        var rows = []
        for (var r = 0; r < root.menuItems.length; r++)
          if (!root.menuItems[r].separator) rows.push({ id: root.menuItems[r].id || "", key: root.menuItems[r].key, checked: root.menuItems[r].checked === true, x: Math.round(mainMenu.x), y: Math.round(mainMenu.y + mainMenu.rowTop(r)), width: Math.round(mainMenu.width), height: Math.round(mainMenu.rowHeight) })
        var subs = []
        if (subMenu.visible)
          for (var s = 0; s < root.menuItems[root.branchIndex].children.length; s++)
            subs.push({ id: root.menuItems[root.branchIndex].children[s].id, x: Math.round(subMenu.x), y: Math.round(subMenu.y + subMenu.rowTop(s)), width: Math.round(subMenu.width), height: Math.round(subMenu.rowHeight) })
        menu = { x: Math.round(mainMenu.x), y: Math.round(mainMenu.y), width: Math.round(mainMenu.width), height: Math.round(mainMenu.height), rows: rows, submenu: subs }
      }
      return JSON.stringify({
        desktopDir: root.desktopDir, desktopExists: root.desktopExists, trashExists: root.trashExists, trashFull: root.trashFull, layer: root.deskLayer, screen: root.screenInfo ? root.screenInfo.name : "", window: { width: desk.width, height: desk.height },
        reserved: root.reserved, selected: root.selected, renaming: root.renamingPath, icons: icons, menu: menu,
        grid: root.grid, autoArrange: root.autoArrange, stateLoaded: root.stateLoaded, statePath: root.statePath, dragging: root.dragging,
        sizeKey: root.sizeKey, sizes: Object.keys(root.layouts), keyboardFocus: ["none", "exclusive", "ondemand"][desk.WlrLayershell.keyboardFocus] || String(desk.WlrLayershell.keyboardFocus),
        dragPlan: root.dragPlan ? { action: root.dragPlan.action.kind, target: root.dragPlan.action.target ? root.dragPlan.action.target.path : "", landing: root.dragPlan.landing } : null,
        hints: root.hints,
      })
    }
  }

  // ------------------------------------------------------------ the icons: Bottom layer

  PanelWindow {
    id: desk
    visible: root.deskShown && root.screenInfo !== null && root.desktopDir !== ""
    screen: root.screenInfo
    color: "transparent"
    WlrLayershell.namespace: "omadows-desktop"
    // Above the wallpaper, below every window: a window always covers an icon, and a click on a window never reaches this.
    WlrLayershell.layer: root.deskLayer
    // The keyboard is taken only while a name is being typed: for a moment exclusively, so that it arrives without a click, then
    // on demand, so that a click on a window takes it back at once.
    // While an icon is dragged (only), on demand, so that Escape reaches it (even with a window focused). Not exclusively: taking
    // the keyboard exclusively in the middle of a drag made Hyprland end the pointer's grab at once (measured: the drop came after
    // about 10 px). It is a function of `dragging` alone, so any end of a drag gives the keyboard back.
    WlrLayershell.keyboardFocus: root.renamingPath !== "" ? (root.grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
                               : root.dragging ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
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
        if (event.button === Qt.RightButton) root.openMenu(event.x, event.y, Model.desktopMenu(root.autoArrange), [])
      }
      onDoubleClicked: function (event) {
        if (event.button !== Qt.LeftButton) return
        var argv = Model.argvFor("wallpaper", root.context())
        if (argv) Quickshell.execDetached(argv)
      }
    }

    // Escape cancels a drag.
    Item {
      id: escapeKey
      Keys.onEscapePressed: root.cancelDrag()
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

      // The drop hint while dragging: the cell each dragged icon will take, or the folder or Trash it is over.
      Repeater {
        model: root.dragPlan && root.dragPlan.action.kind === "place" ? Object.keys(root.dragPlan.landing) : []
        delegate: Rectangle {
          required property string modelData
          readonly property var landing: root.dragPlan ? root.dragPlan.landing[modelData] : null
          visible: landing !== null && landing !== undefined && Model.inGrid(landing.col, landing.row, root.grid)
          x: landing ? root.margin + landing.col * root.cellWidth + 2 : 0
          y: landing ? root.margin + landing.row * root.cellHeight + 2 : 0
          width: root.cellWidth - 4
          height: root.cellHeight - 4
          radius: 4
          color: Commons.Util.alpha(Commons.Color.accent, 0.08)
          border.width: 1
          border.color: Commons.Util.alpha(Commons.Color.accent, 0.55)
        }
      }
      Rectangle {
        readonly property var action: root.dragPlan ? root.dragPlan.action : null
        readonly property int index: action && (action.kind === "into" || action.kind === "trash") ? root.indexOfPath(action.kind === "into" ? action.target.path : root.trashPath) : -1
        visible: index >= 0 && Model.inGrid(root.cells[index].col, root.cells[index].row, root.grid)
        x: index >= 0 ? root.positions[index].x + 2 : 0
        y: index >= 0 ? root.positions[index].y + 2 : 0
        width: root.cellWidth - 4
        height: root.cellHeight - 4
        radius: 4
        color: Commons.Util.alpha(Commons.Color.accent, 0.22)
        border.width: 1
        border.color: Commons.Util.alpha(Commons.Color.accent, 0.85)
      }

      Repeater {
        id: iconRepeater
        model: root.items
        delegate: DesktopIcon {
          required property var modelData
          required property int index
          readonly property var place: root.positions[index] || { x: 0, y: 0 }
          visible: root.stateLoaded
          opacity: root.dragging && root.ghosts.some(function (g) { return g.entry.path === modelData.path }) ? 0.45 : 1
          dragEnabled: root.stateLoaded && !root.autoArrange
          x: place.x
          y: place.y
          width: root.cellWidth
          height: root.cellHeight
          iconSize: root.iconSize
          iconMap: root.iconMap
          entry: modelData
          label: modelData.key ? words.t(modelData.key) : modelData.label
          selected: root.selected.indexOf(modelData.path) >= 0
          renaming: root.renamingPath === modelData.path
          renameFailed: root.renameFailedPath === modelData.path
          failedHint: words.t("rename.failed")
          hint: root.hints[modelData.path] || ""
          resets: root.renameResets
          onPressed: function (event) {
            root.finishRename()
            root.pressRelease = null
            if (event.button === Qt.RightButton) { root.selected = Model.menuSelection(root.selected, modelData.path); return }
            var press = Model.pressSelection(root.selected, modelData.path, (event.modifiers & Qt.ControlModifier) !== 0)
            root.selected = press.selected
            root.pressRelease = press.onRelease
          }
          // A click that was not a drag settles a press on an icon that was already selected.
          onReleased: function (dragged) {
            if (!dragged && root.pressRelease !== null) root.selected = root.pressRelease
            root.pressRelease = null
          }
          onDragStarted: function (ax, ay) { root.beginDrag(modelData.path, ax, ay) }
          onDragMoved: function (ax, ay) { root.dragDx = ax - root.dragOriginX; root.dragDy = ay - root.dragOriginY }
          onDragEnded: function (ax, ay) { root.endDrag(ax, ay) }
          onDragCancelled: root.cancelDrag()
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

      // The copies that follow the pointer while icons are dragged.
      Repeater {
        model: root.ghosts
        delegate: DesktopIcon {
          required property var modelData
          z: 3
          ghost: true
          selected: true
          x: modelData.x + root.dragDx
          y: modelData.y + root.dragDy
          width: root.cellWidth
          height: root.cellHeight
          iconSize: root.iconSize
          iconMap: root.iconMap
          entry: modelData.entry
          label: modelData.entry.key ? words.t(modelData.entry.key) : modelData.entry.label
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
      strings: words
      items: root.menuItems
      activeBranch: root.branchIndex
      x: Math.max(4, Math.min(root.menuX, menuWindow.width - width - 4))
      y: Math.max(4, Math.min(root.menuY, menuWindow.height - height - 4))
      onPicked: function (id) { root.act(id) }
      onBranch: function (index, y) { root.branchIndex = index; root.branchY = y }
    }

    ContextMenu {
      id: subMenu
      strings: words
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
