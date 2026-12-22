// Alt+Tab, Windows 11 style. Hyprland's Lua (omadows_keys.lua) owns the keys: it sends `sync` on each Tab, arrow,
// Escape and release of Alt, and this service shows a card with a tile per window and focuses the chosen one. The card
// takes no keyboard focus, so the keyboard is never grabbed; see README.md "Alt+Tab".
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "SwitcherModel.js" as Model

Item {
  id: root

  property var shell: null

  readonly property string pluginId: "io.github.bmaltais.omadows-switcher"
  readonly property int showDelay: 100        // ms: a tap of Alt+Tab never draws the card
  readonly property int idleLimit: 20000      // ms without a key: let go (the Lua side lets go after 15 s)
  readonly property int tileGap: 6

  property var seen: Model.newState()
  property bool open: false                   // a session is running
  property bool loaded: false                 // its window list is in
  property bool delayed: false                // the show delay has passed
  property var items: []
  property int selected: 0
  property int pendingH: 0
  property int pendingV: 0
  property int pendingFinal: 0
  property bool luaEnded: false               // the end of this session came from Lua's own keys: it knows already
  property string screenName: ""
  property int monitorId: -1
  property var unsetAnimations: []

  readonly property bool cardUp: open && loaded && delayed && items.length > 0

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  IpcHandler {
    target: root.pluginId
    // One message of a session; see SwitcherModel.js.
    function sync(session: int, n: int, h: int, v: int, final: int): void { root.receive(session, n, h, v, final) }
    function state(): string {
      return JSON.stringify({ open: root.open, loaded: root.loaded, card: root.cardUp, selected: root.selected, count: root.items.length, session: root.seen.session })
    }
    // Where the card and its tiles are on the screen, for a script that wants to hover or click one.
    function layout(): string { return JSON.stringify(root.cardUp ? card.geometry() : { card: null }) }
  }

  function receive(session, n, h, v, final) {
    var result = Model.receive(root.seen, { session: session, n: n, h: h, v: v, final: final })
    if (!result) return
    root.seen = result.state
    if (result.change.fresh) root.begin()
    if (!root.open) return
    root.pendingH += result.change.dh
    root.pendingV += result.change.dv
    idle.restart()
    if (result.change.final !== 0) { root.pendingFinal = result.change.final; root.luaEnded = true }
    root.settle()
  }

  function begin() {
    var monitor = Hyprland.focusedMonitor
    root.open = true
    root.loaded = false
    root.delayed = false
    root.selected = 0
    root.pendingH = 0
    root.pendingV = 0
    root.pendingFinal = 0
    root.luaEnded = false
    root.items = []
    root.screenName = monitor ? monitor.name : ""
    root.monitorId = monitor ? monitor.id : -1
    showDelay_.restart()
    idle.restart()
    if (!clients.running) clients.running = true
  }

  // The moves and the end that arrived, once there is a list to apply them to.
  function settle() {
    if (!root.open || !root.loaded) return
    root.selected = Model.step(root.selected, root.items.length, root.pendingH)
    root.selected = Model.stepRows(root.selected, root.items.length, card.columns, root.pendingV)
    root.pendingH = 0
    root.pendingV = 0
    if (root.pendingFinal === 0) return
    var chosen = root.pendingFinal === 1 && root.items.length > 0 ? root.items[root.selected] : null
    root.end()
    if (chosen) root.focusWindow(chosen)
  }

  // A session the plugin ends on its own (a click, the idle limit, no windows) is told to Lua, which drops the arrow and
  // Escape keys at once instead of at the release of Alt (omadows_switcher.lua). If the message is lost, Alt's release and
  // Lua's own timeout still do it.
  function end() {
    if (root.open && !root.luaEnded && root.seen.session > 0) {
      Hyprland.dispatch('o.omadows_switcher_end(' + Math.floor(root.seen.session) + ')')
    }
    root.open = false
    showDelay_.stop()
    idle.stop()
  }

  function onClients(text) {
    var list = []
    try { list = JSON.parse(text) } catch (error) { console.warn("omadows-switcher: could not read the window list: " + error) }
    root.items = Model.entries(list, root.monitorId)
    root.loaded = true
    if (root.items.length === 0) { root.end(); return }
    root.settle()
  }

  Process {
    id: clients
    command: ["hyprctl", "-j", "clients"]
    stdout: StdioCollector { onStreamFinished: root.onClients(text) }
    onExited: function (code) { if (code !== 0 && !root.loaded) { root.loaded = true; root.end() } }
  }

  Timer { id: showDelay_; interval: root.showDelay; onTriggered: root.delayed = true }
  // The escape hatch on this side: whatever went wrong with the keys, the card is gone after this long.
  Timer { id: idle; interval: root.idleLimit; onTriggered: { root.pendingFinal = 2; root.settle(); root.end() } }
  // Windows brought back from minimized animate in unless told not to; the Dock gives them the same 400 ms.
  Timer {
    id: unsetTimer
    interval: 400
    onTriggered: {
      var addresses = root.unsetAnimations
      root.unsetAnimations = []
      for (var i = 0; i < addresses.length; i++)
        Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "no_anim", value = "unset", window = "address:' + addresses[i] + '" })')
    }
  }

  // A window's address as Hyprland's Lua wants it, or "" for anything that is not one.
  function hex(address) {
    var text = String(address || "").trim().toLowerCase()
    if (text.indexOf("0x") !== 0) text = "0x" + text
    return /^0x[0-9a-f]+$/.test(text) ? text : ""
  }

  // The same method as the Omarchy dock: a minimized window first comes back to the workspace in front of the user,
  // then it is focused (which also switches to its workspace), and a floating one is raised.
  function focusWindow(entry) {
    var address = root.hex(entry.address)
    if (!address) return
    var target = 'window = "address:' + address + '"'
    if (entry.kind === "minimized") {
      const monitor = Hyprland.focusedMonitor
      const workspace = monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
      if (workspace >= 1) {
        Hyprland.dispatch('hl.dsp.window.set_prop({ prop = "no_anim", value = "1", ' + target + ' })')
        Hyprland.dispatch('hl.dsp.window.move({ workspace = "' + workspace + '", ' + target + ' })')
        root.unsetAnimations = root.unsetAnimations.concat([address])
        unsetTimer.restart()
      }
    }
    Hyprland.dispatch('hl.dsp.focus({ ' + target + ' })')
    if (entry.floating) Hyprland.dispatch('hl.dsp.window.alter_zorder({ mode = "top", ' + target + ' })')
  }

  function toplevelFor(address) {
    var want = root.hex(address)
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < list.length; i++)
      if (root.hex(list[i].address) === want) return list[i]
    return null
  }

  // The app's icon file, or the generic one, or nothing (an unknown name would draw Qt's magenta checkerboard).
  function iconFor(appId) {
    var entry = appId ? DesktopEntries.heuristicLookup(appId) : null
    return Quickshell.iconPath(entry && entry.icon ? entry.icon : String(appId).toLowerCase(), true)
      || Quickshell.iconPath("application-x-executable", true)
  }

  function badgeFor(kind) {
    return kind === "minimized" ? strings.t("minimized") : kind === "scratchpad" ? strings.t("scratchpad") : ""
  }

  PanelWindow {
    id: window
    visible: root.cardUp
    screen: {
      for (var i = 0; i < Quickshell.screens.length; i++)
        if (Quickshell.screens[i].name === root.screenName) return Quickshell.screens[i]
      return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    }
    color: "transparent"
    WlrLayershell.namespace: "omadows-switcher"
    WlrLayershell.layer: WlrLayer.Overlay
    // No keyboard focus, ever: Hyprland's binds carry the keys, so no bug here can leave the keyboard grabbed.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // A click beside the card calls it off.
    MouseArea {
      anchors.fill: parent
      onClicked: { root.pendingFinal = 2; root.settle() }
    }

    Rectangle {
      id: card
      readonly property int padding: 14
      readonly property real tileWidth: 208
      readonly property real maxWidth: Math.max(tileWidth + 2 * padding, window.width * 0.9)
      readonly property int columns: Model.columnsFor(root.items.length, maxWidth - 2 * padding, tileWidth, root.tileGap)

      anchors.centerIn: parent
      width: grid.width + 2 * padding
      height: grid.height + 2 * padding
      radius: 12
      // Mica: the theme's own background, a little see-through, with a hairline edge.
      color: Commons.Util.alpha(Commons.Color.background, 0.93)
      border.width: 1
      border.color: Commons.Util.alpha(Commons.Color.foreground, 0.12)

      function geometry() {
        var tiles = []
        for (var i = 0; i < repeater.count; i++) {
          const tile = repeater.itemAt(i)
          if (!tile) continue
          const p = tile.mapToItem(null, 0, 0)
          tiles.push({ x: Math.round(p.x), y: Math.round(p.y), width: Math.round(tile.width), height: Math.round(tile.height), title: tile.entry.title, current: tile.current })
        }
        const c = card.mapToItem(null, 0, 0)
        return { card: { x: Math.round(c.x), y: Math.round(c.y), width: Math.round(card.width), height: Math.round(card.height) }, selected: root.selected, tiles: tiles }
      }

      Grid {
        id: grid
        x: card.padding
        y: card.padding
        columns: card.columns
        spacing: root.tileGap

        Repeater {
          id: repeater
          model: root.items
          delegate: Tile {
            required property var modelData
            required property int index
            width: card.tileWidth
            entry: modelData
            current: index === root.selected
            capturing: root.cardUp
            toplevel: root.toplevelFor(modelData.address)
            iconSource: root.iconFor(modelData.appId)
            badge: root.badgeFor(modelData.kind)
            onPointerMoved: root.selected = index
            onPicked: { root.selected = index; root.pendingFinal = 1; root.settle() }
          }
        }
      }
    }
  }
}
