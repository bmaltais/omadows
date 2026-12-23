// What the desktop icons decide, with no Quickshell or QML in it, so the same file loads in the shell and under Node
// (tests/desktop_model.test.js): which folder is the desktop, what an icon is called and shows, where each icon sits in the
// grid (and where a dragged one lands, and what is remembered of it), what a new folder is named, what each menu offers, and the exact argv of every command the plugin runs. No command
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

// ---------------------------------------------------------------- remembered places, dragging

// An icon sits in a cell {col, row} of the grid (column 0 is the left edge, row 0 the top). Where it sits is remembered per entry
// in a small file of the user's state folder (never in the desktop folder), and `stored` is that memory for the screen size in use:
// key -> [col, row]. The file keeps one such memory per screen size (`layouts`: "WIDTHxHEIGHT" -> stored), so a monitor or a
// resolution keeps its own places and switching back restores them. What is drawn is always `arrange(...)`, a pure function of the
// entries, the memory, the grid and the auto-arrange switch, so a smaller screen only moves icons on the screen: the memory is
// changed only by a drop (and by a rename, which carries it to the new name).

var STATE_VERSION = 2;
var MAX_CELL = 10000;       // a stored cell beyond this is garbage, not a place
var MAX_STORED = 5000;      // and a file with more entries than this is not ours
var MAX_LAYOUTS = 64;       // as is one with more screen sizes than this (the rest are ignored)

// ${XDG_STATE_HOME:-~/.local/state}/omadows/desktop-icons.json (XDG_STATE_HOME counts only when it is absolute).
function stateFilePath(home, xdgStateHome) {
  var state = String(xdgStateHome || "");
  return (state.charAt(0) === "/" ? trimSlash(state) : trimSlash(home) + "/.local/state") + "/omadows/desktop-icons.json";
}

// What an icon is remembered by: "files" and "trash" for the two built-ins, "name:" + the file name for the desktop folder's. The kind
// is not in it, so a file that gets its executable bit (a launcher) keeps its place.
function entryKey(entry) {
  return entry.builtin ? String(entry.kind) : "name:" + String(entry.name);
}

// How many cells the area holds: {cols, rows}, at least one each.
function gridFor(area, cell, margin) {
  return { cols: Math.max(1, Math.floor((area.width - 2 * margin) / cell.width)), rows: rowsFor(area.height, cell.height, margin) };
}

function cellKey(col, row) { return col + "," + row; }

// How many cells a drag of (dx, dy) pixels moves an icon.
function dropDelta(dx, dy, cell) {
  return { col: Math.round(dx / cell.width) || 0, row: Math.round(dy / cell.height) || 0 };
}

function inGrid(col, row, grid) {
  return col >= 0 && row >= 0 && col < grid.cols && row < grid.rows;
}

// The first free cell in the automatic order (down a column, then the next one to the right). Never fails: past the last column
// the order simply goes on, as the automatic layout does.
function firstFree(taken, grid) {
  for (var i = 0; ; i++) {
    var col = Math.floor(i / grid.rows), row = i % grid.rows;
    if (!taken[cellKey(col, row)]) return { col: col, row: row };
  }
}

// The free cell of the grid nearest to `target` (which may be outside it: it is brought in first), by distance in cells, then the
// higher one, then the one to the left. The first free cell in the automatic order when the grid is full.
function nearestFree(target, taken, grid) {
  var tc = Math.min(Math.max(target.col, 0), grid.cols - 1), tr = Math.min(Math.max(target.row, 0), grid.rows - 1);
  var best = null, bestDist = 0;
  for (var col = 0; col < grid.cols; col++) {
    for (var row = 0; row < grid.rows; row++) {
      if (taken[cellKey(col, row)]) continue;
      var dist = (col - tc) * (col - tc) + (row - tr) * (row - tr);
      if (best === null || dist < bestDist || (dist === bestDist && (row < best.row || (row === best.row && col < best.col)))) {
        best = { col: col, row: row };
        bestDist = dist;
      }
    }
  }
  return best || firstFree(taken, grid);
}

function storedCell(stored, key) {
  var v = Object.prototype.hasOwnProperty.call(stored || {}, key) ? stored[key] : null;
  return Array.isArray(v) && v.length === 2 ? { col: v[0], row: v[1] } : null;
}

// The cell of each of `keys` (in the same order). With `auto`, the automatic layout and nothing remembered is looked at. Else: an
// icon whose remembered cell is in the grid and free takes it (the first of two with the same cell wins); then the others that
// have a remembered cell take the nearest free one (a smaller screen, or a cell lost to another icon); then the ones with no
// remembered cell take the first free cell in the automatic order. Two icons never share a cell.
function arrange(keys, stored, auto, grid) {
  var cells = [], taken = {}, i;
  if (auto) {
    for (i = 0; i < keys.length; i++) cells.push({ col: Math.floor(i / grid.rows), row: i % grid.rows });
    return cells;
  }
  var want = keys.map(function (k) { return storedCell(stored, k); });
  for (i = 0; i < keys.length; i++) {
    var w = want[i];
    if (w && inGrid(w.col, w.row, grid) && !taken[cellKey(w.col, w.row)]) { cells[i] = w; taken[cellKey(w.col, w.row)] = true; }
  }
  for (i = 0; i < keys.length; i++) {
    if (cells[i] || !want[i]) continue;
    cells[i] = nearestFree(want[i], taken, grid);
    taken[cellKey(cells[i].col, cells[i].row)] = true;
  }
  for (i = 0; i < keys.length; i++) {
    if (cells[i]) continue;
    cells[i] = firstFree(taken, grid);
    taken[cellKey(cells[i].col, cells[i].row)] = true;
  }
  return cells;
}

// Pixels of each cell: [{x, y, col, row}], the shape `hits` reads.
function placeCells(cells, cell, margin) {
  return cells.map(function (c) { return { x: margin + c.col * cell.width, y: margin + c.row * cell.height, col: c.col, row: c.row }; });
}

// Where the icons `movedKeys` land when dropped `delta` ({col, row}) cells from where they sat (`placed`, the cell of each of `keys`
// as drawn): { key: {col, row} }. The group keeps its shape and is held inside the grid; each moved icon takes its target cell, or the
// nearest free one when another icon (one that did not move) has it. This is what the drop hint outlines while dragging and what a
// drop remembers.
function landing(keys, placed, movedKeys, delta, grid) {
  var moved = {}, taken = {}, out = {}, i;
  movedKeys.forEach(function (k) { moved[k] = true; });
  var lo = { col: -Infinity, row: -Infinity }, hi = { col: Infinity, row: Infinity };
  for (i = 0; i < keys.length; i++) {
    if (moved[keys[i]]) {
      lo.col = Math.max(lo.col, -placed[i].col); hi.col = Math.min(hi.col, grid.cols - 1 - placed[i].col);
      lo.row = Math.max(lo.row, -placed[i].row); hi.row = Math.min(hi.row, grid.rows - 1 - placed[i].row);
    } else taken[cellKey(placed[i].col, placed[i].row)] = true;
  }
  var dc = lo.col <= hi.col ? Math.min(Math.max(delta.col, lo.col), hi.col) : delta.col;
  var dr = lo.row <= hi.row ? Math.min(Math.max(delta.row, lo.row), hi.row) : delta.row;
  for (i = 0; i < keys.length; i++) {
    if (!moved[keys[i]]) continue;
    var target = { col: placed[i].col + dc, row: placed[i].row + dr };
    if (!inGrid(target.col, target.row, grid) || taken[cellKey(target.col, target.row)]) target = nearestFree(target, taken, grid);
    taken[cellKey(target.col, target.row)] = true;
    out[keys[i]] = target;
  }
  return out;
}

// The memory after the icons `movedKeys` were dropped (see `landing`). The icons that had no remembered cell are remembered where they
// are drawn, so that moving one icon does not let a later change of the folder shuffle the others. null when nothing changed.
function drop(stored, keys, placed, movedKeys, delta, grid) {
  var lands = landing(keys, placed, movedKeys, delta, grid);
  var next = {}, changed = false;
  for (var key in stored) next[key] = stored[key];
  for (var i = 0; i < keys.length; i++) {
    var k = keys[i];
    if (Object.prototype.hasOwnProperty.call(lands, k)) {
      var was = storedCell(stored, k);
      if (!was || was.col !== lands[k].col || was.row !== lands[k].row) changed = true;
      next[k] = [lands[k].col, lands[k].row];
    } else if (!storedCell(stored, k)) {
      next[k] = [placed[i].col, placed[i].row];
      changed = true;
    }
  }
  return changed ? next : null;
}

// The key of a screen size: its logical width and height in pixels (what Qt reports, so a scale factor is already in it: the same
// grid, the same layout). "" for a size that is not a real one.
function sizeKey(width, height) {
  var w = Math.round(+width), h = Math.round(+height);
  return w >= 1 && h >= 1 && w <= 99999 && h <= 99999 ? w + "x" + h : "";
}
function validSizeKey(key) { return /^[1-9]\d{0,4}x[1-9]\d{0,4}$/.test(String(key)); }

// The memory of one screen size ({} for one never seen: the automatic layout), and the layouts with that size's memory replaced
// (the same object for no size).
function layoutOf(layouts, size) {
  return Object.prototype.hasOwnProperty.call(layouts || {}, size) ? layouts[size] : {};
}
function withLayout(layouts, size, cells) {
  if (!validSizeKey(size)) return layouts;
  var next = {};
  for (var key in layouts) next[key] = layouts[key];
  next[size] = cells;
  return next;
}

// Only the entries in `presentKeys` stay in the memory (what is gone from the desktop is forgotten when the file is written), in
// one screen size's memory and in all of them; a size left with nothing is dropped.
function pruneStored(stored, presentKeys) {
  var keep = {}, out = {};
  presentKeys.forEach(function (k) { keep[k] = true; });
  for (var key in stored) if (keep[key]) out[key] = stored[key];
  return out;
}
function pruneLayouts(layouts, presentKeys) {
  var out = {};
  for (var size in layouts) {
    var kept = pruneStored(layouts[size], presentKeys);
    if (Object.keys(kept).length > 0) out[size] = kept;
  }
  return out;
}

// The memory without `keys`, in every screen size: files that were moved off the desktop.
function forgetKeys(layouts, keys) {
  var gone = {}, out = {};
  keys.forEach(function (k) { gone[k] = true; });
  for (var size in layouts) {
    var kept = {};
    for (var key in layouts[size]) if (!gone[key]) kept[key] = layouts[size][key];
    out[size] = kept;
  }
  return out;
}

// A renamed file keeps its place: the memory moves from the old key to the new one. `fallback` ({col, row} as drawn, or null) is
// remembered for the new name when the old one had nothing. A new memory, or null when there is nothing to remember.
function renameKey(stored, oldKey, newKey, fallback) {
  var cell = storedCell(stored, oldKey) || fallback;
  if (!cell || oldKey === newKey) return null;
  var next = {};
  for (var key in stored) if (key !== oldKey) next[key] = stored[key];
  next[newKey] = [cell.col, cell.row];
  return next;
}

// The same for every screen size's memory (`fallback` is for the size in use `size` only: the one the cell was drawn on); null when
// there is nothing to carry.
function renameLayouts(layouts, size, oldKey, newKey, fallback) {
  var out = {}, changed = false;
  for (var other in layouts) {
    var moved = renameKey(layouts[other], oldKey, newKey, other === size ? fallback : null);
    out[other] = moved === null ? layouts[other] : moved;
    if (moved !== null) changed = true;
  }
  if (!Object.prototype.hasOwnProperty.call(out, size) && validSizeKey(size)) {
    var first = renameKey({}, oldKey, newKey, fallback);
    if (first !== null) { out[size] = first; changed = true; }
  }
  return changed ? out : null;
}

function validCellNumber(n) { return typeof n === "number" && isFinite(n) && Math.floor(n) === n && n >= 0 && n <= MAX_CELL; }

// One memory from its JSON object: an entry with a bad cell is dropped, the others kept; a bad object is none.
function parseCells(cells) {
  var out = {};
  if (!cells || typeof cells !== "object" || Array.isArray(cells)) return out;
  var keys = Object.keys(cells);
  if (keys.length > MAX_STORED) return out;
  keys.forEach(function (key) {
    var v = cells[key];
    if (Array.isArray(v) && v.length === 2 && validCellNumber(v[0]) && validCellNumber(v[1]) && (key === "files" || key === "trash" || /^name:./.test(key)))
      out[key] = [v[0], v[1]];
  });
  return out;
}

// The file's text -> { autoArrange, layouts, legacy }. Version 2 has `layouts` (size -> memory). Version 1 had one memory, `cells`, for
// whatever screen there was: it is returned as `legacy`, and the service files it under the size in use (the one place a size is
// known). Anything wrong with the file (not JSON, not an object, a bad entry or size) is ignored: a file that cannot be read is as
// good as none, and the next write replaces it.
function parseState(text) {
  var out = { autoArrange: false, layouts: {}, legacy: null };
  var data;
  try { data = JSON.parse(String(text || "")); } catch (error) { return out; }
  if (!data || typeof data !== "object" || Array.isArray(data)) return out;
  out.autoArrange = data.autoArrange === true;
  var layouts = data.layouts;
  if (layouts && typeof layouts === "object" && !Array.isArray(layouts)) {
    Object.keys(layouts).filter(validSizeKey).slice(0, MAX_LAYOUTS).forEach(function (size) { out.layouts[size] = parseCells(layouts[size]); });
  } else if (data.cells !== undefined) {
    var legacy = parseCells(data.cells);
    if (Object.keys(legacy).length > 0) out.legacy = legacy;
  }
  return out;
}

// { autoArrange, layouts } -> the file's text, one entry to a line, sizes and keys in order (so that the file only changes when
// something did).
function serializeState(autoArrange, layouts) {
  var sizes = Object.keys(layouts || {}).filter(validSizeKey).sort().map(function (size) {
    var lines = Object.keys(layouts[size]).sort().map(function (key) {
      return "   " + JSON.stringify(key) + ": [" + layouts[size][key][0] + ", " + layouts[size][key][1] + "]";
    });
    return "  " + JSON.stringify(size) + ": {" + (lines.length > 0 ? "\n" + lines.join(",\n") + "\n  " : "") + "}";
  });
  return "{\n \"version\": " + STATE_VERSION + ",\n \"autoArrange\": " + (autoArrange === true ? "true" : "false") + ",\n \"layouts\": {" +
    (sizes.length > 0 ? "\n" + sizes.join(",\n") + "\n " : "") + "}\n}\n";
}

// ---------------------------------------------------------------- dropping onto an icon

// The cell under a point {x, y} of the icon area (col or row -1 or less, or past the grid, for a point outside it).
function cellAt(point, cell, margin) {
  return { col: Math.floor((point.x - margin) / cell.width), row: Math.floor((point.y - margin) / cell.height) };
}

function indexAtCell(cells, col, row) {
  for (var i = 0; i < cells.length; i++) if (cells[i].col === col && cells[i].row === row) return i;
  return -1;
}

// Whether `src` (a real file of the desktop) may be moved into `dest` (a real folder of it): never a built-in entry (Files and Trash
// are not files), never a folder into itself or one of its own descendants, and not into the folder it is in already.
function canMoveInto(src, dest) {
  if (!src || !dest || src.builtin || dest.builtin || dest.kind !== "dir") return false;
  if (!isSafePath(src.path) || !isSafePath(dest.path) || !validName(src.name)) return false;
  var s = trimSlash(src.path), d = trimSlash(dest.path);
  if (d === s || d.indexOf(s + "/") === 0) return false;
  return parentOf(s) !== d;
}

// What a drop does, from where the pointer is (`pointerCell`): { kind: "place" } (the icons take the nearest free cells), { kind: "into",
// target, items } (the real files among them are moved into that folder), { kind: "trash", items } (moved to the trash), or
// { kind: "none" } (a drop on a folder or the Trash that moves nothing: the icons stay where they were). Only a folder of the
// desktop and the Trash take a drop; Files, a file, a launcher, an empty cell, or one of the dragged icons is a place to drop.
// Only what can be SEEN takes one: a pointer outside the grid (past the screen's edge, under a bar) is a plain reposition, and so is
// a pointer over a cell that holds an icon from the overflow (more icons than cells carry on in columns past the screen), which is not
// a cell of the grid. Without a `grid` nothing is visible.
function dropAction(entries, cells, moved, pointerCell, grid) {
  if (!grid || !inGrid(pointerCell.col, pointerCell.row, grid)) return { kind: "place" };
  var index = indexAtCell(cells, pointerCell.col, pointerCell.row);
  var target = index < 0 ? null : entries[index];
  if (!target || moved.some(function (e) { return e.path === target.path; })) return { kind: "place" };
  if (target.kind === "dir") {
    var items = moved.filter(function (e) { return canMoveInto(e, target); });
    return items.length > 0 ? { kind: "into", target: target, items: items } : { kind: "none" };
  }
  if (target.kind === "trash") {
    var real = moved.filter(function (e) { return !e.builtin && isSafePath(e.path); });
    return real.length > 0 ? { kind: "trash", items: real } : { kind: "none" };
  }
  return { kind: "place" };
}

// What `stat -c %d` printed for the file and the folder (see argvFor "move-device"): "same" (one device: a rename, instant and
// atomic), "different" (mv would copy and delete: refused), or "unknown" (anything else: not trusted, so not moved).
function deviceVerdict(text) {
  var lines = String(text || "").split("\n").map(function (l) { return l.trim(); }).filter(function (l) { return l !== ""; });
  if (lines.length !== 2 || !/^\d+$/.test(lines[0]) || !/^\d+$/.test(lines[1])) return "unknown";
  return lines[0] === lines[1] ? "same" : "different";
}

// The whole plan of a drop, for the hint while dragging and for the drop itself: the action, and for "place" where each icon lands
// ({ key: {col, row} }).
function planDrop(entries, keys, placed, moved, pointerCell, delta, grid) {
  var action = dropAction(entries, placed, moved, pointerCell, grid);
  return { action: action, landing: action.kind === "place" ? landing(keys, placed, moved.map(entryKey), delta, grid) : {} };
}

// The selection when the left button goes down on `path`, and what it becomes when the button comes up without a drag ("onRelease",
// null for no change). A press on an icon that is not selected selects it (Ctrl: adds it) at once. A press on one that already is
// selected keeps the selection, so that the whole of it can be dragged; the click is settled on release (a plain click: only that
// icon; Ctrl: it goes out of the selection), as Windows does.
function pressSelection(selected, path, ctrl) {
  var has = selected.indexOf(path) >= 0;
  if (!has) return { selected: ctrl ? selected.concat([path]) : [path], onRelease: null };
  if (ctrl) return { selected: selected, onRelease: selected.filter(function (p) { return p !== path; }) };
  return { selected: selected, onRelease: selected.length === 1 ? null : [path] };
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

// What a right-click offers. An item is { id, key } (key: its string in i18n/en.json), { separator: true }, or has `children`; one
// with a `checked` is a switch, drawn with a tick when it is on.
function desktopMenu(autoArrange) {
  return [
    { id: "auto-arrange", key: "menu.auto-arrange", checked: autoArrange === true },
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
      // and none-fail refuses (exit 1) to replace anything, as `gio rename` does. Before coreutils 9.5 mv does not know
      // `--update=none-fail` and exits 1 with nothing moved, so a rename fails safely ("Could not rename").
      if (entries.length !== 1 || entries[0].builtin || !isSafePath(entries[0].path) || !validName(ctx.name)) return null;
      var target = parentOf(entries[0].path) + "/" + String(ctx.name);
      return isSafePath(target) ? ["mv", "-T", "--update=none-fail", "--", entries[0].path, target] : null;
    }
    // A file into a folder of the desktop: never replaces or merges (none-fail refuses, exit 1, whatever is there, a dangling link
    // too), `-t` makes the folder a folder (an error when it is not one; a link to a folder is followed) and mv itself refuses a
    // folder into its own descendant; a link is moved as a link. Run after "move-device" and "move-free", which tell another
    // disk and a taken name from any other failure. Before coreutils 9.5 mv rejects `--update=none-fail` (exit 1, nothing moved):
    // a move fails safely ("Could not move").
    case "move": {
      if (entries.length !== 1 || !canMoveInto(entries[0], ctx.target)) return null;
      return ["mv", "--update=none-fail", "-t", ctx.target.path, "--", entries[0].path];
    }
    // The device of the file itself (a link is not followed) and of the folder (`/.`: a link to a folder is followed, as mv -t does),
    // one number per line: see `deviceVerdict`. On another device mv would copy and delete, with no progress and a half-done state
    // on a failure, so such a move is never started.
    case "move-device": {
      if (entries.length !== 1 || !canMoveInto(entries[0], ctx.target)) return null;
      var folder = trimSlash(ctx.target.path) + "/.";
      return isSafePath(folder) ? ["stat", "-c", "%d", "--", entries[0].path, folder] : null;
    }
    // Exit 0 when nothing of that name (not even a dangling link) is in the folder yet.
    case "move-free": {
      if (entries.length !== 1 || !canMoveInto(entries[0], ctx.target)) return null;
      var there = trimSlash(ctx.target.path) + "/" + entries[0].name;
      return isSafePath(there) ? ["test", "!", "-e", there, "-a", "!", "-L", there] : null;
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
    rowsFor: rowsFor, layout: layout, hits: hits, pressSelection: pressSelection, menuSelection: menuSelection,
    stateFilePath: stateFilePath, entryKey: entryKey, gridFor: gridFor, dropDelta: dropDelta, nearestFree: nearestFree,
    firstFree: firstFree, arrange: arrange, placeCells: placeCells, drop: drop, landing: landing, pruneStored: pruneStored, renameKey: renameKey,
    sizeKey: sizeKey, layoutOf: layoutOf, withLayout: withLayout, pruneLayouts: pruneLayouts, renameLayouts: renameLayouts, forgetKeys: forgetKeys, cellAt: cellAt,
    indexAtCell: indexAtCell, inGrid: inGrid, deviceVerdict: deviceVerdict, canMoveInto: canMoveInto, dropAction: dropAction, planDrop: planDrop,
    parseState: parseState, serializeState: serializeState,
    primaryScreen: primaryScreen, reservedOf: reservedOf, uniqueName: uniqueName, validName: validName, desktopMenu: desktopMenu,
    iconMenu: iconMenu, argvFor: argvFor, NEW_FOLDER: NEW_FOLDER, themeFromGsettings: themeFromGsettings, iconThemes: iconThemes,
    parentOf: parentOf, desktopEntries: desktopEntries, sameEntries: sameEntries, trashHasEntries: trashHasEntries,
    existsArgv: existsArgv, executablesArgv: executablesArgv, parseNulList: parseNulList, toSet: toSet, coversIcons: coversIcons,
    iconDirs: iconDirs, wantedIcons: wantedIcons, findArgv: findArgv, pickIcons: pickIcons,
  };
}
