// The desktop icons' logic (plugin-desktop/DesktopModel.js) under Node: node --test tests/
const test = require("node:test");
const assert = require("node:assert/strict");
const m = require("../plugin-desktop/DesktopModel.js");

test("the desktop folder: what xdg-user-dir says, but never the home folder itself", () => {
  assert.equal(m.resolveDesktopDir("/home/a/Bureau\n", "/home/a"), "/home/a/Bureau");
  assert.equal(m.resolveDesktopDir("/home/a/\n", "/home/a"), "/home/a/Desktop");
  assert.equal(m.resolveDesktopDir("/home/a", "/home/a/"), "/home/a/Desktop");
  assert.equal(m.resolveDesktopDir("", "/home/a"), "/home/a/Desktop");
  assert.equal(m.resolveDesktopDir("relative/dir", "/home/a"), "/home/a/Desktop");
  assert.equal(m.resolveDesktopDir("/", "/home/a"), "/home/a/Desktop");
  assert.equal(m.resolveDesktopDir(undefined, "/home/a"), "/home/a/Desktop");
});

test("the trash folder follows XDG_DATA_HOME when it is absolute", () => {
  assert.equal(m.trashDir("/home/a", ""), "/home/a/.local/share/Trash/files");
  assert.equal(m.trashDir("/home/a", "/data/"), "/data/Trash/files");
  assert.equal(m.trashDir("/home/a", "relative"), "/home/a/.local/share/Trash/files");
});

test("entries: folders, files and launchers, with the icons to try", () => {
  const dir = m.entryFor({ name: "Photos", path: "/d/Photos", isDir: true });
  assert.deepEqual([dir.kind, dir.label, dir.icons[0]], ["dir", "Photos", "folder"]);
  const app = m.entryFor({ name: "firefox.desktop", path: "/d/firefox.desktop", isDir: false, executable: true });
  assert.deepEqual([app.kind, app.label], ["launcher", "firefox"]);
  const png = m.entryFor({ name: "a.PNG", path: "/d/a.PNG", isDir: false });
  assert.equal(png.icons[0], "image-x-generic");
  assert.ok(png.icons.includes("text-x-generic"), "falls back to a generic file icon");
  assert.equal(m.entryFor({ name: "notes", path: "/d/notes", isDir: false }).icons[0], "text-x-generic");
  assert.equal(m.entryFor({ name: ".bashrc", path: "/d/.bashrc", isDir: false }).icons[0], "text-x-generic");
  // a folder named like a launcher is still a folder
  assert.equal(m.entryFor({ name: "x.desktop", path: "/d/x.desktop", isDir: true }).kind, "dir");
});

test("built-in entries: the home folder and the trash, the trash icon follows what is in it", () => {
  const [files, trash] = m.builtins("/home/a", "/t/files", false);
  assert.deepEqual([files.kind, files.path, files.builtin], ["files", "/home/a", true]);
  assert.equal(trash.icons[0], "user-trash");
  assert.equal(m.builtins("/home/a", "/t/files", true)[1].icons[0], "user-trash-full");
});

test("a .desktop file: its Name and Icon, only from the main group", () => {
  const text = "[Desktop Entry]\nType=Application\nName=Browser\nName[fr]=Navigateur\nIcon = web-browser\nExec=b\n[Desktop Action x]\nName=Other\nIcon=no\n";
  assert.deepEqual(m.parseLauncher(text), { name: "Browser", icon: "web-browser" });
  assert.deepEqual(m.parseLauncher(""), { name: "", icon: "" });
  assert.deepEqual(m.parseLauncher("Name=outside\n[Desktop Entry]\r\nName=Win\r\n"), { name: "Win", icon: "" });
});

test("sorting: folders first, names as people read them", () => {
  const e = (name, isDir) => m.entryFor({ name, path: "/d/" + name, isDir });
  const sorted = m.sortEntries([e("file10.txt"), e("b", true), e("File2.txt"), e("A", true), e("file1.txt")]);
  assert.deepEqual(sorted.map((x) => x.label), ["A", "b", "file1.txt", "File2.txt", "file10.txt"]);
  assert.ok(m.compareNames("a", "B") < 0);
  assert.equal(m.compareNames("x", "x"), 0);
  assert.ok(m.compareNames("img", "img1") < 0);
});

test("the grid: down the column, then the next column to the right, from the top left", () => {
  // 300 high, 100 cells, margin 0: 3 rows
  const cell = { width: 90, height: 100 };
  const pos = m.layout(7, { width: 800, height: 300 }, cell, 0);
  assert.deepEqual(pos.map((p) => [p.col, p.row]), [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2], [2, 0]]);
  assert.deepEqual([pos[4].x, pos[4].y], [90, 100]);
  // the margin is kept on both sides: 300 - 2 * 10 = 280 -> 2 rows
  const margined = m.layout(3, { width: 800, height: 300 }, cell, 10);
  assert.deepEqual(margined.map((p) => [p.x, p.y]), [[10, 10], [10, 110], [100, 10]]);
  assert.equal(m.rowsFor(300, 100, 10), 2);
  // an area shorter than one cell still holds one row, and nothing is placed at NaN
  assert.equal(m.rowsFor(10, 100, 10), 1);
  assert.deepEqual(m.layout(2, { width: 10, height: 10 }, cell, 0).map((p) => [p.x, p.y]), [[0, 0], [90, 0]]);
  assert.deepEqual(m.layout(0, { width: 800, height: 300 }, cell, 0), []);
});

test("a dragged rectangle selects the icons it touches, dragged in any direction", () => {
  const cell = { width: 90, height: 100 };
  const pos = m.layout(6, { width: 800, height: 300 }, cell, 0);
  assert.deepEqual(m.hits(pos, cell, { x: 0, y: 0, width: 10, height: 10 }), [0]);
  assert.deepEqual(m.hits(pos, cell, { x: 80, y: 90, width: 20, height: 20 }), [0, 1, 3, 4]);
  assert.deepEqual(m.hits(pos, cell, { x: 100, y: 110, width: -20, height: -20 }), [0, 1, 3, 4]);
  assert.deepEqual(m.hits(pos, cell, { x: 500, y: 500, width: 5, height: 5 }), []);
  // an edge that only touches is not a hit
  assert.deepEqual(m.hits(pos, cell, { x: 90, y: 0, width: 5, height: 5 }), [3]);
});

test("selection: a press selects, Ctrl adds, a press inside a selection keeps it until the button comes up", () => {
  assert.deepEqual(m.pressSelection([], "a", false), { selected: ["a"], onRelease: null });
  assert.deepEqual(m.pressSelection(["a", "b"], "c", false), { selected: ["c"], onRelease: null });
  assert.deepEqual(m.pressSelection(["a"], "b", true), { selected: ["a", "b"], onRelease: null });
  // on a selected icon: the whole selection can still be dragged; a click that is not a drag settles it on release
  assert.deepEqual(m.pressSelection(["a", "b"], "a", false), { selected: ["a", "b"], onRelease: ["a"] });
  assert.deepEqual(m.pressSelection(["a"], "a", false), { selected: ["a"], onRelease: null });
  assert.deepEqual(m.pressSelection(["a", "b"], "a", true), { selected: ["a", "b"], onRelease: ["b"] });
  assert.deepEqual(m.menuSelection(["a", "b"], "b"), ["a", "b"]);
  assert.deepEqual(m.menuSelection(["a", "b"], "c"), ["c"]);
});

// ---- where the icons sit, and dragging them

const cell = { width: 90, height: 100 };
const grid = { cols: 4, rows: 3 };   // 12 cells
const at = (col, row) => ({ col, row });

test("the state file lives under the user's state folder, never the desktop's", () => {
  assert.equal(m.stateFilePath("/home/a", ""), "/home/a/.local/state/omadows/desktop-icons.json");
  assert.equal(m.stateFilePath("/home/a/", undefined), "/home/a/.local/state/omadows/desktop-icons.json");
  assert.equal(m.stateFilePath("/home/a", "/s/"), "/s/omadows/desktop-icons.json");
  assert.equal(m.stateFilePath("/home/a", "relative"), "/home/a/.local/state/omadows/desktop-icons.json");
});

test("an icon is remembered by its name, the two built-ins by their kind", () => {
  const [files, trash] = m.builtins("/home/a", "/t", false);
  assert.deepEqual([m.entryKey(files), m.entryKey(trash)], ["files", "trash"]);
  assert.equal(m.entryKey(m.entryFor({ name: "a.txt", path: "/d/a.txt", isDir: false })), "name:a.txt");
  assert.equal(m.entryKey(m.entryFor({ name: "a.desktop", path: "/d/a.desktop", isDir: false, executable: true })), "name:a.desktop");
  assert.equal(m.entryKey(m.entryFor({ name: "a.desktop", path: "/d/a.desktop", isDir: false })), "name:a.desktop", "a chmod keeps the place");
  // a file named like a built-in is not one
  assert.equal(m.entryKey(m.entryFor({ name: "files", path: "/d/files", isDir: true })), "name:files");
});

test("the grid holds as many cells as the area has room for, at least one", () => {
  assert.deepEqual(m.gridFor({ width: 800, height: 300 }, cell, 10), { cols: 8, rows: 2 });
  assert.deepEqual(m.gridFor({ width: 5, height: 5 }, cell, 10), { cols: 1, rows: 1 });
  assert.deepEqual(m.dropDelta(100, -30, cell), at(1, 0));
  assert.deepEqual(m.dropDelta(44, 51, cell), at(0, 1));
  assert.deepEqual(m.dropDelta(-46, -49, cell), at(-1, 0));
});

test("arrange: free positions, or the automatic order with auto arrange", () => {
  const keys = ["a", "b", "c", "d"];
  // nothing remembered: the automatic order (down, then right), the same as layout()
  assert.deepEqual(m.arrange(keys, {}, false, grid), [at(0, 0), at(0, 1), at(0, 2), at(1, 0)]);
  // remembered cells are used, the others take the first free cell in the automatic order
  assert.deepEqual(m.arrange(keys, { b: [3, 2], c: [0, 0] }, false, grid), [at(0, 1), at(3, 2), at(0, 0), at(0, 2)]);
  // auto arrange ignores the memory
  assert.deepEqual(m.arrange(keys, { b: [3, 2], c: [0, 0] }, true, grid), [at(0, 0), at(0, 1), at(0, 2), at(1, 0)]);
  assert.deepEqual(m.placeCells([at(1, 2)], cell, 10), [{ x: 100, y: 210, col: 1, row: 2 }]);
  assert.deepEqual(m.placeCells(m.arrange(keys, {}, true, grid), cell, 0).map((p) => [p.x, p.y]), m.layout(4, { width: 360, height: 300 }, cell, 0).map((p) => [p.x, p.y]));
});

test("arrange: two icons never share a cell", () => {
  // the same remembered cell twice (an edited file): the first keeps it, the other takes the nearest free one
  const cells = m.arrange(["a", "b"], { a: [1, 1], b: [1, 1] }, false, grid);
  assert.deepEqual(cells[0], at(1, 1));
  assert.deepEqual(cells[1], at(1, 0), "nearest free: same distance up, down, left, right -> the higher one");
  const all = m.arrange(["a", "b", "c", "d", "e", "f"], { a: [0, 0], b: [0, 0], c: [0, 0], d: [0, 0], e: [0, 0], f: [0, 0] }, false, grid);
  assert.equal(new Set(all.map((c) => c.col + "," + c.row)).size, 6);
});

test("arrange: a smaller screen re-fits what no longer fits, and the memory is not touched", () => {
  const stored = { a: [5, 0], b: [0, 0], c: [4, 2] };
  const small = m.arrange(["a", "b", "c"], stored, false, { cols: 2, rows: 3 });
  assert.deepEqual(small, [at(1, 0), at(0, 0), at(1, 2)], "a and c are the nearest free in-range cells; b is not displaced");
  assert.deepEqual(stored, { a: [5, 0], b: [0, 0], c: [4, 2] }, "the stored values are kept");
  // a bigger screen later restores them
  assert.deepEqual(m.arrange(["a", "b", "c"], stored, false, { cols: 8, rows: 3 }), [at(5, 0), at(0, 0), at(4, 2)]);
  // an icon with an in-range cell is never displaced by one that only wants it after a re-fit
  assert.deepEqual(m.arrange(["a", "b"], { a: [9, 0], b: [1, 0] }, false, { cols: 2, rows: 1 }), [at(0, 0), at(1, 0)]);
});

test("arrange: more icons than cells goes on past the last column", () => {
  const cells = m.arrange(["a", "b", "c"], { a: [0, 0] }, false, { cols: 1, rows: 2 });
  assert.deepEqual(cells, [at(0, 0), at(0, 1), at(1, 0)]);
  assert.deepEqual(m.nearestFree(at(0, 0), { "0,0": true, "0,1": true }, { cols: 1, rows: 2 }), at(1, 0));
});

test("nearestFree: by distance in cells, a target outside the grid is brought in first", () => {
  assert.deepEqual(m.nearestFree(at(1, 1), {}, grid), at(1, 1));
  assert.deepEqual(m.nearestFree(at(1, 1), { "1,1": true }, grid), at(1, 0));
  assert.deepEqual(m.nearestFree(at(1, 1), { "1,1": true, "1,0": true }, grid), at(0, 1), "same distance: the higher row first, then the left");
  assert.deepEqual(m.nearestFree(at(9, -4), {}, grid), at(3, 0));
  assert.deepEqual(m.nearestFree(at(0, 0), { "0,0": true, "0,1": true, "1,0": true }, grid), at(1, 1));
  assert.deepEqual(m.firstFree({ "0,0": true, "0,1": true, "0,2": true }, grid), at(1, 0));
});

test("drop: one icon to an empty cell, the others where they were drawn are remembered", () => {
  const keys = ["a", "b", "c"], placed = [at(0, 0), at(0, 1), at(0, 2)];
  const next = m.drop({}, keys, placed, ["a"], at(2, 1), grid);
  assert.deepEqual(next, { a: [2, 1], b: [0, 1], c: [0, 2] });
  // nothing moved, nothing remembered before: still a change (the others are remembered)... but a second identical drop is none
  assert.equal(m.drop(next, keys, placed.map((_, i) => at(...next[keys[i]])), ["a"], at(0, 0), grid), null);
});

test("drop: onto an occupied cell, the dropped icon takes the nearest free cell", () => {
  const keys = ["a", "b", "c"], placed = [at(0, 0), at(2, 1), at(1, 1)];
  const stored = { a: [0, 0], b: [2, 1], c: [1, 1] };
  // a is dropped on b (2,1): the nearest free cells are (2,0) and (3,1) and (2,2) at distance 1 -> the higher one, (2,0)
  const next = m.drop(stored, keys, placed, ["a"], at(2, 1), grid);
  assert.deepEqual(next.a, [2, 0]);
  assert.deepEqual([next.b, next.c], [[2, 1], [1, 1]], "the others do not move");
  // the cell it came from counts as free: dropped one cell onto a neighbour, it may come back to where it was (no change at all)
  assert.equal(m.drop({ a: [0, 0], b: [1, 0] }, ["a", "b"], [at(0, 0), at(1, 0)], ["a"], at(1, 0), grid), null);
  assert.equal(m.drop({ a: [0, 0], b: [1, 0] }, ["a", "b"], [at(0, 0), at(1, 0)], ["a"], at(0, 0), grid), null, "dropped where it was: no change");
});

test("drop: the selection moves as a group and keeps its shape, inside the grid", () => {
  const keys = ["a", "b", "c", "d"], placed = [at(0, 0), at(0, 1), at(2, 0), at(2, 2)];
  const stored = { a: [0, 0], b: [0, 1], c: [2, 0], d: [2, 2] };
  const next = m.drop(stored, keys, placed, ["a", "b"], at(1, 1), grid);
  assert.deepEqual([next.a, next.b], [[1, 1], [1, 2]]);
  // dropped far beyond the edge: the group is stopped by it, not squeezed
  const edge = m.drop(stored, keys, placed, ["a", "b"], at(9, 9), grid);
  assert.deepEqual([edge.a, edge.b], [[3, 1], [3, 2]]);
  assert.deepEqual(m.drop(stored, keys, placed, ["a", "b"], at(-5, -5), grid), null, "already at the top left");
  // a group onto occupied cells: a member that finds its cell taken goes to the nearest free one; no two share a cell
  const onto = m.drop(stored, keys, placed, ["a", "b"], at(2, 0), grid);
  assert.deepEqual(onto.c, [2, 0]);
  assert.deepEqual(onto.a, [1, 0], "(2,0) is c's: of the free cells next to it, the higher row, then the left one");
  assert.equal(new Set(keys.map((k) => onto[k].join(","))).size, 4);
});

test("renameKey: a renamed file keeps its place", () => {
  assert.deepEqual(m.renameKey({ "name:a": [2, 1], x: [0, 0] }, "name:a", "name:b", null), { "name:b": [2, 1], x: [0, 0] });
  assert.deepEqual(m.renameKey({}, "name:a", "name:b", at(3, 3)), { "name:b": [3, 3] }, "a place never remembered is remembered now");
  assert.equal(m.renameKey({}, "name:a", "name:b", null), null, "nothing to carry");
  assert.equal(m.renameKey({ "name:a": [1, 1] }, "name:a", "name:a", null), null);
});

test("pruneStored: what is gone from the desktop is forgotten", () => {
  assert.deepEqual(m.pruneStored({ files: [0, 0], "name:a": [1, 1], "name:gone": [2, 2] }, ["files", "name:a", "trash"]), { files: [0, 0], "name:a": [1, 1] });
  assert.deepEqual(m.pruneStored({ a: [0, 0] }, []), {});
});

test("screen sizes: one memory per width x height, a new size starts from nothing", () => {
  assert.equal(m.sizeKey(1920, 1080), "1920x1080");
  assert.equal(m.sizeKey(1920.4, 1079.6), "1920x1080", "rounded");
  for (const [w, h] of [[0, 0], [-1, 5], [NaN, 5], [undefined, undefined], [1e6, 5], ["a", 1]]) assert.equal(m.sizeKey(w, h), "", `${w}x${h}`);
  const layouts = { "1920x1080": { files: [1, 1] } };
  assert.deepEqual(m.layoutOf(layouts, "1920x1080"), { files: [1, 1] });
  assert.deepEqual(m.layoutOf(layouts, "2560x1440"), {}, "a size never seen: the automatic layout");
  assert.deepEqual(m.layoutOf(layouts, "__proto__"), {});
  assert.deepEqual(m.layoutOf(undefined, "1x1"), {});
  const next = m.withLayout(layouts, "2560x1440", { files: [0, 0] });
  assert.deepEqual(next, { "1920x1080": { files: [1, 1] }, "2560x1440": { files: [0, 0] } });
  assert.deepEqual(layouts, { "1920x1080": { files: [1, 1] } }, "the old one is not changed");
  assert.equal(m.withLayout(layouts, "", { a: [0, 0] }), layouts, "no size: nothing to remember it under");
  assert.equal(m.withLayout(layouts, "__proto__", { a: [0, 0] }), layouts);
  // switching back restores the earlier layout
  assert.deepEqual(m.layoutOf(m.withLayout(next, "1920x1080", { files: [1, 1] }), "1920x1080"), { files: [1, 1] });
});

test("what is gone, moved away or renamed is dealt with in every screen size", () => {
  const layouts = { "1920x1080": { files: [0, 0], "name:a": [1, 1], "name:gone": [2, 2] }, "1280x800": { "name:a": [0, 3], "name:gone": [0, 0] }, "800x600": { "name:gone": [1, 1] } };
  assert.deepEqual(m.pruneLayouts(layouts, ["files", "name:a"]), { "1920x1080": { files: [0, 0], "name:a": [1, 1] }, "1280x800": { "name:a": [0, 3] } }, "a size left empty is dropped");
  assert.deepEqual(m.forgetKeys(layouts, ["name:a", "files"]), { "1920x1080": { "name:gone": [2, 2] }, "1280x800": { "name:gone": [0, 0] }, "800x600": { "name:gone": [1, 1] } });
  const renamed = m.renameLayouts(layouts, "1920x1080", "name:a", "name:b", null);
  assert.deepEqual([renamed["1920x1080"]["name:b"], renamed["1280x800"]["name:b"]], [[1, 1], [0, 3]], "it keeps its place on every screen");
  assert.equal(renamed["1920x1080"]["name:a"], undefined);
  const fresh = m.renameLayouts({ "1280x800": {} }, "1920x1080", "name:a", "name:b", at(3, 3));
  assert.deepEqual(fresh["1920x1080"], { "name:b": [3, 3] }, "a place only drawn so far is remembered for the size it was drawn on");
  assert.deepEqual(fresh["1280x800"], {}, "and only there");
  assert.equal(m.renameLayouts({}, "1920x1080", "name:a", "name:b", null), null, "nothing to carry");
  assert.equal(m.renameLayouts({ "1x1": { "name:z": [0, 0] } }, "1920x1080", "name:a", "name:b", null), null);
});

test("the state file (version 2): round trip, sizes and keys sorted, and every kind of bad file is ignored", () => {
  const layouts = { "2560x1440": {}, "1920x1080": { "name:b": [1, 2], files: [0, 0] } };
  const text = m.serializeState(true, layouts);
  assert.deepEqual(JSON.parse(text), { version: 2, autoArrange: true, layouts: { "1920x1080": { files: [0, 0], "name:b": [1, 2] }, "2560x1440": {} } });
  assert.ok(text.endsWith("\n"));
  assert.ok(text.indexOf('"files"') < text.indexOf('"name:b"'), "keys sorted");
  assert.ok(text.indexOf("1920x1080") < text.indexOf("2560x1440"), "sizes sorted");
  assert.deepEqual(m.parseState(text), { autoArrange: true, layouts: { "1920x1080": { files: [0, 0], "name:b": [1, 2] }, "2560x1440": {} }, legacy: null });
  assert.equal(m.serializeState(false, {}), '{\n "version": 2,\n "autoArrange": false,\n "layouts": {}\n}\n');
  assert.deepEqual(JSON.parse(m.serializeState(false, { "bad size": { a: [0, 0] } })).layouts, {}, "a size that is not one is never written");
  const none = { autoArrange: false, layouts: {}, legacy: null };
  for (const bad of ["", "not json", "null", "[]", "42", '"x"', "{", '{"layouts": 5}', '{"layouts": []}', '{"cells": 5}', '{"cells": []}', undefined, null, "\u0000"]) assert.deepEqual(m.parseState(bad), none, String(bad));
  assert.deepEqual(m.parseState('{"autoArrange": "yes", "layouts": {}}'), none, "only true switches it on");
  // a bad size or entry is dropped, the good ones kept; keys that no icon could have are dropped
  const mixed = m.parseState(JSON.stringify({ layouts: {
    "1920x1080": { files: [1, 2], trash: [-1, 0], "name:a": [1.5, 0], "name:b": [1], "name:c": ["1", 2], "name:d": [1e9, 0], "name:e": [0, 0, 0], "name:ok": [4, 5],
      "": [0, 0], "name:": [0, 0], "__proto__": [0, 0], other: [0, 0] },
    "bad": { files: [0, 0] }, "0x5": { files: [0, 0] }, "1280x800": [], "800x600": 5, "1024x768": { files: [3, 3] } } }));
  assert.deepEqual(mixed.layouts, { "1920x1080": { files: [1, 2], "name:ok": [4, 5] }, "1280x800": {}, "800x600": {}, "1024x768": { files: [3, 3] } });
  assert.equal(Object.getPrototypeOf(mixed.layouts["1920x1080"]), Object.prototype);
  // a file with a huge number of entries in one size is not ours; so is one with too many sizes (the rest are ignored)
  const huge = {};
  for (let i = 0; i < 6000; i++) huge["name:" + i] = [0, 0];
  assert.deepEqual(m.parseState(JSON.stringify({ layouts: { "1920x1080": huge, "1280x800": { files: [0, 0] } } })).layouts, { "1920x1080": {}, "1280x800": { files: [0, 0] } });
  const many = {};
  for (let i = 1; i <= 100; i++) many[`${i}x${i}`] = { files: [0, 0] };
  assert.equal(Object.keys(m.parseState(JSON.stringify({ layouts: many })).layouts).length, 64);
});

test("the state file: version 1 (one memory for any screen) is read as legacy, to be filed under the size in use", () => {
  const v1 = '{ "version": 1, "autoArrange": true, "cells": { "files": [4, 1], "name:holiday.png": [0, 5], "name:bad": [-1, 0] } }';
  assert.deepEqual(m.parseState(v1), { autoArrange: true, layouts: {}, legacy: { files: [4, 1], "name:holiday.png": [0, 5] } });
  assert.equal(m.parseState('{"version":1,"autoArrange":false,"cells":{}}').legacy, null, "an empty old memory is nothing to migrate");
  // a version 2 file wins over a stray `cells`
  assert.deepEqual(m.parseState('{"version":2,"layouts":{"1x1":{"files":[1,1]}},"cells":{"files":[9,9]}}').layouts, { "1x1": { files: [1, 1] } });
  assert.equal(m.parseState('{"version":2,"layouts":{"1x1":{"files":[1,1]}},"cells":{"files":[9,9]}}').legacy, null);
  const huge = {};
  for (let i = 0; i < 6000; i++) huge["name:" + i] = [0, 0];
  assert.deepEqual(m.parseState(JSON.stringify({ cells: huge })), { autoArrange: false, layouts: {}, legacy: null });
  // the migration the service does: the old memory is the entry of the size in use, and the next write is version 2
  const state = m.parseState(v1);
  const migrated = m.withLayout(state.layouts, m.sizeKey(1920, 1080), state.legacy);
  assert.deepEqual(JSON.parse(m.serializeState(state.autoArrange, migrated)), { version: 2, autoArrange: true, layouts: { "1920x1080": { files: [4, 1], "name:holiday.png": [0, 5] } } });
});

test("two screen sizes keep their own layout, and switching back restores the first", () => {
  const keys = ["files", "trash", "name:a"];
  const small = m.gridFor({ width: 400, height: 300 }, cell, 10), big = m.gridFor({ width: 900, height: 600 }, cell, 10);
  let layouts = {};
  const at1 = m.sizeKey(400, 300), at2 = m.sizeKey(900, 600);
  // on the small screen (4 x 2 cells) a, which sits at (1, 0), is dropped two cells to the right
  let placed = m.arrange(keys, m.layoutOf(layouts, at1), false, small);
  layouts = m.withLayout(layouts, at1, m.drop(m.layoutOf(layouts, at1), keys, placed, ["name:a"], at(2, 0), small));
  // the big screen has nothing remembered: the automatic order, whatever the small one holds
  assert.deepEqual(m.arrange(keys, m.layoutOf(layouts, at2), false, big), m.arrange(keys, {}, true, big));
  // a is moved there
  placed = m.arrange(keys, m.layoutOf(layouts, at2), false, big);
  layouts = m.withLayout(layouts, at2, m.drop(m.layoutOf(layouts, at2), keys, placed, ["name:a"], at(5, 4), big));
  assert.deepEqual(m.layoutOf(layouts, at2)["name:a"], [5, 4], "(9 x 5 cells: held inside the grid)");
  // back to the small one: its own places, as left
  assert.deepEqual(m.layoutOf(layouts, at1)["name:a"], [3, 0]);
  assert.deepEqual(m.arrange(keys, m.layoutOf(layouts, at1), false, small)[2], at(3, 0));
});

test("the icons go on the leftmost monitor, then the topmost, whatever has the focus", () => {
  assert.equal(m.primaryScreen([]), -1);
  assert.equal(m.primaryScreen(undefined), -1);
  assert.equal(m.primaryScreen([{ x: 1920, y: 0 }, { x: 0, y: 0 }]), 1);
  assert.equal(m.primaryScreen([{ x: 0, y: 100 }, { x: 0, y: 0 }]), 1);
  assert.equal(m.primaryScreen([{ x: 0, y: 0 }]), 0);
});

test("the room bars take, from hyprctl's reserved", () => {
  assert.deepEqual(m.reservedOf({ reserved: [0, 30, 0, 48] }), { left: 0, top: 30, right: 0, bottom: 48 });
  assert.deepEqual(m.reservedOf({}), { left: 0, top: 0, right: 0, bottom: 0 });
  assert.deepEqual(m.reservedOf({ reserved: [-1, "x"] }), { left: 0, top: 0, right: 0, bottom: 0 });
});

test("New folder: the first free name", () => {
  assert.equal(m.uniqueName([], "New folder"), "New folder");
  assert.equal(m.uniqueName(["New folder"], "New folder"), "New folder (2)");
  assert.equal(m.uniqueName(["New folder", "New folder (2)", "New folder (4)"], "New folder"), "New folder (3)");
  assert.equal(m.uniqueName(["new folder"], "New folder"), "New folder", "names differ by case on Linux");
  assert.equal(m.uniqueName(["New folder"]), "New folder (2)");
});

test("a name a file can have", () => {
  for (const ok of ["a", "New folder (2)", "é", ".hidden", "a.b"]) assert.ok(m.validName(ok), ok);
  for (const bad of ["", "   ", ".", "..", "a/b", "a\0b", "x".repeat(256), "é".repeat(128)]) assert.ok(!m.validName(bad), JSON.stringify(bad));
  assert.ok(m.validName("x".repeat(255)));
});

test("the right-click menu of the empty desktop", () => {
  const menu = m.desktopMenu(false);
  const ids = [];
  for (const item of menu) { if (item.id) ids.push(item.id); for (const c of item.children || []) ids.push(c.id); }
  assert.deepEqual(ids, ["auto-arrange", "refresh", "new-folder", "terminal", "personalize"]);
  assert.ok(menu.every((i) => i.separator || i.key), "every item has a string key");
  // "Auto arrange icons" is the one switch, and shows how it stands
  assert.deepEqual(menu.filter((i) => "checked" in i).map((i) => [i.id, i.checked]), [["auto-arrange", false]]);
  assert.equal(m.desktopMenu(true)[0].checked, true);
  assert.equal(m.desktopMenu()[0].checked, false);
});

test("the right-click menu of an icon", () => {
  const [files, trash] = m.builtins("/home/a", "/t", false);
  const dir = m.entryFor({ name: "A", path: "/d/A", isDir: true });
  const file = m.entryFor({ name: "b.txt", path: "/d/b.txt", isDir: false });
  const ids = (list) => m.iconMenu(list).filter((i) => i.id).map((i) => i.id);
  assert.deepEqual(ids([files]), ["open"]);
  assert.deepEqual(ids([trash]), ["open"]);
  assert.deepEqual(ids([dir]), ["open", "rename", "delete"]);
  assert.deepEqual(ids([dir, file]), ["open", "delete"], "no rename of several");
  assert.deepEqual(ids([dir, files]), ["open"], "a built-in in the selection takes delete away");
});

const ctx = (extra) => ({ home: "/home/a", desktopDir: "/home/a/Desktop", trashDir: "/home/a/.local/share/Trash/files", entries: [], ...extra });

test("argv: opening goes through omarchy-launch-app, with the path as one element", () => {
  const dir = m.entryFor({ name: "A b; rm -rf ~", path: "/d/A b; rm -rf ~", isDir: true });
  assert.deepEqual(m.argvFor("open", ctx({ entries: [dir] })), ["omarchy-launch-app", "--", "gio", "open", "/d/A b; rm -rf ~"]);
  const app = m.entryFor({ name: "x.desktop", path: "/d/x.desktop", isDir: false, executable: true });
  assert.deepEqual(m.argvFor("open", ctx({ entries: [app] })), ["omarchy-launch-app", "--", "gio", "launch", "/d/x.desktop"]);
  const plain = m.entryFor({ name: "x.desktop", path: "/d/x.desktop", isDir: false });
  assert.deepEqual(m.argvFor("open", ctx({ entries: [plain] })), ["omarchy-launch-app", "--", "gio", "open", "/d/x.desktop"], "never gio launch");
  const [files, trash] = m.builtins("/home/a", "/home/a/.local/share/Trash/files", false);
  assert.deepEqual(m.argvFor("open", ctx({ entries: [files] })), ["omarchy-launch-app", "--", "gio", "open", "/home/a"]);
  assert.deepEqual(m.argvFor("open", ctx({ entries: [trash] })), ["omarchy-launch-app", "--", "gio", "open", "/home/a/.local/share/Trash/files"]);
  assert.equal(m.argvFor("open", ctx({ entries: [dir, app] })), null, "one at a time");
  assert.equal(m.argvFor("open", ctx({ entries: [{ kind: "file", path: "relative" }] })), null, "a relative path is refused");
  assert.equal(m.argvFor("open", ctx({ entries: [{ kind: "file", path: "/a\nb" }] })), null);
});

test("argv: delete moves to the trash, never a built-in", () => {
  const a = m.entryFor({ name: "a", path: "/d/a", isDir: false });
  const b = m.entryFor({ name: "-b", path: "/d/-b", isDir: false });
  assert.deepEqual(m.argvFor("delete", ctx({ entries: [a, b] })), ["gio", "trash", "/d/a", "/d/-b"]);
  assert.equal(m.argvFor("delete", ctx({ entries: m.builtins("/h", "/t", false) })), null);
  assert.equal(m.argvFor("delete", ctx({ entries: [a, m.builtins("/h", "/t", false)[0]] })), null);
  assert.equal(m.argvFor("delete", ctx({ entries: [] })), null);
});

test("argv: rename, new folder, terminal, personalize", () => {
  const a = m.entryFor({ name: "a", path: "/d/a", isDir: false });
  assert.deepEqual(m.argvFor("rename", ctx({ entries: [a], name: "new name" })), ["mv", "-T", "--update=none-fail", "--", "/d/a", "/d/new name"]);
  // a name that starts with "-" is an operand after "--" and an absolute path: never an option (gio rename takes no "--")
  assert.deepEqual(m.argvFor("rename", ctx({ entries: [a], name: "-rf" })), ["mv", "-T", "--update=none-fail", "--", "/d/a", "/d/-rf"]);
  assert.equal(m.argvFor("rename", ctx({ entries: [a], name: ".." })), null);
  assert.equal(m.argvFor("rename", ctx({ entries: [a], name: "x/y" })), null);
  assert.equal(m.argvFor("rename", ctx({ entries: [a], name: "" })), null);
  assert.equal(m.argvFor("rename", ctx({ entries: m.builtins("/h", "/t", false).slice(0, 1), name: "x" })), null);
  assert.deepEqual(m.argvFor("mkdir-desktop", ctx()), ["mkdir", "-p", "--", "/home/a/Desktop"]);
  assert.deepEqual(m.argvFor("mkdir", ctx({ path: "/home/a/Desktop/New folder" })), ["mkdir", "--", "/home/a/Desktop/New folder"]);
  assert.equal(m.argvFor("mkdir", ctx({ path: "New folder" })), null);
  assert.deepEqual(m.argvFor("terminal", ctx({ desktopExists: true })), ["omarchy-launch-terminal", "--dir=/home/a/Desktop"]);
  assert.deepEqual(m.argvFor("terminal", ctx({ desktopExists: false })), ["omarchy-launch-terminal", "--dir=/home/a"], "no desktop folder yet: the home folder");
  assert.deepEqual(m.argvFor("terminal", ctx()), ["omarchy-launch-terminal", "--dir=/home/a"]);
  assert.deepEqual(m.argvFor("terminal", ctx({ desktopExists: true, desktopDir: "nope" })), ["omarchy-launch-terminal", "--dir=/home/a"]);
  assert.deepEqual(m.argvFor("personalize", ctx()), ["omarchy-menu", "summon", "appearance"]);
  const wallpaper = m.argvFor("wallpaper", ctx());
  assert.deepEqual(wallpaper.slice(0, 4), ["omarchy-shell", "shell", "summon", "omarchy.image-picker"]);
  assert.equal(JSON.parse(wallpaper[4]).source, "backgrounds");
  assert.equal(m.argvFor("nonsense", ctx()), null);
});

test("icon themes: the desktop's own, then AdwaitaLegacy, Adwaita, hicolor, each in every icon folder", () => {
  assert.equal(m.themeFromGsettings("'Omadows-Win11-dark'\n"), "Omadows-Win11-dark");
  assert.equal(m.themeFromGsettings("''"), "");
  assert.equal(m.themeFromGsettings("'../evil'"), "");
  assert.equal(m.themeFromGsettings(""), "");
  assert.deepEqual(m.iconThemes("Papirus"), ["Papirus", "AdwaitaLegacy", "Adwaita", "hicolor"]);
  assert.deepEqual(m.iconThemes("Adwaita"), ["Adwaita", "AdwaitaLegacy", "hicolor"]);
  assert.deepEqual(m.iconThemes(""), ["AdwaitaLegacy", "Adwaita", "hicolor"]);
  assert.deepEqual(m.iconDirs(["A", "B"], ["/h/.icons", "/usr/share/icons/", "rel"]), ["/h/.icons/A", "/usr/share/icons/A", "/h/.icons/B", "/usr/share/icons/B"]);
});

test("the icon search is an argv, with every wanted name once", () => {
  const names = m.wantedIcons();
  assert.equal(new Set(names).size, names.length);
  for (const n of ["folder", "user-trash", "user-trash-full", "text-x-generic", "image-x-generic", "application-pdf"]) assert.ok(names.includes(n), n);
  const argv = m.findArgv(["/a b", "/c"], ["x", "y"]);
  assert.deepEqual(argv, ["find", "-L", "/a b", "/c", "-type", "f", "(", "-name", "x.svg", "-o", "-name", "x.png", "-o", "-name", "y.svg", "-o", "-name", "y.png", ")"]);
});

test("the best file for each icon: the first theme that has it, svg over png, the biggest png", () => {
  const dirs = ["/h/icons/Win", "/usr/share/icons/Adwaita", "/usr/share/icons/hicolor"];
  const lines = [
    "/usr/share/icons/Adwaita/scalable/places/folder.svg",
    "/h/icons/Win/places/48/folder.png",
    "/h/icons/Win/places/96/folder.png",
    "/usr/share/icons/hicolor/48x48/mimetypes/text-x-generic.png",
    "/usr/share/icons/hicolor/256x256/mimetypes/text-x-generic.png",
    "/usr/share/icons/Adwaita/scalable/mimetypes/text-x-generic.svg",
    "/usr/share/icons/Adwaita/48x48/mimetypes/text-x-generic.png",
    "/elsewhere/folder.svg",
    "not a path", "",
  ].join("\n");
  const got = m.pickIcons(lines, dirs);
  assert.equal(got.folder, "/h/icons/Win/places/96/folder.png", "the user's theme wins over a better file of a later one");
  assert.equal(got["text-x-generic"], "/usr/share/icons/Adwaita/scalable/mimetypes/text-x-generic.svg");
  assert.deepEqual(Object.keys(got).sort(), ["folder", "text-x-generic"]);
  const sized = m.pickIcons(["/t/Win/places/16/f.svg", "/t/Win/places/scalable/f.svg", "/t/Win/places/48/f.svg"].join("\n"), ["/t/Win"]);
  assert.equal(sized.f, "/t/Win/places/scalable/f.svg");
  assert.equal(m.pickIcons(["/t/Win/places/16/f.svg", "/t/Win/places/48/f.svg"].join("\n"), ["/t/Win"]).f, "/t/Win/places/48/f.svg");
  assert.deepEqual(m.pickIcons("", dirs), {});
});

test("a .desktop file runs only when it is executable: otherwise it is a plain file under its real name", () => {
  const disguised = m.entryFor({ name: "invoice.desktop", path: "/d/invoice.desktop", isDir: false, executable: false });
  assert.deepEqual([disguised.kind, disguised.label], ["file", "invoice.desktop"]);
  assert.equal(disguised.icons[0], "text-x-generic", "not the Icon= of the file");
  assert.equal(m.entryFor({ name: "invoice.desktop", path: "/d/invoice.desktop", isDir: false }).kind, "file", "unknown: not a launcher");
  assert.equal(m.entryFor({ name: "a.desktop", path: "/d/a.desktop", isDir: false, executable: "yes" }).kind, "file", "only true counts");
  const real = m.entryFor({ name: "term.desktop", path: "/d/term.desktop", isDir: false, executable: true });
  assert.deepEqual([real.kind, real.label], ["launcher", "term"]);
  assert.equal(m.entryFor({ name: "x.desktop", path: "/d/x.desktop", isDir: true, executable: true }).kind, "dir");
  // the entries of a folder: only the probe's executable paths are launchers
  const list = m.desktopEntries(
    [{ name: "invoice.desktop", path: "/d/invoice.desktop", isDir: false }, { name: "term.desktop", path: "/d/term.desktop", isDir: false }],
    "/d", m.toSet(["/d/term.desktop"]));
  assert.deepEqual(list.map((e) => [e.label, e.kind]), [["invoice.desktop", "file"], ["term", "launcher"]]);
  // the re-check at the double click: an argv of test, exit 0 for an executable regular file
  assert.deepEqual(m.argvFor("check-exec", ctx({ entries: [real] })), ["test", "-f", "/d/term.desktop", "-a", "-x", "/d/term.desktop"]);
  assert.equal(m.argvFor("check-exec", ctx({ entries: [{ path: "rel" }] })), null);
});

test("the probes are argv lists, and their output is read NUL by NUL", () => {
  assert.deepEqual(m.executablesArgv("/d x"), ["find", "-L", "/d x", "-maxdepth", "1", "-type", "f", "-name", "*.desktop", "-executable", "-print0"]);
  assert.deepEqual(m.existsArgv(["/a", "rel", "/b"]), ["find", "-L", "/a", "/b", "-maxdepth", "0", "-type", "d", "-print0"]);
  assert.deepEqual(m.parseNulList("/d/a\0/d/b\nc\0\0junk\0"), ["/d/a", "/d/b\nc"], "a newline in a name is part of the name");
  assert.deepEqual(m.parseNulList(""), []);
});

test("a list from another folder is never trusted (Qt shows the working directory for a folder that is empty or missing)", () => {
  const home = [{ name: "notes.txt", path: "/home/a/notes.txt", isDir: false }, { name: "Desktop", path: "/home/a/Desktop", isDir: true }];
  assert.deepEqual(m.desktopEntries(home, "/home/a/Desktop", {}), [], "the home folder's files are not the desktop's");
  assert.deepEqual(m.desktopEntries(home, "", {}), [], "no desktop folder resolved yet");
  const mixed = home.concat([{ name: "x", path: "/home/a/Desktop/x", isDir: false }, { name: "y", path: "/home/a/Desktop/sub/y", isDir: false }]);
  assert.deepEqual(m.desktopEntries(mixed, "/home/a/Desktop", {}).map((e) => e.path), ["/home/a/Desktop/x"], "direct children only");
  // the trash
  const t = "/home/a/.local/share/Trash/files";
  assert.equal(m.trashHasEntries(t + "/old.txt", t, true), true);
  assert.equal(m.trashHasEntries("/home/a/notes.txt", t, true), false, "a list of the home folder is not a full trash");
  assert.equal(m.trashHasEntries(t + "/old.txt", t, false), false, "no trash folder: empty");
  assert.equal(m.trashHasEntries("", t, true), false);
  assert.equal(m.parentOf("/a/b/c"), "/a/b");
  assert.equal(m.parentOf("/a"), "");
});

test("the same list does not rebuild the icons (a rename would be lost)", () => {
  const e = (name, isDir) => m.entryFor({ name, path: "/d/" + name, isDir });
  assert.equal(m.sameEntries([e("a"), e("b", true)], [e("a"), e("b", true)]), true);
  assert.equal(m.sameEntries([e("a")], [e("a"), e("b")]), false);
  assert.equal(m.sameEntries([e("a")], [e("b")]), false);
  assert.equal(m.sameEntries(m.builtins("/h", "/t", false), m.builtins("/h", "/t", true)), false, "the trash icon changed");
  assert.equal(m.sameEntries(m.builtins("/h", "/t", true), m.builtins("/h", "/t", true)), true);
});

test("Omarchy's video wallpaper layer: only its own namespace opening re-stacks our surface", () => {
  assert.equal(m.coversIcons("openlayer", "omarchy-background"), true);
  assert.equal(m.coversIcons("openlayer", "omarchy-background\n"), true);
  assert.equal(m.coversIcons("closelayer", "omarchy-background"), false);
  assert.equal(m.coversIcons("openlayer", "omadows-desktop"), false, "our own layer opening must not loop");
  assert.equal(m.coversIcons("openlayer", "omarchy-background-x"), false);
  assert.equal(m.coversIcons("openlayer", undefined), false);
});

// ---- dropping onto an icon

const D = "/home/a/Desktop";
const real = (name, isDir = false) => m.entryFor({ name, path: `${D}/${name}`, isDir });
const [filesEntry, trashEntry] = m.builtins("/home/a", "/home/a/.local/share/Trash/files", false);

test("cellAt: the cell under a point of the icon area", () => {
  assert.deepEqual(m.cellAt({ x: 10, y: 10 }, cell, 10), at(0, 0));
  assert.deepEqual(m.cellAt({ x: 99.9, y: 109.9 }, cell, 10), at(0, 0));
  assert.deepEqual(m.cellAt({ x: 100, y: 110 }, cell, 10), at(1, 1));
  assert.deepEqual(m.cellAt({ x: 5, y: 5 }, cell, 10), at(-1, -1), "the margin is outside any cell");
  assert.equal(m.indexAtCell([at(0, 0), at(1, 0)], 1, 0), 1);
  assert.equal(m.indexAtCell([at(0, 0)], 3, 3), -1);
});

test("canMoveInto: real files into a real folder, never into themselves or a built-in", () => {
  const photos = real("Photos", true), a = real("a.txt"), dash = real("-rf");
  assert.equal(m.canMoveInto(a, photos), true);
  assert.equal(m.canMoveInto(dash, photos), true, "a leading dash is a name, not an option");
  assert.equal(m.canMoveInto(photos, photos), false, "a folder into itself");
  // into one of its own descendants (a folder of the desktop, or a path that reaches into it)
  assert.equal(m.canMoveInto(photos, m.entryFor({ name: "Sub", path: `${D}/Photos/Sub`, isDir: true })), false);
  assert.equal(m.canMoveInto(photos, m.entryFor({ name: "Photos2", path: `${D}/Photos2`, isDir: true })), true, "a longer name is not a descendant");
  assert.equal(m.canMoveInto(a, real("b.txt")), false, "a file takes nothing in");
  assert.equal(m.canMoveInto(a, m.entryFor({ name: "x.desktop", path: `${D}/x.desktop`, isDir: false, executable: true })), false, "nor a launcher");
  assert.equal(m.canMoveInto(filesEntry, photos), false, "Files is not a file");
  assert.equal(m.canMoveInto(trashEntry, photos), false);
  assert.equal(m.canMoveInto(a, filesEntry), false);
  assert.equal(m.canMoveInto(a, trashEntry), false);
  assert.equal(m.canMoveInto(m.entryFor({ name: "Photos", path: `${D}/Photos/Photos`, isDir: false }), photos), false, "already in it");
  assert.equal(m.canMoveInto(m.entryFor({ name: "a", path: "relative/a", isDir: false }), photos), false);
  assert.equal(m.canMoveInto(m.entryFor({ name: "a\nb", path: `${D}/a\nb`, isDir: false }), photos), false);
  assert.equal(m.canMoveInto(null, photos), false);
});

test("argv: a move is mv with no clobber, the folder as -t, -- before the operand, absolute paths", () => {
  const photos = real("Photos", true), dash = real("-rf"), spaced = real("my file.txt");
  assert.deepEqual(m.argvFor("move", ctx({ entries: [dash], target: photos })), ["mv", "--update=none-fail", "-t", `${D}/Photos`, "--", `${D}/-rf`]);
  assert.deepEqual(m.argvFor("move", ctx({ entries: [spaced], target: photos })), ["mv", "--update=none-fail", "-t", `${D}/Photos`, "--", `${D}/my file.txt`], "one element each, no shell");
  // the free-name check: exit 0 only when nothing of that name (not even a dangling link) is in the folder
  assert.deepEqual(m.argvFor("move-free", ctx({ entries: [dash], target: photos })), ["test", "!", "-e", `${D}/Photos/-rf`, "-a", "!", "-L", `${D}/Photos/-rf`]);
  // a link is an entry like another: moved as it is (mv does not follow it), never dereferenced by the argv
  const link = m.entryFor({ name: "lnk", path: `${D}/lnk`, isDir: false });
  assert.deepEqual(m.argvFor("move", ctx({ entries: [link], target: photos })).slice(0, 2), ["mv", "--update=none-fail"]);
  for (const action of ["move", "move-free"]) {
    assert.equal(m.argvFor(action, ctx({ entries: [photos], target: photos })), null, action + ": into itself");
    assert.equal(m.argvFor(action, ctx({ entries: [filesEntry], target: photos })), null, action + ": Files");
    assert.equal(m.argvFor(action, ctx({ entries: [trashEntry], target: photos })), null, action + ": Trash");
    assert.equal(m.argvFor(action, ctx({ entries: [dash], target: filesEntry })), null, action + ": into Files");
    assert.equal(m.argvFor(action, ctx({ entries: [dash], target: real("t.txt") })), null, action + ": into a file");
    assert.equal(m.argvFor(action, ctx({ entries: [dash, spaced], target: photos })), null, action + ": one at a time");
    assert.equal(m.argvFor(action, ctx({ entries: [dash] })), null, action + ": no target");
  }
});

test("dropAction: only a folder of the desktop and the Trash take a drop; anything else repositions", () => {
  const photos = real("Photos", true), a = real("a.txt"), b = real("b.txt"), app = m.entryFor({ name: "x.desktop", path: `${D}/x.desktop`, isDir: false, executable: true });
  const entries = [filesEntry, trashEntry, photos, a, b, app];
  const cells = entries.map((_, i) => at(0, i));
  const big = { cols: 6, rows: 8 };
  const onto = (i, moved) => m.dropAction(entries, cells, moved, cells[i] || at(5, 5), big);
  assert.deepEqual(onto(2, [a]), { kind: "into", target: photos, items: [a] });
  assert.deepEqual(onto(2, [a, b]), { kind: "into", target: photos, items: [a, b] }, "the whole selection");
  assert.deepEqual(onto(1, [a, b]), { kind: "trash", items: [a, b] });
  assert.deepEqual(onto(0, [a]), { kind: "place" }, "Files is a place to drop, not a destination");
  assert.deepEqual(onto(4, [a]), { kind: "place" }, "a file");
  assert.deepEqual(onto(5, [a]), { kind: "place" }, "a launcher");
  assert.deepEqual(onto(9, [a]), { kind: "place" }, "an empty cell");
  assert.deepEqual(onto(3, [a]), { kind: "place" }, "one of the dragged icons: where it came from");
  assert.deepEqual(m.dropAction(entries, cells, [a], at(-1, -1), big), { kind: "place" }, "off the grid");
  // the folder itself dragged onto its own cell, or in a selection with a file: it is not a target for itself, and never moves into itself
  assert.deepEqual(onto(2, [photos]), { kind: "place" });
  assert.deepEqual(onto(2, [photos, a]), { kind: "place" }, "the target is one of the dragged: a reposition");
  // Files and Trash never move: dragged onto a folder they stay, the files in the group move
  assert.deepEqual(onto(2, [filesEntry, a]), { kind: "into", target: photos, items: [a] });
  assert.deepEqual(onto(2, [filesEntry, trashEntry]), { kind: "none" });
  assert.deepEqual(onto(1, [filesEntry, a]), { kind: "trash", items: [a] }, "Files is never trashed");
  assert.deepEqual(onto(1, [filesEntry]), { kind: "none" });
  // a folder dropped onto a folder that lies inside it is refused (cannot happen with desktop icons, but the rule is the model's)
  const inner = m.entryFor({ name: "Sub", path: `${D}/Photos/Sub`, isDir: true });
  assert.deepEqual(m.dropAction([photos, inner], [at(0, 0), at(1, 0)], [photos], at(1, 0), big), { kind: "none" });
});

test("dropAction: only what is visible takes a drop (overflow icons, a pointer past the edge)", () => {
  // 2 columns x 2 rows = 4 visible cells; 6 icons: the last two carry on in column 2, past the screen
  const g = { cols: 2, rows: 2 };
  const photos = real("Photos", true), a = real("a.txt"), b = real("b.txt"), hidden = real("Hidden", true);
  const entries = [filesEntry, trashEntry, a, b, photos, hidden];
  const keys = entries.map(m.entryKey);
  const cells = m.arrange(keys, {}, false, g);
  assert.deepEqual(cells[4], at(2, 0), "Photos is in the overflow, off the screen");
  assert.deepEqual(cells[5], at(2, 1));
  // a pointer past the right edge (a monitor to the right: the surface keeps getting the pointer) lands on the overflow cell of a folder
  assert.deepEqual(m.dropAction(entries, cells, [a], at(2, 0), g), { kind: "place" }, "the folder is not on screen: no move");
  assert.deepEqual(m.dropAction(entries, cells, [a], at(2, 1), g), { kind: "place" });
  assert.deepEqual(m.dropAction(entries, cells, [a], at(40, 0), g), { kind: "place" }, "far past the edge");
  assert.deepEqual(m.dropAction(entries, cells, [a], at(0, 9), g), { kind: "place" }, "past the bottom");
  assert.deepEqual(m.dropAction(entries, cells, [a], at(-3, 0), g), { kind: "place" }, "past the left edge");
  // the same drop with the folder on screen still moves, and the Trash too
  const shown = [filesEntry, trashEntry, photos, a];
  const shownCells = m.arrange(shown.map(m.entryKey), {}, false, g);
  assert.equal(m.dropAction(shown, shownCells, [a], shownCells[2], g).kind, "into");
  assert.equal(m.dropAction(shown, shownCells, [a], shownCells[1], g).kind, "trash");
  assert.deepEqual(m.dropAction(shown, shownCells, [a], shownCells[2], undefined), { kind: "place" }, "no grid, nothing is visible");
  // a plan for such a drop is a plain landing inside the grid
  const plan = m.planDrop(entries, keys, cells, [a], at(2, 0), at(2, 0), g);
  assert.equal(plan.action.kind, "place");
  const land = plan.landing["name:a.txt"];
  assert.ok(m.inGrid(land.col, land.row, g), "the hint is never drawn off screen");
  // the other overflow case: a dragged icon dropped far past the edge is held inside the grid
  const far = m.planDrop(entries, keys, cells, [b], at(9, 0), at(9, 0), g);
  assert.ok(m.inGrid(far.landing["name:b.txt"].col, far.landing["name:b.txt"].row, g));
});

test("the disk check: stat prints the device of the file and of the folder, and only the same device moves", () => {
  const photos = real("Photos", true), a = real("a.txt"), dash = real("-rf");
  assert.deepEqual(m.argvFor("move-device", ctx({ entries: [dash], target: photos })), ["stat", "-c", "%d", "--", `${D}/-rf`, `${D}/Photos/.`],
    "the folder as `/.`: a link to a folder is followed, as mv -t does; the file itself is not");
  for (const bad of [{ entries: [photos], target: photos }, { entries: [filesEntry], target: photos }, { entries: [a, dash], target: photos }, { entries: [a] }, { entries: [a], target: real("t.txt") }])
    assert.equal(m.argvFor("move-device", ctx(bad)), null);
  assert.equal(m.deviceVerdict("2049\n2049\n"), "same");
  assert.equal(m.deviceVerdict("2049\n45\n"), "different", "a folder on another disk (a mount, a link to one): refused");
  assert.equal(m.deviceVerdict("2049\n"), "unknown", "stat failed on one of them");
  assert.equal(m.deviceVerdict(""), "unknown");
  assert.equal(m.deviceVerdict(undefined), "unknown");
  assert.equal(m.deviceVerdict("2049\n2049\n2049\n"), "unknown");
  assert.equal(m.deviceVerdict("2049\nstat: no such file\n"), "unknown", "never trust text that is not two numbers");
  assert.equal(m.deviceVerdict("12abc\n12abc\n"), "unknown");
});

test("planDrop: where each icon lands, or what the drop hits instead", () => {
  const photos = real("Photos", true), a = real("a.txt"), b = real("b.txt");
  const entries = [filesEntry, photos, a, b], keys = entries.map(m.entryKey);
  const placed = [at(0, 0), at(1, 0), at(0, 1), at(2, 2)];
  const plan = m.planDrop(entries, keys, placed, [a], at(3, 0), at(3, -1), grid);
  assert.deepEqual(plan.action, { kind: "place" });
  assert.deepEqual(plan.landing, { "name:a.txt": at(3, 0) }, "the cell it lands in, the nearest free one");
  // dropped on a taken cell: the hint shows the free cell it will really take
  const taken = m.planDrop(entries, keys, placed, [a], at(2, 2), at(2, 1), grid);
  assert.deepEqual(taken.landing["name:a.txt"], at(2, 1), "(2,2) is b's: the nearest free one, the higher row first");
  const into = m.planDrop(entries, keys, placed, [a, b], at(1, 0), at(1, -1), grid);
  assert.equal(into.action.kind, "into");
  assert.deepEqual(into.landing, {}, "nothing is outlined: the folder is");
  assert.equal(into.action.target.path, `${D}/Photos`);
  // the plan's landing is what drop remembers
  const next = m.drop({}, keys, placed, ["name:a.txt"], at(3, -1), grid);
  assert.deepEqual(next["name:a.txt"], [plan.landing["name:a.txt"].col, plan.landing["name:a.txt"].row]);
  assert.deepEqual(m.landing(keys, placed, ["name:a.txt"], at(0, 0), grid), { "name:a.txt": at(0, 1) });
});
