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

test("selection: a click selects one, Ctrl toggles, a click inside a selection keeps it for the menu", () => {
  assert.deepEqual(m.clickSelection([], "a", false), ["a"]);
  assert.deepEqual(m.clickSelection(["a", "b"], "c", false), ["c"]);
  assert.deepEqual(m.clickSelection(["a"], "b", true), ["a", "b"]);
  assert.deepEqual(m.clickSelection(["a", "b"], "a", true), ["b"]);
  assert.deepEqual(m.menuSelection(["a", "b"], "b"), ["a", "b"]);
  assert.deepEqual(m.menuSelection(["a", "b"], "c"), ["c"]);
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
  const menu = m.desktopMenu();
  const ids = [];
  for (const item of menu) { if (item.id) ids.push(item.id); for (const c of item.children || []) ids.push(c.id); }
  assert.deepEqual(ids, ["refresh", "new-folder", "terminal", "personalize"]);
  assert.ok(menu.every((i) => i.separator || i.key), "every item has a string key");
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
