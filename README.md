# omadows

Windows 11 muscle memory and looks for [Omarchy](https://omarchy.org), for people who are new to Linux.
It is a *look*: Windows-style shape, keys and behaviour, with two Omarchy themes of its own (dark and light) and an install
script, and it can dress any other Omarchy theme (`./dress`, below). Words used throughout: a **theme** is Omarchy's colours and
wallpapers; the **look** is what Omadows adds on top; a **dressed theme** is another theme rendered for the look
(`windows-<theme>`). Nothing of Omarchy's is edited, so `omarchy update` keeps working. Sibling of
[omatosh](https://github.com/bmaltais/omatosh), the macOS-like one.

*Not affiliated with, endorsed by or sponsored by Microsoft. Windows is a trademark of Microsoft.
omadows uses no Microsoft wallpaper, font, icon, sound or logo; the name only says what the look is going for.*

## What you get

- **Look**: quiet neutral surfaces in the style of Windows 11 (`#202020` dark, `#f3f3f3` light), a Fluent-like blue
  accent (`#2b88d8` / `#0067c0`) on the focused window's 1px border, 8px rounded corners, a soft shadow, light blur.
- **Titlebars**: title on the left; minimize, maximize and close on the right, as plain glyphs.
- **Terminals**: foot and Ghostty colours to match. The dark ones are 95% opaque with blur (a hint of Mica); the
  light ones are solid.
- **No wallpapers**: the look ships none. Each theme has no `backgrounds/` folder, and Omarchy then draws a background from the
  theme's colours. To get wallpapers, pick themes from the Omarchy marketplace: `omarchy theme install URL`, then
  `./dress --install URL` to wear the look (with [omalook](https://github.com/bmaltais/omalook): `omalook dress --install URL`), or dress a local theme with `./dress THEME`.
  To make the accent match whichever wallpaper is set, run [`./accent --from-wallpaper`](#accent).
- **Fonts**: the titlebar uses Selawik, else Inter, else Noto Sans, else the system sans-serif. Nothing is bundled.
- **Inside apps** (opt-in, `--appearance`): a Fluent GTK theme, Win11-style icons, a white cursor set drawn for omadows and the
  Selawik UI font. See [Inside apps](#inside-apps).
- **Taskbar** (opt-in, `--taskbar`): [StartBar](https://github.com/bmaltais/StartBar) set up like the Windows 11
  taskbar, and a tap of Super for its Start menu (Omadows' or StartBar's own). See [Taskbar](#taskbar).
- **Top bar** (opt-in, `--topbar`): with StartBar's Quick Settings and tray overflow on the taskbar, Omarchy's top bar
  drops the network, bluetooth, audio and tray icons it would show twice. See [Top bar](#top-bar).
- **Alt+Tab** (opt-in, `--switcher`): a Windows 11-style window switcher, a card with one tile per window, in place
  of Omarchy's blind focus cycling. See [Alt+Tab](#alttab).
- **Win+Tab** (opt-in, `--taskview`): a Windows 11-style Task View, every window of the monitor as a tile grouped by
  workspace. It is the shell plugin [omaview](https://github.com/bmaltais/omaview), a separate repo that `--taskview`
  fetches. See [Win+Tab](#wintab).
- **Desktop icons** (opt-in, `--desktop`): Files, Trash and the files of your desktop folder on the desktop, and a Windows 11-style
  right-click menu (New folder, Open in Terminal, Refresh, Auto arrange icons, Personalize), and icons you can drag to where you want
  them. See [Desktop icons](#desktop-icons).
- **Accent from the wallpaper** (a command, `./accent`): the accent colour follows the wallpaper, as Windows' automatic
  accent does. See [Accent](#accent).
- **Notifications** (with the look): Omarchy's notification cards in a Windows 11 toast's colours: a Fluent card surface
  (`#2b2b2b` dark, `#fbfbfb` light), one hairline border, rounded corners, the accent on the timer. See [Notifications](#notifications).
- **Sounds** (opt-in, `--sounds`): a short sound on each notification, from two CC0 files or your own. They are not
  Windows sounds. See [Notifications](#notifications).
- **Keys**: see below.

## Install

```bash
git clone <this repo>
cd omadows
./install.sh --floating --appearance --taskbar --topbar --switcher --taskview   # all are opt-in (add --sounds for notification sounds, --desktop for desktop icons); without them nothing else of yours is changed
```

`--floating` makes windows float by default, as in Windows: titlebars, dragging and snapping only apply to
floating windows. It sets Omarchy's default workspace layout (Appearance > Workspace Layout); `uninstall.sh`
puts the earlier one back. Workspaces with windows on them keep their current layout.

`--appearance` is described under [Inside apps](#inside-apps), `--taskbar` under [Taskbar](#taskbar), `--topbar` under
[Top bar](#top-bar), `--switcher` under [Alt+Tab](#alttab), `--taskview` under [Win+Tab](#wintab), `--desktop` under [Desktop icons](#desktop-icons).

It copies `omadows` and `omadows-light` into `~/.config/omarchy/themes/`, and refuses to overwrite a folder of
that name that it did not make. It does not switch theme. Do that with:

```bash
omarchy theme set omadows          # or: omarchy theme set omadows-light
```

Do not use `omarchy theme install <url>` for these: Omarchy drops Lua files and terminal configs from a theme
installed that way, and omadows needs both. Without the Lua part you would get Omarchy's own titlebars and
no Windows keys, with the colours only.

## Keys

| Key | Does | Replaces in Omarchy |
| --- | --- | --- |
| Super+E | Files | (free) |
| Super (tap) | Start menu (needs StartBar; see [Taskbar](#taskbar)) | (free) |
| Super+D | Show desktop (needs [StartBar](https://github.com/bmaltais/StartBar); otherwise the key is left as Omarchy has it) | Agent dialogue, moved to Super+Alt+D |
| Super+L | Lock the screen | Cycle workspace layout, moved to Super+Shift+L (Super+Alt+L still goes back) |
| Super+I | Omarchy's settings menu | Switch input language, moved to Super+Alt+I (Super+Shift+I still goes back) |
| Super+V | Clipboard history | Universal paste, moved to Super+Alt+V |
| Super+Shift+S | Region screenshot, copied and saved | Google Maps web app, moved to Super+Alt+Shift+S |
| Ctrl+Shift+Esc | Task manager (btop in a terminal) | (free) |
| Alt+F4 | Close the window | (free) |
| Alt+Tab / Alt+Shift+Tab | Window switcher (needs `--switcher`; see [Alt+Tab](#alttab)) | Focus the next / previous window, with nothing on screen |
| Super+Tab | Task View (needs `--taskview`; see [Win+Tab](#wintab)) | Next workspace, moved to Super+Ctrl+Right (previous: Super+Ctrl+Left; Super+Shift+Tab still goes back) |
| Super+Left / Right | Snap a floating window to the left or right half | Move focus |
| Super+Up | Maximize a floating window | Move focus |
| Super+Down | Restore a maximized floating window, else minimize it | Move focus |

Tiled windows keep Omarchy's focus keys on the arrows. Omarchy's own Super+Q and Super+W still close.
The third column says where a displaced action went ("moved to"). A key that your own `~/.config/hypr/bindings.lua` already binds is left to you: omadows skips it, and does not move what it displaced (a commented-out line is not a bind). To keep
Omarchy's keys altogether, make an empty file:

```bash
mkdir -p ~/.config/omadows && touch ~/.config/omadows/no-keys
```

The keys are loaded by the look's themes (`omadows`, `omadows-light` and dressed ones), so switching to a theme that is not
one of them brings Omarchy's keys back, and uninstalling removes them.

## Taskbar

`./install.sh --taskbar` needs [StartBar](https://github.com/bmaltais/StartBar), enabled in Omarchy's shell, and
`jq`. It sets these keys in StartBar's entry (`io.github.bmaltais.startbar`) of `~/.config/omarchy/shell.json`
and no others (nine with a StartBar that has the Super tap, eleven with one that also has the Quick Settings flyout and the tray overflow, thirteen with the Task View button too; key names and types as in StartBar's `docs/SETTINGS.md`):

| Key | Value | Why |
| --- | --- | --- |
| `alignment` | `"center"` | Start button and icons in the middle, as in Windows 11 |
| `position` | `"bottom"` | the bottom edge |
| `autoHide` | `false` | always visible |
| `showClock` | `true` | clock at the right end |
| `groupWindows` | `true` | one icon per app, hover for its windows |
| `snapLayouts` | `true` | snap layouts in a window's menu, and Super+Z |
| `startHoverOpen` | `false` | the Start menu opens on a click (or a tap of Super), not by hovering |
| `opacity` | `0.85` | a hint of see-through |
| `startOnSuperTap` | `true` | StartBar opens Start on a tap of Super itself (only where the installed StartBar has the setting, see below) |
| `showQuickSettings` | `true` | StartBar's Status button and Quick Settings flyout (network, volume, battery; tiles, brightness, volume) at the right end of the taskbar, before the clock (only where the installed StartBar has it, see below) |
| `showTray` | `true` | StartBar's `^` tray overflow button and flyout (the status icons of running apps) at the right end of the taskbar, before the Status button (only where the installed StartBar has it, see below) |

Your pins, workspace sections, focus-follows-mouse and every other key, and every other plugin, stay as they are. It
never creates `shell.json` or StartBar's entry: if either is missing it says so and does nothing. The file is
rewritten through a temporary file in the same folder. StartBar picks the change up live.

**Super key.** With StartBar installed, a tap of Super (pressed and released alone) opens the Start menu
(`omarchy-shell io.github.bmaltais.startbar startMenu`). It is the release of Super itself, and Omadows decides
whether the hold was a chord from three signals: another key went down (Hyprland's `input.keyboard.key` event, so
Super+E, Super+V and the like, whose clipboard picker takes the key releases, never open Start); a Super+mouse bind was
used (Omadows adds a transparent, non-consuming twin of Omarchy's move, resize and workspace-scroll binds that only marks
the hold); or the active window is at another position or size than when Super went down (a backstop for a drag or resize
whatever bind did it). A bare tap, even with the pointer moved, still opens Start. This
part is a key, so it comes with the look (no flag), not with `--taskbar`; the no-keys file turns it off.

**Who implements the tap.** Newer StartBar versions (with `SuperTap.lua` in the plugin folder) can do the same tap
themselves, from its `startOnSuperTap` setting (off by default; its `docs/keyboard.md` has the contract). Two taps
would toggle Start twice, so there is only ever one:

- `startOnSuperTap` is `true` in StartBar's entry of `shell.json`: StartBar's tap. Each time Hyprland loads its config
  the look reads the setting and then binds neither Super key and listen to no key events or Super+mouse chords for the
  tap. (Super+D, Show desktop, stays Omadows'.) Anything unclear (no `shell.json`, not JSON, no StartBar entry, a value
  other than `true`) counts as off.
- Otherwise (setting off or absent, StartBar older than the setting such as 2.0.2, or no StartBar plugin folder
  with `SuperTap.lua`): Omadows' own tap, as above.

`--taskbar` (`./extras on taskbar`) sets `startOnSuperTap` to `true` only when the installed StartBar has
`SuperTap.lua`, so StartBar's tap is the one in use; with an older StartBar the key is not touched and Omadows' tap
keeps working. A change of the setting takes effect at the next Hyprland config reload (until then the tap that was
loaded keeps working; nothing fires twice).

**Quick Settings.** `--taskbar` also sets `showQuickSettings` to `true` only when the installed StartBar has
`QuickSettingsView.qml` in its plugin folder (a StartBar release with the flyout; older ones, such as 2.0.2, are left
untouched). StartBar then shows its Status button at the right end of the taskbar, before the clock, and a left click
opens the Quick Settings flyout. Like every other key it is recorded and put back by `uninstall.sh` and
`./extras off taskbar`, including when StartBar was updated or downgraded between the two runs.

**Tray.** `--taskbar` also sets `showTray` to `true` only when the installed StartBar has `TrayView.qml` in its plugin
folder (older ones are left untouched). StartBar then shows a `^` button before the Status button, as Windows does, and a
click opens a flyout with the tray icons of running apps. Recorded and put back exactly like `showQuickSettings`.

**Task View button.** `--taskbar` also sets `showTaskView` to `true` and `taskViewCommand` to
`omarchy-shell shell toggle io.github.bmaltais.omaview`, but only when the installed StartBar has `TaskViewButton.qml` in
its plugin folder **and** omaview (see [Win+Tab](#wintab)) is installed and enabled: no button that does nothing. StartBar
then shows Windows' Task View button next to Start, and a click runs the command. Run `./extras on taskview` before
`./extras on taskbar` (`extras on all` does), or run `./extras on taskbar` again afterwards. `./extras off taskview` puts
these two keys back at once and leaves the rest of the preset. Recorded and put back exactly like `showQuickSettings`.

**Undo.** The first `--taskbar` records each key's earlier value, or that it was absent, in
`~/.local/state/omadows/taskbar.json`; running it again does not record the preset as the original.
`./extras off taskbar` (and `uninstall.sh`) puts each key back, or deletes it if it was absent. `./extras off taskview` alone
puts back its two keys only where they still have the preset's value: a value you changed since is left alone and reported.

### Your tweaks are remembered

Change the taskbar in the Windows look (icons to the left, another opacity, the clock off) and switch to stock or macOS
with [omalook](https://github.com/bmaltais/omalook): those looks get their own StartBar settings, and `omalook set windows`
brings yours back. omalook does the remembering, for the Windows look, the macOS look and stock alike; its README
("Your tweaks are remembered per look") has the rules and the limits. omadows only says which keys its preset sets:
`./extras keys` (the preset as JSON, for the StartBar this machine has). It keeps no memory of its own any more; the file
`~/.local/state/omadows/taskbar-memory.json` of an earlier omadows is imported by omalook once and removed.

Not remembered by omadows: the wallpaper (Omarchy remembers it per theme, in `~/.local/state/omarchy/theme-backgrounds`),
the accent (`./accent` keeps its own record) and rearrangements of the top bar (`--topbar` puts its entries back as they were).

## Top bar

StartBar's Quick Settings (Status button at the right end of the taskbar) shows network, volume and battery, and its
`^` tray overflow shows the tray icons, which Omarchy's top bar shows too (see [Taskbar](#taskbar)).
`./install.sh --topbar` (`./extras on topbar`; run after `--taskbar`, which is what sets the two keys) takes these
widgets off the top bar's layout in `~/.config/omarchy/shell.json`, from whichever section holds them, each only while
the StartBar feature that replaces it is on in StartBar's entry:

- `omarchy.network`, `omarchy.bluetooth` and `omarchy.audio`, while `showQuickSettings` is `true` (Quick Settings shows them);
- `omarchy.tray`, while `showTray` is `true` (the `^` overflow shows the tray icons).

The two are independent: with only one on, only its widgets go; with neither on, or with a StartBar that has neither, it
changes nothing and says so. Everything else stays where it is, in the same order: **`omarchy.power` (the power menu and
profiles), `omarchy.monitor`, the Omarchy plugin widgets (`omarchy.tailscale`, `omarchy.agents`, and your own plugins)**, the clock, and every other widget. They are kept because StartBar cannot
host them: Quick Settings is network, volume, battery, brightness and tiles, and the `^` flyout holds tray icons only;
neither has a power menu, system monitor or room for another plugin's widget.

**Undo.** Each removed widget's section, index and whole entry (with its options) are recorded in
`~/.local/state/omadows/topbar.json`. `uninstall.sh` and `./extras off topbar` put each back at that section and index
(or last, when the section is now shorter), except one you have put back on the bar yourself, which stays where you put
it (reported). Entries omadows did not remove are never touched. A second run changes nothing, and it works in either
order with `--taskbar`: if you turn a StartBar feature off later, its top bar entries stay removed (`./extras status topbar`
says so) until `./extras off topbar`. A `shell.json` that is not valid JSON is refused and left as it is; the file is
written through a temporary file that replaces it, the way Omarchy's own `omarchy bar` commands do (Omarchy has no
`omarchy bar remove`, so this edits the file).

**To keep the tray on the top bar** (and still drop the other three), set `showTray` to `false` in StartBar's entry of
`shell.json` before `--topbar` (running `--taskbar` again sets it back to `true`). Putting `omarchy.tray` back on the bar
by hand works only until the next `--topbar` run, which removes it again while `showTray` is `true`.

**To keep all the top bar icons**, leave out `--topbar`, or with omalook: `omalook set windows --extras floating,taskbar,appearance,switcher`
(the default list includes `topbar`); `./extras off topbar` puts them back at once, and `omalook set stock` does too.

## Notifications

**Look (no flag).** Omarchy's shell draws notifications itself (its `notifications` plugin; there is no mako or swaync), and
a theme may replace the `[notifications]` section of the shell's `shell.toml` by shipping `shell.notifications.toml`. Each
theme of the look does, so a card gets the Windows 11 toast surface, a 1px hairline border and the theme's text colour; its
timer line (`countdown`) is left out on purpose, so it follows the accent, also one set with [`./accent`](#accent).
Corners follow Hyprland's rounding, which the look sets to 8px. A [dressed theme](#dress-any-omarchy-theme-experimental) gets the
same card, the dark or the light one by its mode (a copy of the file, whose colours are the fixed Fluent ones, not the source
theme's); `./dress`, the redress hook and `./dress --refresh-modules` put it there. Switching to another theme brings Omarchy's own cards back.

**Not possible without editing Omarchy's files, so not done:** the card's place (Omarchy's are at the top right, below the
top bar; Windows' are at the bottom right), the slide-in from the right (Omarchy's own scale animation stays), the time on
screen (5 s low, 8 s normal; a sender can ask for longer) and the font (the shell's). Action buttons exist already: Omarchy
shows up to three (`omarchy-notification-send --action`). Details and sources: [`docs/notifications.md`](docs/notifications.md).

**Sounds (opt-in).** Omarchy plays no sound for a notification. `./install.sh --sounds` (or `./extras on sounds`) installs a
small user service, `omadows-sounds`, that listens on the session bus and plays a short sound for each notification: one
for a normal one, one for a critical one. It stays quiet during Do Not Disturb and for Omarchy's own confirmations (volume,
brightness), transient cards and cards that only update another. Normal notifications closer than a second are one sound; a
critical one is not held back by that window (Do Not Disturb silences both). A player that hangs is killed after 5 s, and at most 4 run at once. While Do Not Disturb is on, the
service asks the shell at most every 3 s (a switch can take that long to be noticed). (It does not mirror Omarchy's silencing under a
fullscreen window.) The two files shipped are CC0 sounds from a game-art pack, credited in `CREDITS.md`; **they are not
Windows sounds**, and nothing from Microsoft is used. To use your own, put `notification.ogg` (or `.wav`, `.oga`, `.flac`,
`.mp3`) and `critical.ogg` into `~/.config/omadows/sounds/`; yours win, and omadows never touches that folder. The player is
`pw-play`, else `paplay`, `mpv` or `ffplay`. `./extras off sounds` and `uninstall.sh` stop and remove the service and the
installed copy.

To try it, after `./extras on sounds`: `omarchy-notification-send --app-name test "Test" "A test notification"` shows a card and
plays the sound (without `--app-name` the sender is `omarchy-action`, which is silent on purpose). With Do Not Disturb on
(`omarchy-shell notifications isDnd` prints `on`) Omarchy shows no card and this service stays silent too: turn it off with
`omarchy-toggle-notification-silencing` first; `~/.local/share/omadows/sounds/omadows-sounds play notification` plays only the sound.

## Alt+Tab

`./install.sh --switcher` installs a shell plugin, `io.github.bmaltais.omadows-switcher` (the folder `plugin-switcher/`),
into `~/.config/omarchy/plugins/` and enables it with `omarchy plugin enable`. Until then Alt+Tab is Omarchy's own
`cycle_next`, which changes focus and shows nothing. With the plugin, the look takes Alt+Tab and Alt+Shift+Tab for it
(it loads at `omarchy theme set`, so run that again after installing).

**What you see and do.** A card appears in the middle of the monitor you are working on, with one tile per window
of that monitor, from every workspace: a live picture of the window, its app icon and its title. The card is the theme's
own background, a little see-through (blurred behind it where Hyprland's blur is on), and the selected tile has a border and fill in the
theme's accent. Hold Alt:

| Key | Does |
| --- | --- |
| Tab / Shift+Tab | next / previous tile; the tiles are in most-recently-used order and the window you are in comes first, so one Tab selects the window you were in before |
| Left, Right, Up, Down | move between tiles (Up and Down a whole row, once there are more tiles than fit one row) |
| the mouse | moving it over a tile selects it; a click focuses that window; a click beside the card calls it off |
| release Alt | focus the selected window (switching workspace if it is on another one) and close the card |
| Escape | call it off, nothing changes |

A quick tap of Alt+Tab (Alt let go within a tenth of a second) switches to the previous window and never draws the
card. A *minimized* window (Omarchy's minimize moves it to `special:minimized`) is listed with a "Minimized" badge and,
when picked, comes back to the workspace you are on, the way Omarchy's dock brings it back. A *scratchpad* window is
listed with a badge. Windows hidden by StartBar's Show desktop, or on any other special workspace, are left out: focusing
one would show all of them. Holding Tab does not repeat.

**How it sees the keys, and why.** Three ways to see the release of Alt were weighed:

1. *A layer-shell card that takes the keyboard* (`keyboardFocus: Exclusive`) gets the Alt release as an ordinary key
   event. Rejected: the card appears some tens of milliseconds after the key press, because the key reaches the shell through a
   new `omarchy-shell` process, so a quick tap lets go of Alt before the card has the keyboard and the release goes to the old
   window; the card would be left up. And a hung or crashed shell would hold the keyboard.
2. *A Hyprland submap* for the session. Rejected: it switches off every other bind while it lasts, and one that is
   never reset is worse than a stuck card.
3. **Hyprland's own keys (chosen).** `lua/omadows_switcher.lua` binds Alt+Tab, Alt+Shift+Tab and the release of Alt (a
   transparent release bind that ignores modifiers, the form Omarchy's push-to-talk keys use: a plain release bind is
   skipped once another key was released during the hold). The compositor knows exactly when Alt goes up, so there is
   no race with the card. The card has **no keyboard focus at all**; the arrow keys and Escape are binds that exist
   switched off and are switched on only while a session is open.

Each key sends the plugin one message, `omarchy-shell io.github.bmaltais.omadows-switcher sync SESSION N H V FINAL`,
carrying the whole state of the session (net left-right and up-down steps, whether it ended) and a counter. They are
separate processes and can arrive out of order; the plugin drops a message older than one it has seen, and loses
nothing by it (`plugin-switcher/SwitcherModel.js`, tested in `tests/switcher_model.test.js`). A tap is a session that
starts with its own release.

**It cannot leave the keyboard grabbed**, because it never takes it. The remaining failure is a card or the arrow
keys left on, and there are two timeouts against it: Hyprland's side ends a session 15 s after its last key (and
switches the arrow keys off even if the plugin is dead), the plugin's side hides the card after 20 s.

**Left alone.** If your own `~/.config/hypr/bindings.lua` binds Alt+Tab or Alt+Shift+Tab, the switcher is left out
entirely; `~/.config/omadows/no-keys` turns it off with the other keys; and the keys exist only where the plugin is
installed and enabled (a manifest in `~/.config/omarchy/plugins` and an entry in `shell.json`). Not installed: Alt+Tab
is Omarchy's.

**Undo.** `uninstall.sh` disables and removes the plugin (only a folder with the `.omadows` marker; a foreign folder of the
same name is never touched, and `install.sh --switcher` refuses to start over one). The keys go with the look.

**Limits.** Clicking a tile (or beside the card) ends the session in the plugin, which tells Hyprland's side at once
(`o.omadows_switcher_end(SESSION)`), so the arrow keys and Escape are free again right away; if that message is lost,
they are free again when Alt is let go, or after the 15 s timeout. Windows of other monitors are not listed. The blur
behind the card needs Hyprland's blur on, as the look sets it.

## Win+Tab

`./install.sh --taskview` (or `./extras on taskview`) installs the Task View: a Windows 11-style overlay with every window of the
monitor as a tile, grouped by workspace, and a strip of the monitor's workspaces. It is **not part of this repo**: it is
the shell plugin [omaview](https://github.com/bmaltais/omaview) (`io.github.bmaltais.omaview`, MIT, same author), which has its
own README, tests and issues. The extra clones it from GitHub at the commit pinned in `taskview/omaview.conf`, checks that the
checkout is exactly that commit, and only then puts it in `~/.config/omarchy/plugins/` with a `.omadows` marker (which records
the commit) and enables it with `omarchy plugin enable`. Needs `git`.

**omaview is its own public repo (MIT).** On a machine that cannot read it (or without a network),
the fetch fails; the extra says so, installs nothing and leaves everything as it was, and the other extras go on.

**Keys.** With the plugin installed and enabled, the look binds Super+Tab to it (Omarchy's `{ panel = id }` dispatcher, a
toggle) and move what Omarchy had on that key, next workspace, to Super+Ctrl+Right, with previous workspace on Super+Ctrl+Left.
Super+Shift+Tab, Super+Ctrl+Tab and Alt+Tab stay as they are. They load at `omarchy theme set`, so run that again after
installing. If your own `~/.config/hypr/bindings.lua` names Super+Tab, nothing is taken or moved (a moved key you bound yourself
is not taken either); `~/.config/omadows/no-keys` turns it off with the other keys; with the plugin not installed or not
enabled, Super+Tab is Omarchy's. With `--taskbar`, StartBar's Task View button as well (see [Taskbar](#taskbar)).

**Undo.** `./extras off taskview` and `uninstall.sh` put back StartBar's two button keys, disable the plugin and remove it, only
where the folder has our marker: a foreign folder of that name is never touched, and the install refuses to start over one.
The keys go with the look.

**Move the pin.** Read omaview's new commit, put its hash in `taskview/omaview.conf`, run `scripts/check`.
`OMADOWS_TASKVIEW_CONF` points at another pins file (a local repository as the URL); the tests use it, with no network.

## Desktop icons

`./install.sh --desktop` (or `./extras on desktop`) installs and enables the shell plugin `plugin-desktop/`. It is live at once, no
theme reload. `./extras off desktop` or `./uninstall.sh` disables and removes it (a folder of that id that is not ours is never touched).

- **Where**: on the leftmost monitor (then the topmost), whatever has the focus; inside the room the bars leave. The icons are on the
  layer-shell Bottom layer, between the wallpaper and the windows: a window covers them, a click on a window never reaches them, and Show
  desktop (Super+D with StartBar) leaves them in place. The plugin takes no keyboard focus except while you type a new name or drag an icon (for Escape).
- **What**: `Files` (your home folder), `Trash`, then the files of the desktop folder (`xdg-user-dir DESKTOP`; where that is your home
  folder, Omarchy's default, `~/Desktop` instead, made by New > Folder when it is missing), folders first, in a grid down the left edge
  and then to the right. Icons come from the icon theme the desktop uses (the Win11 icons with `--appearance`).
- **Mouse**: click selects, Ctrl+click adds, a drag on the empty desktop selects what it touches, double click opens (a `.desktop` file
  is launched). **Drag an icon** (or the whole selection) to move it: it snaps to the nearest grid cell, and an icon dropped on a taken
  cell goes to the nearest free one; an outline shows the cell each icon will take, and **Escape** cancels the drag. **Drop on a folder**
  to move the files into it, **on Trash** to trash them: nothing is ever replaced or merged (a name that is taken stays where it was
  and says "Already exists"). Places are remembered (including Files and Trash), **one layout per screen size**, in
  `~/.local/state/omadows/desktop-icons.json` (`$XDG_STATE_HOME` if set), a file of yours that `./extras off desktop` and `uninstall.sh` leave
  alone: another monitor or resolution keeps its own places, and going back restores them (a size seen for the first time starts from the
  automatic layout). A double click on the empty desktop still opens Omarchy's wallpaper picker.
- **Right click** on the empty desktop: Auto arrange icons (a switch, off by default: on lays the icons out automatically, ignores the
  remembered places and turns dragging off), Refresh, New > Folder (a "New folder" you name at once), Open in Terminal, Personalize
  (Omarchy's Appearance menu). On an icon: Open, Rename, Delete (to the trash, without asking).
- Colours follow the theme (`omadows` and `omadows-light`); labels are white with a shadow, as on Windows.

The design, what was researched and rejected, and the limits (no keyboard on icons, no dropping a file on a folder icon, a double *right* click
no longer opens the theme picker, one monitor) are in [docs/desktop-icons.md](docs/desktop-icons.md). To look at it without touching your desktop:
`scripts/desktop-dev up` (the devkit's nested session with a scratch home and sample files; see the script's header).

## Inside apps

`./install.sh --appearance` (it needs `curl`, `tar`, `unzip` and `gtk-update-icon-cache`) fetches three things
from GitHub, each at a pinned commit or release and checked against a sha256 in `appearance/assets.conf`, and puts
them under `~/.local/share`. Nothing of them is bundled here because they are GPL (or OFL): see `CREDITS.md`. The fourth part, the
cursors, is drawn for omadows and ships in this repo (MIT, [how it was drawn](docs/cursors.md)): it is copied, not fetched. A machine that has the Fluent cursors from an earlier version (the `Omadows-Cursors` folder carries omadows' marker) gets them replaced by
these at the next `./install.sh --appearance`; a cursor theme you picked yourself is never touched.

| What | Name once installed | Set through |
| --- | --- | --- |
| [Fluent](https://github.com/vinceliuice/Fluent-gtk-theme) GTK theme, light and dark | `Omadows-Light`, `Omadows-Dark` | gsettings `gtk-theme` |
| [Win11](https://github.com/yeyushengfan258/Win11-icon-theme) icons, for light and dark UIs | `Omadows-Win11`, `Omadows-Win11-dark` | gsettings `icon-theme`, and the icon theme of qtengine (Qt apps) |
| Cursors drawn for omadows, MIT (white arrow, dark outline, blue busy ring; [`docs/cursors.md`](docs/cursors.md)) | `Omadows-Cursors` | gsettings `cursor-theme`, `hyprctl setcursor` (live), and `XCURSOR_THEME` for the next login |
| [Selawik](https://github.com/microsoft/Selawik) font | `Selawik` | gsettings `font-name`, and the font of qtengine |

**When it applies.** Omarchy sets `gtk-theme` and `icon-theme` to Adwaita on every `omarchy theme set`, so a
setting made once would not last. omadows puts one file in Omarchy's `theme-set` hook folder
(`~/.config/omarchy/hooks/theme-set.d/omadows-appearance`), which runs after Omarchy's own step. Switching to
`omadows`, `omadows-light` or a dressed theme sets the look (light or dark to match the theme); switching to any other theme puts
your own cursor and font back, and Omarchy puts its Adwaita values back itself. If the look is already on (an Omadows or a dressed
theme is active), `install.sh --appearance` applies it at once; otherwise it applies when you switch.

**Undo.** `install.sh --appearance` records your value of each setting the first time (in
`~/.local/state/omadows/appearance/`). `uninstall.sh` puts those exact values back, but only where the current value
is still an omadows one: a theme or cursor you picked since is left alone. It then deletes the hook and the
folders it installed, which carry a `.omadows` marker; a folder of the same name without one is never touched, and
the install refuses to start over it.

**Leave a part out.** `appearance` stays one extra (omalook passes extras by name), but you can keep any of its four
parts: write the words you want left alone, one per line or separated by spaces, into `~/.config/omadows/appearance-skip`
(like `no-keys`, the file is yours: nothing creates, changes or removes it):

```bash
mkdir -p ~/.config/omadows && echo icons >~/.config/omadows/appearance-skip   # words: gtk icons cursor font; # starts a comment
```

`icons` is the one to know about: the icon theme also sets the icons StartBar's dock and Qt apps draw (through qtengine), so
leaving it out keeps the icon set you chose with `omarchy icons`. A skipped part is neither recorded nor set, and
`cursor` also stops the cursor being put in the session environment at login. Add a word later and the next theme switch
(or `omarchy theme set`) gives that part back to your own value, where it is still an omadows one; remove it and the
next switch applies it again. The downloads stay on disk either way.

**Cursor after leaving the look.** Omarchy does not touch the cursor on a theme switch, and neither does the
GTK settings file or `~/.icons/default` (omadows writes neither). Two things carry it: gsettings `cursor-theme` and
Hyprland's own cursor, which the hook sets and puts back (`hyprctl setcursor`), and `XCURSOR_THEME` in Hyprland's
environment, which the theme's Lua sets at its load so that a login into the theme keeps the cursor. A reload never unsets
an environment variable, so the Windows cursor name used to stay there for every program started afterwards. The hook now
also sets it to your own cursor when you leave (`hyprctl eval 'hl.env("XCURSOR_THEME", …)'`; switching in sets it to ours),
and `extras off appearance` and `uninstall.sh` do the same. Not covered: programs already running keep what they have
(close and reopen them), and a variable the session had fixed before Hyprland started (`systemd --user` or the display manager's
environment) can only be changed by logging out and in. That `hl.env` takes effect when called at run time is not verified on
a real desktop; if a program still shows the Windows cursor, log out and in.

**Icons the Win11 theme lacks.** Ghostty (`com.mitchellh.ghostty`), btop and Folio have no icon in the Win11 theme, so
a lookup goes on to the theme's `Inherits` list, which starts with `hicolor`. There it finds the icon Omarchy drew for the
app in your `omarchy icons` set (`~/.local/share/icons/hicolor/scalable/apps`), or the app's own (btop's is a small PNG in
`/usr/share/icons/hicolor`). That is the app's real icon, in the colours of your theme, and the better result for a dock:
the only other source is a generic stand-in from the Win11 set (a terminal glyph for Ghostty), which would hide which app
it is, and drawing Win11-style icons for them here would mean bundling GPL artwork or Microsoft's. So they are left as they
are. To restyle one, put your own `NAME.svg` into `~/.config/omarchy/icons/<set>/` (see Omarchy's `omarchy icons`).

**Deliberate non-goals.**
- **libadwaita (GTK4) apps** such as GNOME Disks keep Adwaita. libadwaita ignores `gtk-theme`; the only way to
  theme it is to overwrite `~/.config/gtk-4.0/gtk.css`, which is yours (it would clobber your own stylesheet), and a
  stylesheet written for another libadwaita can break layouts. A half-working theme is worse than none. Plain GTK3 and
  GTK4 apps use the Fluent theme. The CSS parses cleanly with this machine's GTK 3.24 and 4.24; how it looks is not
  tested here.
- **Qt widgets** keep Omarchy's qtengine style (Fusion in the theme's own colours). Kvantum is not part of Omarchy; a Fluent theme for it exists
  in the AUR but needs a package and a style change, so it is left out. Qt apps (Files, the dock, StartBar) get the icon theme and font (leave the icons out
  with `appearance-skip`, above).
- **Omarchy's own apps** (the shell, Files, terminals) already follow the Omarchy theme colours; this may change their
  icons and font (through qtengine), not their colours. Not seen on a real desktop.
- The icons are Win11 style, not a copy of the Windows ones. The cursors are drawn by eye for omadows to read as a Windows 11 set; they
  are not the Windows ones and not traced from them.

## Accent

Windows can take its accent colour from the wallpaper. `./accent` (in the clone, next to `./extras`) does it for the look's
two themes and for every dressed theme:

```bash
./accent --from-wallpaper           # the dominant vibrant colour of the current wallpaper
./accent --from-wallpaper FILE      # or of a picture you name
./accent '#e0457b'                  # or a colour you give
./accent --status                   # what is set now, with the contrast numbers
./accent --status --json            # the same as one JSON object (mode, base, and a record per theme), for a panel or a script
./accent --reset                    # the shipped blue again, exactly
```

**What it picks.** The picture is read through ImageMagick, shrunk to 128 pixels, and grey, near-black and near-white
pixels are left out. The rest vote for one of twelve hue buckets with their saturation; the bucket with most votes
wins (the lowest hue on a tie), so the same picture always gives the same colour. A wallpaper that is grey or has
hardly any colour falls back to the shipped blue and says so; a video or a file ImageMagick cannot read is said and
nothing is changed.

**Made readable.** The colour is kept at its hue and moved lighter (dark theme) or darker (light theme) only as far as
needed for the accent to reach 4.5:1 on the theme's background (WCAG AA text). The selection colour is derived the way
the shipped palettes relate it (#2b88d8 gives #1e4a73): the accent's hue, a fixed lightness, most of its saturation,
moved until the theme's brightest text reaches 7:1 on it. The numbers are printed, and the constants are at the top of
`colour/accent_colour.py`.

**What it writes.** Only the accent and selection of the installed `omadows` and `omadows-light` folders (and only
folders with the `.omadows` marker): `colors.toml`, the focus border in `hyprland.lua`, and the selection colour in
`foot.ini` and `ghostty.conf`, because those themes carry them as fixed values. Files are replaced atomically; a theme
whose files do not look as expected is left alone whole. The shipped values are recorded once in
`~/.local/state/omadows/accent.json`; `--reset` puts back those exact values (a file you edited since is left as it is).
A reinstall (`./install.sh`, or omalook) writes the recorded colour into the new theme files, so the accent stays until
you `--reset`. `./uninstall.sh` forgets it.

**Dressed themes.** A dressed theme has no fixed slots to edit: `./accent` dresses it again with the colour (the same as
`./dress THEME --accent COLOR`), so the colour goes through the dress contrast rules like the theme's own accent. The colour
is kept in the folder's `.dressed` file, so a plain `./dress THEME` later keeps it; `./accent --reset` dresses the themes
that have one again with their own accent. A dressed theme whose source theme is gone is not touched, and the output says so.
`./accent --status` lists dressed themes too. A forced `--light` or `--dark` survives the accent.

**Showing it.** When a theme of the look (its own or a dressed one) is the active one it runs `omarchy-theme-refresh` (`omarchy theme refresh`), which
re-renders the current theme from its folder without choosing another wallpaper (Omarchy's refresh sets
`OMARCHY_THEME_SKIP_BACKGROUND`; the command compares the wallpaper link before and after and warns if it ever changes).
With another theme active the files are written and the accent shows the next time you run `omarchy theme set omadows` (or the dressed theme).
`--no-refresh` only writes.

**What follows the accent.** What Omarchy themes from its colours: terminals (selection), Hyprland's focus border, the
Omarchy shell, and StartBar when its colour scheme is `theme`. **What does not:** the Fluent GTK theme and the Win11
icons (`--appearance`) keep their blue, and so does any app that ignores Omarchy's colours.

**Not built: a watcher.** Omarchy has no hook for a wallpaper change (`omarchy theme bg set` runs none), so the accent
changes when you run the command, not when you pick a wallpaper. A watcher on the background link could call it later.

## Dress any Omarchy theme (experimental)

A **dressed theme** is an Omarchy theme (colours and wallpapers) rendered for the Windows look (shape, keys, titlebars):
`windows-<theme>`. `./dress` makes one from any theme you have installed, for example from the marketplace
([themes.omarchy.org](https://themes.omarchy.org/)):

```bash
omarchy theme install https://github.com/bjarneo/omarchy-frost-theme   # or any theme you already have
./dress frost                 # writes ~/.config/omarchy/themes/windows-frost; switches nothing
omarchy theme set windows-frost
./dress frost --light         # the light Fluent surfaces whatever the theme's mode (--dark likewise); not kept next time
./dress frost --accent '#e0457b'   # your accent instead of the theme's, through the same rules; kept next time
./dress frost --accent theme  # the theme's own accent again
./dress --install https://github.com/erikrjohansson/omarchy-sleighride-theme   # install, dress and switch in one go (below)
./dress --list                # dressed themes, with a note when the source changed, went away or lost a wallpaper
./dress --list --json         # the same list as a JSON array on stdout, for a panel or a script (empty list: [])
./dress --refresh-modules    # new omadows*.lua and notification card into every dressed theme (install.sh does it)
./dress --remove frost        # deletes windows-frost, and only a folder this command made; never the active theme
```

**Install, dress and switch in one command.** `./dress --install URL [--light|--dark] [--accent COLOR] [--no-switch]` runs
`omarchy theme install URL` (Omarchy checks the URL; one starting with `-` is refused before anything runs), dresses the
theme exactly as `./dress THEME` does, prints the same contrast report, and runs `omarchy theme set windows-THEME` only when
the Windows look was on before the install (the active theme is `omadows`, `omadows-light`, a dressed theme or any theme with
the `.omadows` marker). Otherwise it prints the command; `--no-switch` always prints it. A theme that is already installed is
not installed again, only dressed (for a newer source: `omarchy theme update`, then run this again). If the install
fails nothing else runs; if the dressing fails the theme stays installed raw. Note that `omarchy theme install` itself sets the
theme it installs, so the raw theme shows briefly before the dressed one.

**Themes you install from the marketplace.** A theme installed with `omarchy theme install`, the Super+Space menu or the
marketplace plugin is a raw folder in `~/.config/omarchy/themes`: set, but not dressed. Dress them in four steps:

1. Install themes by any route.
2. `./dress --available` lists the installed themes that could be dressed, and why one cannot (a missing key, no `colors.toml`).
3. `./dress --all` dresses every one of yours that is not dressed yet and switches nothing (`omarchy theme set windows-THEME` to use one).
4. `./extras on redress` does it for you when you pick a raw theme with the look on; `./dress --refresh-stale` dresses again the
   themes whose source changed after `omarchy theme update`.

```bash
./dress --available           # name, origin (user, omarchy), mode, and "dressed", "not dressed" or why not
./dress --available --json    # the same as a JSON array: name, origin, mode, dressed, canDress, reason (null when it can)
./dress --all                 # dress your installed themes that are not dressed yet; one that fails is reported, the rest go on
./dress --all --light         # (or --dark) forced mode for the ones it dresses now
./dress --all --include-omarchy   # Omarchy's own themes too (about twenty), not just the ones you installed
./dress --refresh-stale       # dress again every dressed theme whose source commit changed, keeping its accent and forced mode
```

`--available` leaves out the look's own themes, every dressed theme and the other look's themes (macOS, Glassy), and ignores a
symlinked folder. `--all` exits 1 when any theme failed, but dresses the others, and ends with a line such as
`dressed 3, skipped 1 already dressed, failed 0`. `--refresh-stale` reads a theme's commit from its `.git` folder, so it sees what
`omarchy theme update` changed; a dressed theme whose source is gone is named and left as it is, and when the active theme is
refreshed it prints the `omarchy theme set` command that loads it. With `./extras on redress`, a theme that cannot be dressed
leaves a notification with the reason, and stays as it is.

**What changes, what stays.** Surfaces become the fixed Fluent neutrals of the theme's mode (a light theme gets the
light ones). The theme's accent is kept and made readable the same way `./accent` does (4.5:1 on the surface, the
selection 7:1 with the brightest text), its foreground is kept when it reads 7:1 (else the Fluent text), and its ANSI
colours are kept as they are unless one is under 3:1 on the new surface, then only its lightness moves. A neon accent keeps
its hue, with a capped selection saturation; a grey accent is kept when it reads. The command prints the contrast numbers and
every rule that fired; `.dressed` in the folder records them, with the source theme, its git commit and the date.
`colors.toml` is written from the parsed colours, never copied, because the shell, StartBar's `theme` colour scheme, the
terminals and the app templates all read it. The look's `hyprland.lua`, `foot.ini`, `ghostty.conf` and Lua modules are
written beside it, and the `.omadows` marker, so the appearance hook treats it as a theme of the look (`./uninstall.sh`
removes dressed themes too). `./accent` dresses them again with its colour (see [Accent](#accent)). With [omalook](https://github.com/bmaltais/omalook)
the same commands run as `omalook dress THEME`, `omalook dress --install URL` and `omalook accent COLOR` (this look's
`omalook.json` has a `dress` key naming them), and omalook knows dressed themes. A dressed theme carries its own copy of the look's Lua modules and of its notification card (`shell.notifications.toml`, see [Notifications](#notifications)): `./install.sh` and `./dress --refresh-modules`
bring them up to date, and `./dress --list` flags a stale copy. A `colors.toml` is read the way Omarchy reads it (line by line:
a repeated key, an unused key with an odd colour, a `[header]` are fine; `mode` is light only when it says exactly `light`;
`accent` falls back to `color4`). The colour rules are in `colour/dress_colour.py`, the files in
`colour/dress_files.py`; a test renders the shipped themes' terminal and Hyprland files from their palettes with the same code.

**Licences: links only.** The wallpapers, intro and loop clips (`backgrounds/`, with its `intros/` and `loops/`) and the
`preview.png` are per-file symlinks into the source theme's folder; nothing of a marketplace theme is copied into this
repo or into the dressed theme, because their licences are the authors' (some say none). Only regular files are linked;
a symlink in the source is skipped and named, never followed (a symlinked `backgrounds/` is skipped with what is inside it; the top-level `intros/` and `loops/` still come through). Your own pictures in `~/.config/omarchy/backgrounds/THEME` are not linked: Omarchy reads that folder only while a theme named exactly THEME is set, so `dress` names the folder in its report; put pictures for the dressed theme in `~/.config/omarchy/backgrounds/windows-THEME`, which Omarchy reads by itself. So the dressed theme needs its source: remove the source
and the wallpapers break (`./dress --list` says so). Nothing else of the source is carried: no Lua, no `shell.toml`, no
terminal or app files, which could fight the look (the notification card is the look's own, not the source's). It refuses a theme that is not installed, a `colors.toml` it cannot read
(it names the key), a name with a path in it, an Omadows theme, and a `windows-<theme>` folder it did not make. It never runs
`omarchy theme set`. Run it again after `omarchy theme update` to follow the source. A crash can leave a `.windows-<theme>.*`
temporary folder, which Omarchy's list would show; the next run removes ones older than ten minutes.

**Keep the look when you pick a theme: `redress` (opt-in, off by default).** Picking a plain theme in Omarchy's picker while
the look is on drops the look, because that theme has no Lua of ours. `./extras on redress` (or `./install.sh --redress`)
installs a `theme-set` hook, `~/.config/omarchy/hooks/theme-set.d/omadows-redress`: when the theme just set is plain (not
`omadows*`, not `windows-*`, no marker of a look) and the theme before it was the Windows look's (it carries the `.omadows`
marker), the hook runs `./dress THEME` and sets `windows-THEME`. That costs a second theme switch. The switch fires the hook
again; `windows-THEME` has the marker, so it does nothing more. A theme that cannot be dressed stays as picked, and the look
counts as still on. To leave the look for a plain theme, use `omalook set stock` (it turns the extra off first) or
`./extras off redress`. It has no `no-keys`-style file: turning the extra off is the opt-out. Not verified on a real desktop:
the nested `omarchy theme set` from inside the hook (Omarchy's source says a hook may switch the theme), and the second transition.

**Verified on a real desktop** (2026-12-22, `windows-frost`): `omarchy theme set` applies it and back; the Fluent surfaces,
the 1 px accent border, rounded corners, Windows titlebar and Ghostty colours show; the source's wallpapers come through the links.

**Not verified:** StartBar's `theme` colour scheme taking the colours; intro and loop clips through the links; the picker's name
for `windows-<theme>`.

## Extras on their own

The flags are the same extras that `./extras` turns on and off one by one, without touching the theme
folders:

```bash
./extras on floating taskbar      # or: appearance, topbar, switcher, taskview, desktop, sounds, redress, all
./extras off taskbar              # each puts its own earlier values back (omalook remembers your tweaks per look, see Taskbar)
./extras keys [NAME...]           # the StartBar keys the named extras set, as JSON (omalook reads it)
./extras status                   # one line per extra: "NAME off", "NAME on ours" or "NAME on"
./extras previous-theme           # the theme install.sh recorded as the one to go back to
```

`NAME on ours` means omadows holds a record of your earlier value for that extra (the layout, StartBar's keys, the
plugin folder, the hook), so turning it off puts that value back. `NAME on` is the one case where an extra is on with no
such record: your own floating layout, which is not ours to change. `omalook` reads both.

`./install.sh --files-only` installs just the theme folders (and, when a theme of the look is the active one and its files
changed, prints `Run: omarchy theme set NAME`: Omarchy takes backgrounds and colours from a rendered copy of the active
theme, which only `omarchy theme set` refreshes; omadows never runs that for you). `omalook` uses these two to switch the whole look in one
step. Turning `appearance` off keeps the installed GTK theme, icons, cursor and font on disk, so turning it on again
needs no download; `uninstall.sh` removes them.

## Update

`git pull && ./install.sh` (with the same flags), then `omarchy theme set omadows` again to load it (an accent you set with [`./accent`](#accent) is kept). (`omarchy theme set` on the
theme in use also moves to its next wallpaper.)

## Undo

```bash
./uninstall.sh
```

If the look is on it first switches back to the theme you had when you installed, then removes the
Omadows folders and nothing else. If switching back fails it says so and removes nothing.

## How it works

Omarchy sets up its titlebars after a theme's `hyprland.lua` has loaded. `lua/omadows.lua` (copied into each
theme) wraps that step: Omarchy does its work, then omadows lays its titlebar options and buttons on top. If the
titlebar plugin is missing, or Omarchy renames or changes those internals, the wrapper steps aside and you get
Omarchy's own titlebars, with no config error. Blur is set again after Omarchy's Glassy toggles (which load after
the theme), but never switched on or off by omadows. `lua/omadows_keys.lua` holds the keys, `lua/omadows_switcher.lua` the Alt+Tab ones.

## Limits

- **No red close button on hover.** Omarchy's titlebar plugin has no hover colour for a button, so close is a
  glyph like the others.
- Titlebars exist on floating windows only, as in Omarchy. Omarchy tiles by default; Windows habits suit a floating
  workspace (Omarchy can float a whole workspace: see its layout toggle, now on Super+Shift+L).
- Microsoft Edge and Chrome need "Use system title bar and borders" in their settings to get a titlebar.
- The font fallback chain relies on the titlebar plugin handing the name to Pango, which reads a comma list.
- Not done: Qt widget styling, libadwaita theming (above), a tray of its own (the `^` overflow and Quick Settings are StartBar's), File Explorer or Settings clones. See StartBar for the taskbar and Start menu.

## Testing

`scripts/check` runs in a few seconds and needs no compositor: Lua syntax, unit tests of both Lua modules against
a mock of Hyprland, palette and contrast checks, the accent colour logic on small ImageMagick pictures (`tests/accent_test.py`) and `./accent` in scratch homes with a stub refresh, `./dress` (its colour rules in `tests/dress_test.py`; the command in scratch homes on fixture themes: odd palettes, refusals, a symlinked wallpaper, source Lua that must not be carried, idempotence), that the themes ship no wallpapers, the terminal files against Omarchy's own
templates, and install / reinstall / refuse-foreign / uninstall in scratch homes, `--appearance` included (fake
pinned archives, a stub `gsettings`, `curl` and `hyprctl`; no network) and `--taskbar` and `--topbar` (a fixture `shell.json`) and `--switcher` and `--desktop` (stub `omarchy` and `omarchy-shell`), `--redress` (the hook driven as Omarchy runs it, stub `omarchy-theme-set`, real `./dress`), `--sounds` (a stub `systemctl`, then the listener on a private session bus with stub players: no real bus, no sound), the toast file rendered by Omarchy's own template step, the Alt+Tab keys against the mock
and the switcher's and the desktop icons' logic under Node (`tests/switcher_model.test.js`, `tests/desktop_model.test.js`). It never touches your real `~/.config`,
`~/.local` or settings. What it cannot show is how the result looks on a real desktop, or that a tap of Super fires the Start menu there.

`scripts/switcher-dev` runs the Alt+Tab plugin in the devkit's nested test session
([omarchy-plugin-devkit](https://github.com/bmaltais/omarchy-plugin-devkit), a second Hyprland and Omarchy shell out of reach of your
mouse and keyboard): `OMARCHY_PATH=/usr/share/omarchy scripts/switcher-dev up`, `run foot -a foot sleep 600` for windows, then
`sync SESSION N H V FINAL` sends the plugin the message a key would, `shot FILE` takes a picture, `layout` says where the tiles are, `down`
ends it (`SWITCHER_THEME=omadows-light` for the light palette). The session has a bare Hyprland config, so the Lua keys
cannot be driven there; see CREDITS.md and the handoff notes for what was and was not proven. `scripts/desktop-dev` does the same for
the desktop icons, with a scratch home that has a desktop folder of sample files (`DESKTOP_THEME=omadows-light`, `DESKTOP_FIXTURE=home|none`;
`dev state` says where each icon and menu row is, `dev dclick X Y` double clicks).

## Licence

MIT, see `LICENSE`. Credits and what was and was not used are in `CREDITS.md`.
