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
- **No keyboard focus**, except while an icon is being renamed (below).
- **One monitor: the leftmost (then topmost) one**, whatever has the focus, so icons never jump when the focus moves. Hyprland has no
  primary monitor.
- **Icons go inside the room the bars leave** (`hyprctl -j monitors` → `reserved`, read again when a layer opens or closes), so none
  hides under the top bar or the taskbar.
- **What is drawn**: `Files` (the home folder), `Trash`, then the entries of the desktop folder (folders first, names in natural order),
  in a grid from the top left, down a column and then to the right (Windows' auto arrange). Labels under the icons, two lines at
  most, white with a text shadow so they read on any wallpaper. Selection and the rubber band use the theme's accent; menus use the
  theme's popup colours, so `omadows` and `omadows-light` each get their own.
- **The desktop folder** is what `xdg-user-dir DESKTOP` says, unless that is empty, not absolute or the home folder itself: then
  `~/Desktop`, which `New > Folder` creates when it is missing.
- **Actions**: single click selects (Ctrl+click adds, a drag on the empty desktop draws a band), double click opens
  (`omarchy-launch-app -- gio open PATH`; a `.desktop` launcher `gio launch PATH`; every command is an argv list, never a shell string).
  Right-click on empty desktop: Refresh, New > Folder, Open in Terminal, Personalize (`omarchy-menu summon appearance`). Right-click on
  an icon: Open, Rename, Delete (`gio trash`, no confirmation, undoable from the trash). `New > Folder` makes "New folder" (or "New
  folder (2)"…) and puts it in rename mode with the name selected.
- **Double click on the empty desktop still opens the wallpaper picker.** The Bottom layer lies over Omarchy's Background layer and
  takes its clicks, so the plugin passes that one on (the same `omarchy-shell shell summon` call).
- **Pure logic in `DesktopModel.js`** (no Quickshell): desktop folder resolution, entries and their sort, icon names and the search for
  them, the grid, the rubber band, the selection, "New folder" naming, name validity, the two menus, and every command's argv. It loads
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

## Limits (v0.1)

- One monitor carries the icons; the others show the wallpaper only.
- Icons are auto-arranged: no dragging them, no remembered positions, no sort or view options, no icon size choice.
- No drag and drop of files onto the desktop, no copy and paste, no Empty Trash and no Restore (Trash opens the folder of trashed files in
  the file manager as a plain folder: `trash:///` has no handler here), no thumbnails; file icons come from the extension, not the content.
- The keyboard works only in the rename field: no F2, Delete, Enter or arrows on icons, and Escape does not close a menu (a click outside does).
- **Double right click on the empty desktop** no longer opens the theme picker (the first click opens the menu); Personalize > Theme does.
- Delete does not ask first (the file goes to the trash).
- No "Display settings" entry: Omarchy has no such screen.
- Where the desktop folder is the home folder (Omarchy's default) the plugin uses `~/Desktop` instead, so files of the home folder are not shown.
- Verified only in the nested test session (software rendering, scratch home); not on the real desktop, a real GPU, several monitors,
  StartBar's taskbar or a real Super+D.
