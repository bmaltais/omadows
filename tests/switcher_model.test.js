// The Alt+Tab plugin's logic (plugin-switcher/SwitcherModel.js) under Node: node --test tests/
const test = require("node:test");
const assert = require("node:assert/strict");
const m = require("../plugin-switcher/SwitcherModel.js");

const win = (address, focusHistoryID, extra = {}) => ({
  address, mapped: true, hidden: false, monitor: 0, class: "app-" + address, title: "Title " + address,
  floating: false, workspace: { id: 1, name: "1" }, focusHistoryID, ...extra,
});

test("kind of a workspace", () => {
  assert.equal(m.kind("3"), "visible");
  assert.equal(m.kind("special:minimized"), "minimized");
  assert.equal(m.kind("special:scratchpad"), "scratchpad");
  assert.equal(m.kind("special:showdesktop0"), "other");
  assert.equal(m.kind(undefined), "visible");
});

test("entries: most recently used first, current window first", () => {
  const list = m.entries([win("0xc", 2), win("0xa", 0), win("0xb", 1)], 0);
  assert.deepEqual(list.map((e) => e.address), ["0xa", "0xb", "0xc"]);
});

test("entries: only this monitor, only mapped and visible windows", () => {
  const list = m.entries([
    win("0xa", 0), win("0xb", 1, { monitor: 1 }), win("0xc", 2, { mapped: false }), win("0xd", 3, { hidden: true }),
    win("0xe", 4, { address: "" }), null,
  ], 0);
  assert.deepEqual(list.map((e) => e.address), ["0xa"]);
});

test("entries: minimized and scratchpad windows are listed on every monitor, other special workspaces are not", () => {
  const list = m.entries([
    win("0xa", 0),
    win("0xb", 1, { monitor: -1, workspace: { id: -98, name: "special:minimized" } }),
    win("0xc", 2, { monitor: 1, workspace: { id: -99, name: "special:scratchpad" } }),
    win("0xd", 3, { monitor: 0, workspace: { id: -97, name: "special:showdesktop0" } }),
  ], 0);
  assert.deepEqual(list.map((e) => [e.address, e.kind]), [["0xa", "visible"], ["0xb", "minimized"], ["0xc", "scratchpad"]]);
});

test("entries: windows from every workspace of the monitor, a missing history last, a title falls back to the class", () => {
  const list = m.entries([
    win("0xa", -1), win("0xb", 0, { workspace: { id: 4, name: "4" }, title: "" }), win("0xc", 1, { workspace: { id: 2, name: "2" } }),
  ], 0);
  assert.deepEqual(list.map((e) => e.address), ["0xb", "0xc", "0xa"]);
  assert.equal(list[0].title, "app-0xb");
  assert.equal(list[0].workspace, 4);
  assert.deepEqual(m.entries(null, 0), []);
});

test("step wraps both ways", () => {
  assert.equal(m.step(0, 3, 1), 1);
  assert.equal(m.step(2, 3, 1), 0);
  assert.equal(m.step(0, 3, -1), 2);
  assert.equal(m.step(1, 3, 7), 2);
  assert.equal(m.step(1, 3, -7), 0);
  assert.equal(m.step(0, 0, 5), 0);
});

test("stepRows moves a row and stops at the first and the last", () => {
  assert.equal(m.stepRows(1, 9, 5, 1), 6);
  assert.equal(m.stepRows(6, 9, 5, -1), 1);
  assert.equal(m.stepRows(3, 9, 5, 1), 8); // past a short last row: its last tile
  assert.equal(m.stepRows(7, 9, 5, 1), 7); // already on the last row
  assert.equal(m.stepRows(2, 9, 5, -1), 2); // already on the first
  assert.equal(m.stepRows(2, 9, 5, 0), 2);
  assert.equal(m.stepRows(0, 0, 5, 1), 0);
});

test("columnsFor", () => {
  assert.equal(m.columnsFor(9, 1152, 208, 6), 5);
  assert.equal(m.columnsFor(3, 1152, 208, 6), 3);
  assert.equal(m.columnsFor(9, 100, 208, 6), 1);
  assert.equal(m.columnsFor(0, 1152, 208, 6), 1);
});

const msg = (session, n, h, v, final) => ({ session, n, h, v, final });

test("receive: a message for a new session is fresh and carries all its steps", () => {
  const r = m.receive(m.newState(), msg(5, 1, 1, 0, 0));
  assert.deepEqual(r.change, { fresh: true, dh: 1, dv: 0, final: 0 });
  assert.equal(r.state.session, 5);
});

test("receive: a session can begin with its release (a tap faster than the first message)", () => {
  const r = m.receive(m.newState(), msg(5, 2, 1, 0, 1));
  assert.deepEqual(r.change, { fresh: true, dh: 1, dv: 0, final: 1 });
});

test("receive: later messages give the steps since the last one", () => {
  let r = m.receive(m.newState(), msg(5, 1, 1, 0, 0));
  r = m.receive(r.state, msg(5, 2, 3, 1, 0));
  assert.deepEqual(r.change, { fresh: false, dh: 2, dv: 1, final: 0 });
});

test("receive: out of order, a stale message is dropped and nothing is lost", () => {
  let r = m.receive(m.newState(), msg(5, 1, 1, 0, 0));
  r = m.receive(r.state, msg(5, 3, 3, 0, 1)); // the release arrives before the second Tab
  assert.equal(r.change.dh, 2);
  assert.equal(r.change.final, 1);
  assert.equal(m.receive(r.state, msg(5, 2, 2, 0, 0)), null);
  assert.equal(m.receive(r.state, msg(5, 3, 3, 0, 1)), null); // a repeat
});

test("receive: an older session is dropped, a newer one starts over", () => {
  let r = m.receive(m.newState(), msg(7, 4, 2, 0, 0));
  assert.equal(m.receive(r.state, msg(6, 9, 9, 0, 0)), null);
  r = m.receive(r.state, msg(8, 1, 1, 0, 0));
  assert.deepEqual(r.change, { fresh: true, dh: 1, dv: 0, final: 0 });
});
