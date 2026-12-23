// What the desktop icons decide, with no Quickshell or QML in it, so the same file loads in the shell and under Node
// (tests/desktop_model.test.js): which folder is the desktop, what an icon is called and shows, where each icon sits in the
// grid, what a new folder is named, what each menu offers, and the exact argv of every command the plugin runs. No command
// is ever built as a shell string: each is an argv list, and a path or name is one element of it.

var NEW_FOLDER = "New folder";
var MAX_NAME_BYTES = 255;

// ---------------------------------------------------------------- the desktop folder

// The folder whose files are drawn: what `xdg-user-dir DESKTOP` printed, unless that is empty, not absolute, or the home folder
// itself (Omarchy's user-dirs.dirs points DESKTOP at $HOME, which would draw every file of the home folder), then ~/Desktop.
function resolveDesktopDir(printed, home) {
  var h = trimSlash(String(home || ""));
  var p = trimSlash(String(printed || "").replace(/^\s+|\s+$/g, ""));
  if (p.charAt(0) !== "/" || p === h) return h + "/Desktop";
  return p;
}

function trimSlash(path) {
  var p = String(path);
  while (p.length > 1 && p.charAt(p.length - 1) === "/") p = p.slice(0, -1);
  return p === "/" ? "" : p;
}

function parentOf(path) {
  var p = String(path);
  var cut = p.lastIndexOf("/");
  return cut <= 0 ? "" : p.slice(0, cut);
}

// Where Omarchy's trash keeps its files (the folder to open and to watch: gio has no handler for trash:///).
function trashDir(home, xdgDataHome) {
  var data = String(xdgDataHome || "");
  return (data.charAt(0) === "/" ? trimSlash(data) : trimSlash(home) + "/.local/share") + "/Trash/files";
}

// ---------------------------------------------------------------- the icons

function isSafePath(path) {
  var p = String(path || "");
  return p.charAt(0) === "/" && p.indexOf("\0") < 0 && p.indexOf("\n") < 0;
}

function baseName(path) {
  var p = String(path);
  return p.slice(p.lastIndexOf("/") + 1);
}

// Qt's FolderListModel shows the current folder (the shell's working directory) when its `folder` is empty, unset or missing, so a
// list is never trusted for what it says it is: only entries whose parent really is `dir` count (the desktop's are drawn and
// renamed and deleted, so a stray list of the home folder must never get on the desktop).
function desktopEntries(raw, dir, executables) {
  var set = executables || {};
  var out = [];
  (raw || []).forEach(function (file) {
    if (dir === "" || parentOf(file.path) !== dir) return;
    out.push(entryFor({ name: file.name, path: file.path, isDir: file.isDir, executable: set[file.path] === true }));
  });
  return sortEntries(out);
}

// Whether two entry lists would draw the same (so that an unchanged list does not rebuild every icon, which would drop a rename).
function sameEntries(a, b) {
  if (a.length !== b.length) return false;
  for (var i = 0; i < a.length; i++)
    if (a[i].path !== b[i].path || a[i].kind !== b[i].kind || a[i].label !== b[i].label || a[i].icons[0] !== b[i].icons[0]) return false;
  return true;
}

// The Trash icon is full when the trash folder exists and the list that says so is really the trash's (see desktopEntries).
function trashHasEntries(firstPath, trashPath, trashExists) {
  return trashExists === true && String(firstPath || "") !== "" && parentOf(firstPath) === trashPath;
}

// The two entries that are always there, first: the home folder (the file manager) and the trash.
function builtins(home, trashPath, trashFull) {
  return [
    { kind: "files", key: "entry.files", label: "", path: String(home), builtin: true, icons: ["user-home", "folder-home", "folder"] },
    { kind: "trash", key: "entry.trash", label: "", path: String(trashPath), builtin: true,
      icons: trashFull ? ["user-trash-full", "trash-full", "user-trash", "folder"] : ["user-trash", "trash-empty", "edit-delete", "folder"] },
  ];
}

// A file of the desktop folder, from what Qt's folder model knows: name, absolute path, whether it is a folder, and whether it is
// executable (`executable`, from the service's probe; the folder model does not give the mode). THE rule for what runs: a `.desktop`
// file is a launcher, shown under its Name= and Icon= and started by a double click, only when it is executable, as GNOME and KDE
// do. Any other `.desktop` file is a plain file: its real name with the suffix, the generic icon, opened with the default handler
// (an editor), never run. Otherwise a download named `invoice.desktop` with Name=invoice.pdf would look like a PDF and run.
function entryFor(file) {
  var name = String(file.name);
  var launcher = !file.isDir && file.executable === true && /\.desktop$/.test(name);
  var entry = {
    kind: file.isDir ? "dir" : launcher ? "launcher" : "file",
    key: "", label: launcher ? name.replace(/\.desktop$/, "") : name,
    path: String(file.path), name: name, builtin: false,
  };
  entry.icons = iconNames(entry);
  return entry;
}

var ICON_BY_EXTENSION = {
  "image-x-generic": "png jpg jpeg gif webp bmp svg avif tif tiff ico heic",
  "audio-x-generic": "mp3 ogg oga opus flac wav m4a aac wma mid midi",
  "video-x-generic": "mp4 mkv webm avi mov wmv flv m4v mpg mpeg",
  "package-x-generic": "zip tar gz tgz xz bz2 7z rar zst deb rpm pkg appimage",
  "application-pdf": "pdf",
  "x-office-document": "doc docx odt rtf",
  "x-office-spreadsheet": "xls xlsx ods csv",
  "x-office-presentation": "ppt pptx odp",
  "text-x-script": "sh bash zsh fish py lua js ts rb pl",
  "text-x-generic": "txt md log conf ini json yaml yml toml xml html htm css",
};

function extensionOf(name) {
  var dot = String(name).lastIndexOf(".");
  return dot > 0 ? String(name).slice(dot + 1).toLowerCase() : "";
}

// Icon names to try, best first (the first that the icon theme has wins). A launcher's own icon is put in front by the QML once
// its .desktop file is read.
function iconNames(entry) {
  if (entry.kind === "dir") return ["folder", "inode-directory"];
  if (entry.kind === "launcher") return ["application-x-executable", "application-default-icon"];
  var ext = extensionOf(entry.name || entry.label);
  for (var icon in ICON_BY_EXTENSION)
    if (ICON_BY_EXTENSION[icon].split(" ").indexOf(ext) >= 0) return [icon, "text-x-generic", "application-x-generic"];
  return ["text-x-generic", "application-x-generic", "unknown"];
}

// A .desktop file's Name and Icon from its [Desktop Entry] group (the unlocalised keys).
function parseLauncher(text) {
  var out = { name: "", icon: "" };
  var inEntry = false;
  var lines = String(text || "").split("\n");
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].replace(/\r$/, "");
    if (line.charAt(0) === "[") { inEntry = line === "[Desktop Entry]"; continue; }
    if (!inEntry) continue;
    var eq = line.indexOf("=");
    if (eq < 0) continue;
    var key = line.slice(0, eq).replace(/\s+$/, "");
    var value = line.slice(eq + 1).replace(/^\s+/, "");
    if (key === "Name" && out.name === "") out.name = value;
    else if (key === "Icon" && out.icon === "") out.icon = value;
  }
  return out;
}

// Comparison for names as people sort them: case-blind, and runs of digits by value ("file2" before "file10").
function compareNames(a, b) {
  var x = String(a).toLowerCase().match(/\d+|\D+/g) || [];
  var y = String(b).toLowerCase().match(/\d+|\D+/g) || [];
  for (var i = 0; i < Math.min(x.length, y.length); i++) {
    var p = x[i], q = y[i];
    if (p === q) continue;
    var digits = /^\d/.test(p) && /^\d/.test(q);
    if (digits) {
      var d = Number(p) - Number(q);
      if (d !== 0) return d < 0 ? -1 : 1;
    }
    return p < q ? -1 : 1;
  }
  if (x.length !== y.length) return x.length < y.length ? -1 : 1;
  return a < b ? -1 : a > b ? 1 : 0;
}

// Folders first, then files, each by name.
function sortEntries(entries) {
  return entries.slice().sort(function (a, b) {
    var ad = a.kind === "dir" ? 0 : 1, bd = b.kind === "dir" ? 0 : 1;
    return ad !== bd ? ad - bd : compareNames(a.label, b.label);
  });
}

// ---------------------------------------------------------------- what exists, what is executable

// Which of `dirs` are folders (find prints each that is, NUL-ended; the others are an error on stderr and nothing on stdout).
function existsArgv(dirs) {
  return ["find", "-L"].concat(dirs.filter(isSafePath), ["-maxdepth", "0", "-type", "d", "-print0"]);
}

// The executable `.desktop` files of the folder, NUL-ended (-L: a link to an executable file counts, as for GNOME).
function executablesArgv(dir) {
  return ["find", "-L", dir, "-maxdepth", "1", "-type", "f", "-name", "*.desktop", "-executable", "-print0"];
}

function parseNulList(text) {
  return String(text || "").split("\0").filter(function (p) { return p.charAt(0) === "/"; });
}

function toSet(list) {
  var set = {};
  list.forEach(function (p) { set[p] = true; });
  return set;
}

// ---------------------------------------------------------------- finding the icons
// Omarchy's shell sets no icon theme for itself (Qt falls back to hicolor, which has no folder or file icons) and its own icon
// index covers apps and devices only. So the generic icons are looked for here: in the icon theme the desktop uses (GNOME's
// setting, which Omarchy and --appearance keep), then AdwaitaLegacy (png: QtSvg misdraws some of Adwaita's svg, as Omarchy's own
// icon index notes for application-x-executable), then Adwaita, then hicolor.

// `gsettings get org.gnome.desktop.interface icon-theme` prints 'Name'.
function themeFromGsettings(printed) {
  var m = /^\s*'([^'\/]+)'\s*$/.exec(String(printed || ""));
  return m ? m[1] : "";
}

function iconThemes(current) {
  var out = [];
  [current, "AdwaitaLegacy", "Adwaita", "hicolor"].forEach(function (t) { if (t && out.indexOf(t) < 0) out.push(t); });
  return out;
}

// The folders to search, best first: each theme in each icon base folder (bases are absolute, in XDG order).
function iconDirs(themes, bases) {
  var dirs = [];
  themes.forEach(function (t) { bases.forEach(function (b) { if (b.charAt(0) === "/") dirs.push(trimSlash(b) + "/" + t); }); });
  return dirs;
}

// Every icon name the desktop can ask for.
function wantedIcons() {
  var names = ["folder", "inode-directory", "user-home", "folder-home", "user-trash", "trash-empty", "edit-delete", "user-trash-full",
    "trash-full", "text-x-generic", "application-x-generic", "unknown", "application-x-executable", "application-default-icon"];
  for (var icon in ICON_BY_EXTENSION) names.push(icon);
  return names.filter(function (n, i) { return names.indexOf(n) === i; });
}

// The command that lists the candidate files, as argv (a name or a folder is one element, never part of a shell string).
function findArgv(dirs, names) {
  var argv = ["find", "-L"].concat(dirs, ["-type", "f", "("]);
  names.forEach(function (n, i) {
    if (i > 0) argv.push("-o");
    argv.push("-name", n + ".svg", "-o", "-name", n + ".png");
  });
  argv.push(")");
  return argv;
}

// From the lines `find` printed, the best file for each name: the earliest folder in `dirs` that has it, a scalable (svg)
// file over a png, and the largest of the rest.
function pickIcons(text, dirs) {
  var best = {};
  String(text || "").split("\n").forEach(function (path) {
    var file = baseName(path), dot = file.lastIndexOf(".");
    if (path.charAt(0) !== "/" || dot <= 0) return;
    var name = file.slice(0, dot), svg = file.slice(dot + 1) === "svg";
    var rank = -1;
    for (var i = 0; i < dirs.length && rank < 0; i++) if (path.indexOf(dirs[i] + "/") === 0) rank = i;
    if (rank < 0) return;
    var size = /\/(\d+)(?:x\d+)?(?:@\d+x?)?\//.exec(path);
    var score = [-rank, svg ? 1 : 0, /\/scalable\//.test(path) ? 100000 : (size ? +size[1] : 0)];
    var old = best[name];
    if (!old || score[0] > old.score[0] || (score[0] === old.score[0] && (score[1] > old.score[1] || (score[1] === old.score[1] && score[2] > old.score[2]))))
      best[name] = { path: path, score: score };
  });
  var out = {};
  for (var key in best) out[key] = best[key].path;
  return out;
}

// ---------------------------------------------------------------- the grid

// Where each of `count` icons sits: down a column of as many cells as the area is tall, then the next column to the right, from
// the top left of the area (Windows' "auto arrange"). The area is {width, height} of the room for icons.
function rowsFor(areaHeight, cellHeight, margin) {
  return Math.max(1, Math.floor((areaHeight - 2 * margin) / cellHeight));
}

function layout(count, area, cell, margin) {
  var rows = rowsFor(area.height, cell.height, margin);
  var out = [];
  for (var i = 0; i < count; i++) {
    var col = Math.floor(i / rows), row = i % rows;
    out.push({ x: margin + col * cell.width, y: margin + row * cell.height, col: col, row: row });
  }
  return out;
}

// The icons a dragged rectangle {x, y, width, height} touches, as indexes (it may be dragged in any direction).
function hits(positions, cell, rect) {
  var x1 = Math.min(rect.x, rect.x + rect.width), x2 = Math.max(rect.x, rect.x + rect.width);
  var y1 = Math.min(rect.y, rect.y + rect.height), y2 = Math.max(rect.y, rect.y + rect.height);
  var found = [];
  for (var i = 0; i < positions.length; i++) {
    var p = positions[i];
    if (p.x < x2 && p.x + cell.width > x1 && p.y < y2 && p.y + cell.height > y1) found.push(i);
  }
  return found;
}

// The selection after a click on `path`: a plain click selects only it, with Ctrl it is added or taken away.
function clickSelection(selected, path, ctrl) {
  var has = selected.indexOf(path) >= 0;
  if (!ctrl) return has && selected.length === 1 ? selected : [path];
  return has ? selected.filter(function (p) { return p !== path; }) : selected.concat([path]);
}

// A click on an icon that is already part of a selection keeps it (the menu then acts on all of it); else it selects that icon.
function menuSelection(selected, path) {
  return selected.indexOf(path) >= 0 ? selected : [path];
}

// The monitor that carries the icons: the leftmost (then topmost) of `screens` [{name, x, y}], as an index; -1 for none.
// Hyprland has no primary monitor; this one stays the same whatever has the focus.
function primaryScreen(screens) {
  var best = -1;
  for (var i = 0; i < (screens || []).length; i++) {
    var s = screens[i];
    if (best < 0 || s.x < screens[best].x || (s.x === screens[best].x && s.y < screens[best].y)) best = i;
  }
  return best;
}

// The room taken by bars on a monitor, from `hyprctl -j monitors` ("reserved": left, top, right, bottom).
function reservedOf(monitorJson) {
  var r = monitorJson && monitorJson.reserved;
  if (!Array.isArray(r) || r.length < 4) return { left: 0, top: 0, right: 0, bottom: 0 };
  return { left: Math.max(0, +r[0] || 0), top: Math.max(0, +r[1] || 0), right: Math.max(0, +r[2] || 0), bottom: Math.max(0, +r[3] || 0) };
}

// ---------------------------------------------------------------- names

// "New folder", or "New folder (2)", "(3)" … the first not in `existing` (names, case as they are).
function uniqueName(existing, base) {
  var base_ = base || NEW_FOLDER;
  var taken = {};
  for (var i = 0; i < (existing || []).length; i++) taken[existing[i]] = true;
  if (!taken[base_]) return base_;
  for (var n = 2; ; n++) {
    var candidate = base_ + " (" + n + ")";
    if (!taken[candidate]) return candidate;
  }
}

function byteLength(text) {
  var n = 0;
  for (var i = 0; i < text.length; i++) {
    var c = text.charCodeAt(i);
    if (c < 0x80) n += 1;
    else if (c < 0x800) n += 2;
    else if (c >= 0xd800 && c <= 0xdbff) { n += 4; i++; }
    else n += 3;
  }
  return n;
}

// A name a file can be given: not empty, not . or .., no slash or NUL, at most 255 bytes.
function validName(name) {
  var n = String(name);
  return n.trim() !== "" && n !== "." && n !== ".." && n.indexOf("/") < 0 && n.indexOf("\0") < 0 && byteLength(n) <= MAX_NAME_BYTES;
}

// ---------------------------------------------------------------- the video wallpaper's click layer

// While a video wallpaper plays, Omarchy's background maps a transparent full-screen surface (namespace `omarchy-background`) on
// the Bottom layer, our layer too, and a surface mapped later lies above an earlier one: it would take every click meant for an
// icon. Hyprland says `openlayer>>NAMESPACE` when one maps; when it is that one, our surface maps again (so it is the later) .
var BACKGROUND_NAMESPACE = "omarchy-background";
function coversIcons(eventName, eventData) {
  return eventName === "openlayer" && String(eventData || "").trim() === BACKGROUND_NAMESPACE;
}

// ---------------------------------------------------------------- menus

// What a right-click offers. An item is { id, key } (key: its string in i18n/en.json), { separator: true }, or has `children`.
function desktopMenu() {
  return [
    { id: "refresh", key: "menu.refresh" },
    { separator: true },
    { key: "menu.new", children: [{ id: "new-folder", key: "menu.new.folder" }] },
    { separator: true },
    { id: "terminal", key: "menu.terminal" },
    { id: "personalize", key: "menu.personalize" },
  ];
}

// `entries` are the selected entries (at least one). The built-in two can be opened and nothing else; a folder or file can also
// be renamed (one at a time) and deleted (moved to the trash).
function iconMenu(entries) {
  var items = [{ id: "open", key: "menu.open" }];
  var real = entries.every(function (e) { return !e.builtin; });
  if (!real) return items;
  items.push({ separator: true });
  if (entries.length === 1) items.push({ id: "rename", key: "menu.rename" });
  items.push({ id: "delete", key: "menu.delete" });
  return items;
}

// ---------------------------------------------------------------- commands

// A command to run, as an argv list (null when something about it is not safe). `ctx`: { home, desktopDir, trashDir, entries
// (the selected entries), path (the path to make), name (a new name) }. Programs that start an app go through omarchy-launch-app,
// as Omarchy's own launchers do, so that they live under app-graphical.slice and not under the shell.
function launch(argv) { return ["omarchy-launch-app", "--"].concat(argv); }

function openArgv(entry, ctx) {
  if (entry.kind === "files") return isSafePath(ctx.home) ? launch(["gio", "open", ctx.home]) : null;
  if (entry.kind === "trash") return isSafePath(ctx.trashDir) ? launch(["gio", "open", ctx.trashDir]) : null;
  if (!isSafePath(entry.path)) return null;
  return launch(["gio", entry.kind === "launcher" ? "launch" : "open", entry.path]);
}

function argvFor(action, ctx) {
  var entries = ctx.entries || [];
  switch (action) {
    case "open": return entries.length === 1 ? openArgv(entries[0], ctx) : null;
    // In the desktop folder when there is one (it may not have been made yet), else the home folder.
    case "terminal": return ["omarchy-launch-terminal", "--dir=" + (ctx.desktopExists === true && isSafePath(ctx.desktopDir) ? ctx.desktopDir : ctx.home)];
    case "personalize": return ["omarchy-menu", "summon", "appearance"];
    case "wallpaper": return ["omarchy-shell", "shell", "summon", "omarchy.image-picker", JSON.stringify({ source: "backgrounds" })];
    case "delete": {
      var paths = entries.filter(function (e) { return !e.builtin && isSafePath(e.path); }).map(function (e) { return e.path; });
      return paths.length > 0 && paths.length === entries.length ? ["gio", "trash"].concat(paths) : null;
    }
    case "rename": {
      // Not `gio rename`: it takes no `--`, so a name starting with "-" is read as an option; and not `gio move`, which replaces
      // a file of that name. mv with absolute paths cannot be taken for an option, -T never moves into a folder of that name,
      // and none-fail refuses (exit 1) to replace anything, as `gio rename` does (coreutils 9.5 or newer).
      if (entries.length !== 1 || entries[0].builtin || !isSafePath(entries[0].path) || !validName(ctx.name)) return null;
      var target = parentOf(entries[0].path) + "/" + String(ctx.name);
      return isSafePath(target) ? ["mv", "-T", "--update=none-fail", "--", entries[0].path, target] : null;
    }
    // Re-checked at the moment of a double click on a launcher: exit 0 only for an executable regular file (links followed).
    case "check-exec":
      return entries.length === 1 && isSafePath(entries[0].path) ? ["test", "-f", entries[0].path, "-a", "-x", entries[0].path] : null;
    case "mkdir-desktop": return isSafePath(ctx.desktopDir) ? ["mkdir", "-p", "--", ctx.desktopDir] : null;
    case "mkdir": return isSafePath(ctx.path) ? ["mkdir", "--", ctx.path] : null;
    default: return null;
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    resolveDesktopDir: resolveDesktopDir, trashDir: trashDir, isSafePath: isSafePath, baseName: baseName, builtins: builtins,
    entryFor: entryFor, iconNames: iconNames, parseLauncher: parseLauncher, compareNames: compareNames, sortEntries: sortEntries,
    rowsFor: rowsFor, layout: layout, hits: hits, clickSelection: clickSelection, menuSelection: menuSelection,
    primaryScreen: primaryScreen, reservedOf: reservedOf, uniqueName: uniqueName, validName: validName, desktopMenu: desktopMenu,
    iconMenu: iconMenu, argvFor: argvFor, NEW_FOLDER: NEW_FOLDER, themeFromGsettings: themeFromGsettings, iconThemes: iconThemes,
    parentOf: parentOf, desktopEntries: desktopEntries, sameEntries: sameEntries, trashHasEntries: trashHasEntries,
    existsArgv: existsArgv, executablesArgv: executablesArgv, parseNulList: parseNulList, toSet: toSet, coversIcons: coversIcons,
    iconDirs: iconDirs, wantedIcons: wantedIcons, findArgv: findArgv, pickIcons: pickIcons,
  };
}
