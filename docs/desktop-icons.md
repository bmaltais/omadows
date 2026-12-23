# Desktop icons and the right-click desktop menu

The opt-in extra `desktop` (`./extras on desktop`, `./install.sh --desktop`): icons on the desktop and a Windows 11-style
right-click menu. Issue bmaltais/omadows#4. Written 2026-12-23 after reading Omarchy's source and building and driving a first
version in the nested test session; the decisions below are what that settled on.

## What was researched

- **Omarchy draws the wallpaper in its shell.** `~/omarchy/shell/plugins/background/Background.qml` is a Quickshell plugin: one
  `PanelWindow` per screen on the layer-shell **Background** layer (namespace `omarchy-background`, `exclusionMode: Ignore`, no keyboard
  focus). It already takes clicks over the whole screen: a double left click opens the wallpaper picker
  (`omarchy-shell shell summon omarchy.image-picker '{"source":"backgrounds"}'`), a double right click the theme picker
  (`{"source":"themes"}`). Nothing else draws on the desktop, and Omarchy has no desktop icons, no desktop folder handling and no
  desktop menu.
- **Plugins are Quickshell code in the same process** (`docs/omarchy-shell.md`, `plugins/README.md`): a `service` plugin is a headless
  `Item` that may own any number of `PanelWindow`s. That is how the Alt+Tab plugin (`plugin-switcher/`) works, and the dock, the OSD
  and the background do the same. `omarchy plugin enable ID` turns one on. The theme's colours and the spacing scale come from
  `qs.Commons` (`Color`, `Style`, `Util`).
- **Omarchy's shell sets no icon theme for itself.** `omarchy-launch-shell` runs Quickshell with `QT_QPA_PLATFORMTHEME=""`, so Qt
  falls back to hicolor, which here has no `folder`, `user-trash` or `text-x-generic`; and the shell's own icon index
  (`AppLibrary.qml iconIndexScanCommand`) lists app and device icons only. A plugin that wants file and folder icons has to find
  them itself.
- **Menus.** Omarchy has `omarchy-menu summon appearance` (the Appearance menu: Theme, Background, Font, Icons, Windows, Dock…). A search
  of `omarchy-menu.jsonc` finds **no display settings** entry (monitors are set by `omarchy-hyprland-monitor-*` commands and
  `monitors.conf`), so the menu has no "Display settings".
- **The desktop folder.** On this machine `~/.config/user-dirs.dirs` sets `XDG_DESKTOP_DIR="$HOME/"`, so `xdg-user-dir DESKTOP` prints
  the home folder. Drawing "the desktop folder" literally would put every file of the home folder on the desktop.
- **Files.** `gio` (open, launch, trash, rename) comes with gvfs and is what `xdg-open` routes through. `omarchy-launch-app` starts a
  program in its own systemd scope (it survives a shell restart); `omarchy-launch-terminal --dir=DIR` opens a terminal in a folder.
  `trash:///` has **no handler** on this machine (`gio mime x-scheme-handler/trash`: none).
- **Quickshell 0.3.2** has `PanelWindow` (layer, namespace, keyboard focus, anchors), `Qt.labs.folderlistmodel` is installed and
  watches a folder, and `Hyprland.rawEvent` reports `openlayer` / `closelayer`.

## Decision

A **shell plugin** (`plugin-desktop/`, id `io.github.bmaltais.omadows-desktop`, kind `service`), written like Omarchy's own background:

- **Icons on a `PanelWindow` on the Bottom layer**: above the wallpaper (Background layer), below every window. A window always covers
  an icon and a click on a window never reaches the desktop. Show desktop (Super+D with StartBar) moves windows away and the icons
  are there, because they are not windows.
- **Menus on a second `PanelWindow` on the Overlay layer**, shown only while a menu is open, so a menu lies over windows and a click
  anywhere outside it closes it.
- **No keyboard focus**, except while an icon is being renamed or dragged (below).
- **One monitor: the leftmost (then topmost) one**, whatever has the focus, so icons never jump when the focus moves. Hyprland has no
  primary monitor.
- **Icons go inside the room the bars leave** (`hyprctl -j monitors` → `reserved`, read again when a layer opens or closes), so none
  hides under the top bar or the taskbar.
- **What is drawn**: `Files` (the home folder), `Trash`, then the entries of the desktop folder (folders first, names in natural order),
  in a grid from the top left, down a column and then to the right until you move them (below). Labels under the icons, two lines at
  most, white with a text shadow so they read on any wallpaper. Selection and the rubber band use the theme's accent; menus use the
  theme's popup colours, so `omadows` and `omadows-light` each get their own.
- **The desktop folder** is what `xdg-user-dir DESKTOP` says, unless that is empty, not absolute or the home folder itself: then
  `~/Desktop`, which `New > Folder` creates when it is missing.
- **Actions**: single click selects (Ctrl+click adds, a drag on the empty desktop draws a band), double click opens
  (`omarchy-launch-app -- gio open PATH`; an executable `.desktop` launcher `gio launch PATH`; every command is an argv list, never a shell string).
  Right-click on empty desktop: Auto arrange icons (a switch), Refresh, New > Folder, Open in Terminal, Personalize (`omarchy-menu summon appearance`). Right-click on
  an icon: Open, Rename, Delete (`gio trash`, no confirmation, undoable from the trash). `New > Folder` makes "New folder" (or "New
  folder (2)"…) and puts it in rename mode with the name selected.
- **Icons are dragged, and stay where they are put** (written 2026-12-23, as Windows does with "Auto arrange icons" off).
  - *The drag.* Left button down on an icon and a move of 5 px or more (`DesktopIcon.dragThreshold`) is a drag; less is still a click. The drag
    moves the whole selection when the icon is part of it, else just that icon. The icons stay where they are, dimmed, and a semi-transparent
    copy of each (`DesktopIcon` with `ghost: true`, no mouse) follows the pointer. On release the icons snap by the cells the pointer moved
    (`dropDelta`, rounded): a group keeps its shape and is stopped by the edge of the grid. A drag never selects anew, opens or renames:
    a double click that turns into a drag opens nothing (the open waits for the button to come up, and only without a drag), and a press on
    one icon of a selection keeps the selection (so all of it can be dragged) and settles on that icon only on release without a drag
    (`pressSelection`). Dragging out to another application is not done.
  - *Escape cancels a drag* (written 2026-12-23). The plugin asks for the keyboard **on demand** while an icon is dragged and for no other
    reason than a rename; the binding is a function of `dragging` alone, so every end of a drag gives it back: a release, Escape, the
    pointer grab lost (`MouseArea.onCanceled`), a menu opened, the desktop hidden, a rename started, the screen or its size changing,
    **the list of icons changing** (a file appearing or going away in the middle of a drag: the icons are recreated, the one holding the
    pointer too, and a destroyed `MouseArea` never reports "cancelled", so `syncItems` ends the drag itself; nothing was touched).
    All of them go through one `stopDrag`, which also lets go of the item that took the focus for Escape.
    Escape (`Keys.onEscapePressed` on an item that has the focus for the drag) puts everything back: the icons were never moved, only
    copies, and the rest of the gesture, release included, does nothing (`endDrag` ignores a drag that is not on). **Not Exclusive**: asking
    for the keyboard exclusively in the middle of a drag made Hyprland end the pointer's grab at once (measured in the nested session: the
    drop came after about 10 px); on demand keeps the grab, and Escape reached the plugin with another window holding the keyboard (a
    `foot` window took the text typed before and after; the Escape went to the plugin only).
  - *The drop hint.* While dragging, the cell each dragged icon will take is outlined with a faint accent tint (the selection plate's
    style) and moves with the pointer: it is the cell `Model.landing` computes, the one the drop will remember (the nearest free cell when
    the pointer is over a taken one). Over a folder or the Trash that would take the drop, that icon gets a stronger plate instead and no
    cell is outlined.
  - *The pointer is the live one* (written 2026-12-23): `DesktopIcon` reports the pointer mapped into the icon area on every move
    (`mapToItem(parent, …)`), and the service takes the drop's cell from that, so an icon whose cell moves in the middle of a drag (a
    bar that grew, a new file) cannot skew the target.
  - *Only what is visible takes a drop.* `dropAction` gets the grid: a pointer outside it (past the edge of the screen: with a monitor to
    the right the surface keeps getting the pointer while the button is held; or under a bar) is a plain reposition, never a move or a
    trash. More icons than cells carry on in columns past the screen (`arrange`); those cells are not in the grid, so an icon there is
    never a target, never highlighted, and is not dragged along with a selection (`beginDrag` keeps the visible ones), and the drop hint
    is drawn only inside the grid. Without this a release past the edge could `mv` files into a folder nobody can see.
  - *A drop onto an icon* (`Model.dropAction`, decided by the cell under the **pointer**, not the dragged icon's): onto a **folder of the
    desktop** (a real directory entry) the files are moved into it; onto the **Trash** they are trashed (`gio trash`, as Delete does, one
    call per icon so a refusal is told per icon); onto Files, a file, a launcher, an empty cell or the dragged icons' own cells it is the
    repositioning drop above. Files and Trash are never moved: dragged with real files onto a folder or the Trash they stay and the files
    go; dragged alone onto one, nothing happens.
    - A move is checked and done in three steps, one process each, in order: `stat -c %d -- SRC FOLDER/.` (the device of the file itself, a
      link not followed, and of the folder, `/.` following a link to one: `Model.deviceVerdict`), `test ! -e DEST -a ! -L DEST`, then
      `mv --update=none-fail -t FOLDER -- SRC`, one argv per icon, absolute paths, `--` before the operand, never a shell string.
    - **A folder on another disk is refused** (written 2026-12-23): `mv` between two file systems copies and then deletes, with no
      progress shown and a half-done state when it fails (a partial copy, or a copy and the original both there). So when the two
      devices differ (`stat`'s `%d`, which also differs for a mount point, and for a Btrfs subvolume, where `rename` fails the same way)
      the move never starts and the icon says a red **Different disk** for 3.5 s. Output that is not two numbers counts as "unknown": not
      moved, **Could not move**. Use the file manager for such a move. Dropping onto the Trash is not checked (`gio trash` decides for itself).
    - **A link to a folder is a drop target** (as in file managers): `mv -t LINK` follows the link into its folder, and so do the name
      check and the disk check (`/.`). The icon shown, highlighted and named is the link's. A folder dropped onto a link that leads back to
      it is refused by `mv` itself (**Could not move**). The files really leave the desktop for wherever the link points.
    - It **never replaces or merges** (measured with coreutils 9.12: `none-fail` refuses with exit 1 for any existing name, an empty
      folder of that name and a dangling link included; mv itself refuses a folder into its own subfolder; a symlink is moved as a
      link, a leading dash is only a name). Before the `mv`, `test ! -e DEST -a ! -L DEST` tells a taken name from any other failure:
      the icon stays and its name is replaced for 3.5 s by a red **Already exists** (or **Could not move** for any other refusal), the
      style of the rename's red hint. The rules (`Model.canMoveInto`) also refuse a built-in entry, a folder into itself or one of its own
      descendants, into something that is not a folder, and into the folder it is in. `--update=none-fail` is
      new in coreutils 9.5 (`--update=VALUE` itself in 9.3; GNU NEWS), and 9.6 fixes `cp` rejecting it as an invalid option (`mv` in 9.5 not
      checked). On an older `mv` the option is rejected, exit 1, nothing moved: a move fails safely with **Could not move**, a rename with
      **Could not rename**. It does not skip with exit 0.
    - The remembered places of the files that left the desktop are dropped at once, in every screen size (`Model.forgetKeys`).
    - Not done: a drop onto a folder while *Auto arrange icons* is on (dragging is off then), and a drop onto a `.desktop` launcher
      (a launcher is not a folder).
  - *Two icons never share a cell.* An icon dropped on a cell that another icon holds takes the **nearest free cell** (distance in cells; on a
    tie the higher row, then the left one). The cell it came from counts as free, so a drop on a neighbour may bring it back where it was.
    Files and Trash move like the others (they are entries; Files and Trash are never renamed or deleted).
  - *Remembered per entry*, in `${XDG_STATE_HOME:-~/.local/state}/omadows/desktop-icons.json`, never in the desktop folder. The key is `files`,
    `trash`, or `name:` + the file name (not the kind, so a `chmod +x` that makes a launcher keeps the place); the value is the cell
    `[col, row]` (column 0 at the left edge, row 0 at the top). **One layout per screen size** (version 2): the memory is filed under the
    monitor's logical size in pixels, `"WIDTHxHEIGHT"` as Qt reports it (a scale factor is already in it, so the same grid is the same
    layout), and switching to another monitor or resolution keeps each one's own places:
    ```json
    { "version": 2, "autoArrange": false, "layouts": { "1920x1080": { "files": [4, 1], "name:holiday.png": [0, 5] }, "1280x800": { "files": [0, 0] } } }
    ```
    A size never seen has nothing remembered: it starts from the automatic layout, and the first drop on it remembers where the icons are.
    `autoArrange` is one switch for all sizes. A **version 1** file (one `cells` map for any screen, written by the first version of the drag)
    is read as it was: its map becomes the entry of the size in use at the first start (`parseState` returns it as `legacy`; the service
    files it under `sizeKey`), and the next write is version 2. Nothing is written just for the migration. At most 64 sizes are read.
    It is read once at start and written (a temporary file, then a rename: FileView's `atomicWrites`; the folder is made first) when an icon is
    dropped, a file is renamed (it keeps its place under the new name, in every size) or Auto arrange is switched. Nothing is written otherwise, and
    nothing is read from or written to the desktop folder. A file that is missing, not JSON, or not an object counts as none; an entry with a
    bad cell is dropped and the others kept; the next write replaces what was wrong. Nothing in it can be an escape: the file holds numbers
    and names, and the names are only compared.
  - *Where an icon is drawn* is a function of the entries, the memory, the grid and the switch (`arrange`), recomputed at every change: an icon
    with a remembered cell that is in the grid and free takes it; the others that have one take the nearest free cell (so a smaller
    screen or a bar that grew re-fits icons **without forgetting** the stored cell: a bigger screen later brings them back); an icon with no
    remembered cell (a new file) takes the first free cell in the automatic order (down a column, then to the right). More icons than cells
    carry on past the last column, as the automatic layout always did. On a drop, the icons with no remembered cell are remembered where they
    are drawn, so that moving one icon does not let a later change of the folder shuffle the others.
  - *Forgetting.* At each write the memory (of every size) keeps only the entries on the desktop now, and only while the desktop folder exists and its listing
    is ready (a missing or still loading folder lists nothing, and that must not erase the memory). A file taken off the desktop and put back
    later has therefore lost its place when something was written in between.
  - *Auto arrange icons* (right-click on the empty desktop, a switch with a tick; default **off**, so free positioning, as Windows): on, the
    icons are laid out automatically and dragging is off; the stored cells are kept untouched, and off again restores them. The choice is
    in the same file (`autoArrange`). No sort options (name, type, date) were added.
  - `./extras off desktop` and `./uninstall.sh` leave this file alone: it is the user's data.
- **A `.desktop` file runs only when it is executable** (as GNOME and KDE do; `DesktopModel.entryFor` is the one rule). The folder model gives no
  mode, so the service runs `find -L DIR -maxdepth 1 -type f -name '*.desktop' -executable -print0` after each listing; those paths are
  launchers: shown under their `Name=` and `Icon=` and started with `gio launch`. Any other `.desktop` file is a plain file: its real name
  with the suffix, the generic icon, a double click opens it with the default handler (an editor here, `gio mime application/x-desktop`),
  so a download named `invoice.desktop` with `Name=invoice.pdf` cannot pass for a PDF or run. The double click checks again
  (`test -f PATH -a -x PATH`) before launching, because the icon may be a moment old (a `chmod` does not wake the folder watcher).
- **Qt's `FolderListModel` shows the shell's working directory (probably `$HOME`) while its `folder` is empty, unset or missing** (measured with
  `qml6`: a missing `file:///nonexistent` came back as the current folder, with its files). So the models are pointed at a folder only after
  `find -maxdepth 0 -type d` says it exists (asked when the desktop folder is known, on Refresh, after New folder and Delete, and every 5 s
  while the desktop folder or the Trash is missing, so one made later is watched then), and a list is never trusted for what it is: only
  entries whose parent is the desktop folder are drawn (`desktopEntries`), and the Trash is full only when `Trash/files` exists and the first
  entry lies in it (`trashHasEntries`). Refresh points each model at the home folder and back to make Qt list again; what it lists meanwhile is ignored.
- **Rename is `mv -T --update=none-fail -- OLD DIR/NEW`**, not `gio rename`: that takes no `--`, so a name starting with `-` was read as an option
  (`gio: Unknown option -b`), and `gio move`, the other candidate, silently replaced an existing file (tried). `mv` gets absolute paths, `-T` never
  moves into a folder of that name, `none-fail` refuses to replace anything with exit 1 (coreutils 9.5 or newer; an older `mv` rejects the
  option with exit 1 and moves nothing, so the rename fails safely). A refused rename keeps the editor open on the old name, with a red border and "Could not rename" under it. The editor
  stays up while the command runs, and a list change while a name is typed waits until the rename ends (the icons are recreated on a change
  and would drop the editor).
- **Open in Terminal** opens in the desktop folder when it exists, else in the home folder.
- **A video wallpaper does not take the icons' clicks.** While one plays, Omarchy's background maps a transparent full-screen surface
  (namespace `omarchy-background`, Bottom layer) for the double clicks. Both are on the Bottom layer and the later one lies above the earlier,
  so that one, mapped after ours, took every click. Hyprland reports `openlayer>>omarchy-background` (Quickshell's `Hyprland.rawEvent`);
  then the plugin moves its surface to the Background layer and, 100 ms later, back to Bottom (`set_layer`: Hyprland stacks it as the newest
  of the Bottom layer, and the surface is never unmapped, so no icon blinks). It waits while a name is typed, a menu is open or a band is
  dragged, then does it. Hyprland keeps the pointer's focus where it was until the pointer moves, so the first click after the video starts may
  still go to the old surface if the pointer has not moved since (a real pointer always moves first). Seen in the nested session with a stand-in
  surface made by a second Quickshell config (before: click dead; after: works; also when it closes, when it opens during a menu or a rename).
- **Double click on the empty desktop still opens the wallpaper picker.** The Bottom layer lies over Omarchy's Background layer and
  takes its clicks, so the plugin passes that one on (the same `omarchy-shell shell summon` call).
- **Pure logic in `DesktopModel.js`** (no Quickshell): desktop folder resolution, entries and their sort, icon names and the search for
  them, the grid, where each icon sits and where a dropped one lands (`arrange`, `drop`, `nearestFree`), the state file's format
  (`parseState`, `serializeState`, `pruneStored`), the rubber band, the selection, "New folder" naming, name validity, the two menus, and every command's argv. It loads
  in the shell and under Node (`tests/desktop_model.test.js`).
- **Icons**: a launcher's own icon through `Quickshell.iconPath` (the shell's app icons), everything else found by name in the icon
  theme the desktop uses (GNOME's `icon-theme` setting, which Omarchy and `--appearance` keep, so the Win11 icons when `--appearance`
  is on), then AdwaitaLegacy, Adwaita and hicolor: one `find` run at start and on Refresh, ranked by `pickIcons`. AdwaitaLegacy comes
  before Adwaita because Adwaita's scalable SVGs drew as black squares for the trash and the executable icon in the test session (the
  same files Omarchy's icon index works around for `application-x-executable`, citing QtSvg's clip paths).

## Why this and not something else

| Option | Why not |
|---|---|
| `pcmanfm-qt --desktop`, `xfdesktop`, `nemo --desktop` | **Not tried**; this is reasoning, not a measurement. Each is a separate desktop-manager program with its own wallpaper handling, settings and theme engine, which would sit beside Omarchy's background and theme switching and would not follow the Omarchy theme's colours; it is one more program to keep running. (Here `nemo` is installed, `pcmanfm-qt` and `xfdesktop` are not.) |
| A mask so that only the icons take input | A right click on *empty* desktop needs input there too, so the surface takes the whole screen. (Omarchy's own background does the same.) |
| `gio list` / `inotifywait` for the folder | `Qt.labs.folderlistmodel` gives names and watches the folder in-process, so a file added by any program shows up with no polling and no parsing of a text format. |
| Mime icons through `gio info` per file | A process per file; an extension table is enough for a desktop and is tested. |
| A GTK or Qt Widgets menu | Not themeable like the shell's; the menu is plain QML in the shell's own style. |
| `Exclusive` keyboard focus during a rename | An invisible text field would hold the keyboard hostage until it ends. Used for the first 300 ms only (Hyprland then gives the keyboard to the field without a click), then `OnDemand`: a click on any window takes the keyboard back at once, and the name typed so far is kept. Seen in the test session. |
| `Exclusive` keyboard focus during a drag | Taking it in the middle of a drag made Hyprland end the pointer grab at once. `OnDemand` keeps the drag and still delivers Escape. |

## Limits (v0.1)

- One monitor carries the icons; the others show the wallpaper only.
- Icons are dragged to a cell (see above): no free pixel positions, no sort or view options (name, type, date), no icon size choice.
  The position of an icon taken off the desktop and put back is forgotten.
- The icons sit on the leftmost monitor's grid only; the layout is remembered per screen *size* (width x height), not per monitor: two
  monitors of the same size, in turn, share one layout. A size never seen starts from the automatic layout, not from a scaled copy of another.
- No drag and drop of files onto the desktop, no copy and paste, no Empty Trash and no Restore (Trash opens the folder of trashed files in
  the file manager as a plain folder: `trash:///` has no handler here), no thumbnails; file icons come from the extension, not the content.
- The keyboard works only in the rename field: no F2, Delete, Enter or arrows on icons, and Escape does not close a menu (a click outside does).
- **Double right click on the empty desktop** no longer opens the theme picker (the first click opens the menu); Personalize > Theme does.
- Delete does not ask first (the file goes to the trash).
- No "Display settings" entry: Omarchy has no such screen.
- Where the desktop folder is the home folder (Omarchy's default) the plugin uses `~/Desktop` instead, so files of the home folder are not shown.
- A `.desktop` launcher shown as executable keeps that until the folder changes or Refresh; a launcher whose bit was just removed is caught by
  the check at the double click, and opens as a file.
- A desktop folder deleted and made again while the shell runs is watched again only after Refresh.
- Known rough edges from review, left as they are: menus near a screen edge, and a menu that stays open after a click on another monitor.
- Dragging a file out to another application is not done; a drop onto a folder works only with Auto arrange off (dragging is off with it on).
- Verified only in the nested test session (software rendering, scratch home; the drag, Escape, the hint, the moves, the Trash and two sizes by `hyprctl` on the session's own monitor; 2026-12-23: with 110 icons a release over the overflow cells of the right-hand strip moved nothing, a file appearing in the middle of a drag ended it with the keyboard back to none, a link to a folder on `/dev/shm` said "Different disk" and a link to a same-disk folder took the file); not on the real desktop, a real GPU, several monitors (a pointer really past the screen's edge is covered by the Node tests only: the session has one monitor), a mount point or a Btrfs subvolume,
  StartBar's taskbar or a real Super+D.
