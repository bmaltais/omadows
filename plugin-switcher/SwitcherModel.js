// What the Alt+Tab switcher decides, with no Quickshell or QML in it, so the same file loads in the shell and under
// Node (tests/switcher_model.test.js): which windows are listed and in what order, how a selection moves, and how
// the key messages from Hyprland's Lua are told apart from stale ones.

var MINIMIZED = "special:minimized";
var SCRATCHPAD = "special:scratchpad";

// How a window's workspace hides it: "visible" (a normal workspace), "minimized", "scratchpad", or "other" (any other
// special workspace, such as the one StartBar's Show desktop uses, which focusing would open for all its windows).
function kind(workspaceName) {
  var name = String(workspaceName || "");
  if (name === MINIMIZED) return "minimized";
  if (name === SCRATCHPAD) return "scratchpad";
  if (name.indexOf("special:") === 0) return "other";
  return "visible";
}

// The tiles of `hyprctl -j clients` for the monitor with this id, most recently used first (the focused window is
// first, so one Tab lands on the one before it). A special workspace has no monitor of its own, so a window on the
// minimized or scratchpad workspace is listed on every monitor.
function entries(clients, monitorId) {
  var list = [];
  for (var i = 0; i < (clients || []).length; i++) {
    var c = clients[i];
    if (!c || !c.mapped || c.hidden || !c.address) continue;
    var where = kind(c.workspace && c.workspace.name);
    if (where === "other") continue;
    if (where === "visible" && c.monitor !== monitorId) continue;
    list.push({
      address: String(c.address),
      title: String(c.title || c.class || ""),
      appId: String(c.class || c.initialClass || ""),
      floating: !!c.floating,
      kind: where,
      workspace: c.workspace ? c.workspace.id : 0,
      history: typeof c.focusHistoryID === "number" && c.focusHistoryID >= 0 ? c.focusHistoryID : 1e9,
    });
  }
  list.sort(function (a, b) {
    if (a.history !== b.history) return a.history - b.history;
    return a.address < b.address ? -1 : a.address > b.address ? 1 : 0;
  });
  return list;
}

// Left and right wrap around, as Tab does.
function step(selected, count, delta) {
  if (count <= 0) return 0;
  return (((selected + delta) % count) + count) % count;
}

// Up and down move a whole row of tiles; the first and last rows stop. Past the end of a short last row it lands on
// the last tile.
function stepRows(selected, count, columns, delta) {
  if (count <= 0 || columns <= 0 || delta === 0) return selected;
  var target = selected + delta * columns;
  if (target >= 0 && target < count) return target;
  if (delta > 0) {
    var lastRow = Math.floor((count - 1) / columns);
    return Math.floor(selected / columns) < lastRow ? count - 1 : selected;
  }
  return Math.floor(selected / columns) > 0 ? 0 : selected;
}

// The tiles per row for a card this wide: as many as fit, never fewer than one.
function columnsFor(count, available, tileWidth, gap) {
  var fit = Math.max(1, Math.floor((available + gap) / (tileWidth + gap)));
  return Math.max(1, Math.min(count, fit));
}

// ------------------------------------------------------------------------------------------------------------------
// The key messages. Hyprland's Lua sends one per Tab, arrow, Escape and release of Alt, each a separate
// `omarchy-shell ... sync` process, so they can arrive out of order. Every message therefore carries the whole state
// of the session (the net steps so far, left-right `h` and up-down `v`, and whether it ended), and a counter `n`: a
// message older than one already seen is dropped, and nothing is lost by it.
//   session  grows with each Alt+Tab; a bigger one than the current is a new session
//   final    0 still open, 1 commit (Alt released), 2 cancel (Escape, or the Lua side's timeout)

function newState() {
  return { session: 0, n: 0, h: 0, v: 0, final: 0 };
}

// The state after a message, and what changed: null when the message is stale, else { fresh, dh, dv, final }.
function receive(state, msg) {
  if (msg.session < state.session) return null;
  var fresh = msg.session > state.session;
  if (!fresh && msg.n <= state.n) return null;
  var base = fresh ? newState() : state;
  var change = { fresh: fresh, dh: msg.h - base.h, dv: msg.v - base.v, final: msg.final };
  return { state: { session: msg.session, n: msg.n, h: msg.h, v: msg.v, final: msg.final }, change: change };
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { kind: kind, entries: entries, step: step, stepRows: stepRows, columnsFor: columnsFor, newState: newState, receive: receive };
}
