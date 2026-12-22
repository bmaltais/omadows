# omadows

Windows 11 muscle memory and looks for [Omarchy](https://omarchy.org), for people who are new to Linux.
It is two ordinary Omarchy themes (dark and light), a set of Windows-style keys, and an install script.
Nothing of Omarchy's is edited, so `omarchy update` keeps working. Sibling of
[omatosh](https://github.com/bmaltais/omatosh), the macOS-like one.

*Not affiliated with, endorsed by or sponsored by Microsoft. Windows is a trademark of Microsoft.
omadows uses no Microsoft wallpaper, font, icon, sound or logo; the name only says what the look is going for.*

## What you get

- **Look**: quiet neutral surfaces in the style of Windows 11 (`#202020` dark, `#f3f3f3` light), a Fluent-like blue
  accent (`#2b88d8` / `#0067c0`) on the focused window's 1px border, 8px rounded corners, a soft shadow, light blur.
- **Titlebars**: title on the left; minimize, maximize and close on the right, as plain glyphs.
- **Terminals**: foot and Ghostty colours to match. The dark ones are 95% opaque with blur (a hint of Mica); the
  light ones are solid.
- **Wallpapers**: two abstract blue "blooms" per theme, drawn for this project (`scripts/make-wallpapers.py`).
- **Fonts**: the titlebar uses Selawik, else Inter, else Noto Sans, else the system sans-serif. Nothing is bundled.
- **Inside apps** (opt-in, `--appearance`): a Fluent GTK theme, Win11-style icons, a white Fluent cursor and the
  Selawik UI font. See [Inside apps](#inside-apps).
- **Taskbar** (opt-in, `--taskbar`): [StartBar](https://github.com/bmaltais/StartBar) set up like the Windows 11
  taskbar, and a tap of Super for its Start menu. See [Taskbar](#taskbar).
- **Keys**: see below.

## Install

```bash
git clone <this repo>
cd omadows
./install.sh --floating --appearance --taskbar   # all three are opt-in; without them nothing else of yours is changed
```

`--floating` makes windows float by default, as in Windows: titlebars, dragging and snapping only apply to
floating windows. It sets Omarchy's default workspace layout (Appearance > Workspace Layout); `uninstall.sh`
puts the earlier one back. Workspaces with windows on them keep their current layout.

`--appearance` is described under [Inside apps](#inside-apps), `--taskbar` under [Taskbar](#taskbar).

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
| Super+V | Clipboard history | Universal paste (Ctrl+V pastes as in Windows) |
| Super+Shift+S | Region screenshot, copied and saved | Google Maps web app |
| Ctrl+Shift+Esc | Task manager (btop in a terminal) | (free) |
| Alt+F4 | Close the window | (free) |
| Super+Left / Right | Snap a floating window to the left or right half | Move focus |
| Super+Up | Maximize a floating window | Move focus |
| Super+Down | Restore a maximized floating window, else minimize it | Move focus |

Tiled windows keep Omarchy's focus keys on the arrows. Omarchy's own Super+Q and Super+W still close.
A key that your own `~/.config/hypr/bindings.lua` already binds is left to you: omadows skips it. To keep
Omarchy's keys altogether, make an empty file:

```bash
mkdir -p ~/.config/omadows && touch ~/.config/omadows/no-keys
```

The keys are loaded by the themes, so switching to another theme brings Omarchy's keys back, and
uninstalling removes them.

## Taskbar

`./install.sh --taskbar` needs [StartBar](https://github.com/bmaltais/StartBar), enabled in Omarchy's shell, and
`jq`. It sets these keys in StartBar's entry (`io.github.bmaltais.startbar`) of `~/.config/omarchy/shell.json`
and no others (key names and types as in StartBar's `docs/SETTINGS.md`):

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

Your pins, workspace sections, focus-follows-mouse and every other key, and every other plugin, stay as they are. It
never creates `shell.json` or StartBar's entry: if either is missing it says so and does nothing. The file is
rewritten through a temporary file in the same folder. StartBar picks the change up live.

**Super key.** With StartBar installed, a tap of Super (pressed and released alone) opens the Start menu
(`omarchy-shell io.github.bmaltais.startbar startMenu`). It is the release of Super itself, which Hyprland skips
once another key or mouse button was released during the hold, so chords such as Super+E do not open it. This
part is a key, so it comes with the themes (no flag), not with `--taskbar`; the no-keys file turns it off.

**Undo.** The first `--taskbar` records each key's earlier value, or that it was absent, in
`~/.local/state/omadows/taskbar.json`; running it again does not record the preset as the original.
`uninstall.sh` puts each key back, or deletes it if it was absent, but only where the current value is still the
preset's: a value you changed since is left alone and reported.

## Inside apps

`./install.sh --appearance` (it needs `curl`, `tar`, `unzip` and `gtk-update-icon-cache`) fetches four things
from GitHub, each at a pinned commit or release and checked against a sha256 in `appearance/assets.conf`, and puts
them under `~/.local/share`. Nothing is bundled here because they are GPL (or OFL): see `CREDITS.md`.

| What | Name once installed | Set through |
| --- | --- | --- |
| [Fluent](https://github.com/vinceliuice/Fluent-gtk-theme) GTK theme, light and dark | `Omadows-Light`, `Omadows-Dark` | gsettings `gtk-theme` |
| [Win11](https://github.com/yeyushengfan258/Win11-icon-theme) icons, for light and dark UIs | `Omadows-Win11`, `Omadows-Win11-dark` | gsettings `icon-theme`, and the icon theme of qtengine (Qt apps) |
| [Fluent](https://github.com/vinceliuice/Fluent-icon-theme) cursors, the white arrow | `Omadows-Cursors` | gsettings `cursor-theme`, `hyprctl setcursor` (live), and `XCURSOR_THEME` for the next login |
| [Selawik](https://github.com/microsoft/Selawik) font | `Selawik` | gsettings `font-name`, and the font of qtengine |

**When it applies.** Omarchy sets `gtk-theme` and `icon-theme` to Adwaita on every `omarchy theme set`, so a
setting made once would not last. omadows puts one file in Omarchy's `theme-set` hook folder
(`~/.config/omarchy/hooks/theme-set.d/omadows-appearance`), which runs after Omarchy's own step. Switching to
`omadows` or `omadows-light` sets the look (light or dark to match the theme); switching to any other theme puts
your own cursor and font back, and Omarchy puts its Adwaita values back itself. If an Omadows theme is already
active, `install.sh --appearance` applies it at once; otherwise it applies when you switch.

**Undo.** `install.sh --appearance` records your value of each setting the first time (in
`~/.local/state/omadows/appearance/`). `uninstall.sh` puts those exact values back, but only where the current value
is still an omadows one: a theme or cursor you picked since is left alone. It then deletes the hook and the
folders it installed, which carry a `.omadows` marker; a folder of the same name without one is never touched, and
the install refuses to start over it.

**What it does not do.**
- **libadwaita (GTK4) apps** such as GNOME Disks keep Adwaita. libadwaita ignores `gtk-theme`; the only way to
  theme it is to overwrite `~/.config/gtk-4.0/gtk.css`, which is yours, and a stylesheet written for another
  libadwaita can break layouts. A half-working theme is worse than none, so that part is left out. Plain GTK3 and
  GTK4 apps use the Fluent theme. The CSS parses cleanly with this machine's GTK 3.24 and 4.24; how it looks is not
  tested here.
- **Qt widgets** keep Omarchy's qtengine style (Fusion in the theme's own colours). Kvantum is not part of Omarchy; a Fluent theme for it exists
  in the AUR but needs a package and a style change, so it is left out. Qt apps (Files, the dock, StartBar) get the icon theme and font, so the dock may show Win11 icons where
  Win11 has one for an app, instead of the icon set chosen with `omarchy icons`.
- **Omarchy's own apps** (the shell, Files, terminals) already follow the Omarchy theme colours; this may change their
  icons and font (through qtengine), not their colours. Not seen on a real desktop.
- The cursor of a program started after you leave an Omadows theme may stay Windows-like until you log in again,
  because the cursor name is in the session environment (Hyprland cannot unset one).
- The cursors and icons are Fluent and Win11 styles, not a copy of the Windows ones. They have no icon for some
  apps (Ghostty, btop); those keep Omarchy's or their own.

## Update

`git pull && ./install.sh` (with the same flags), then `omarchy theme set omadows` again to load it. (`omarchy theme set` on the
theme in use also moves to its next wallpaper.)

## Undo

```bash
./uninstall.sh
```

If an Omadows theme is active it first switches back to the theme you had when you installed, then removes the
Omadows folders and nothing else. If switching back fails it says so and removes nothing.

## How it works

Omarchy sets up its titlebars after a theme's `hyprland.lua` has loaded. `lua/omadows.lua` (copied into each
theme) wraps that step: Omarchy does its work, then omadows lays its titlebar options and buttons on top. If the
titlebar plugin is missing, or Omarchy renames or changes those internals, the wrapper steps aside and you get
Omarchy's own titlebars, with no config error. Blur is set again after Omarchy's Glassy toggles (which load after
the theme), but never switched on or off by omadows. `lua/omadows_keys.lua` holds the keys.

## Limits

- **No red close button on hover.** Omarchy's titlebar plugin has no hover colour for a button, so close is a
  glyph like the others.
- Titlebars exist on floating windows only, as in Omarchy. Omarchy tiles by default; Windows habits suit a floating
  workspace (Omarchy can float a whole workspace: see its layout toggle, now on Super+Shift+L).
- Microsoft Edge and Chrome need "Use system title bar and borders" in their settings to get a titlebar.
- The font fallback chain relies on the titlebar plugin handing the name to Pango, which reads a comma list.
- Not done: Qt widget styling, libadwaita theming (above), a tray or Quick Settings, File Explorer or Settings clones. See StartBar for the taskbar and Start menu.

## Testing

`scripts/check` runs in a few seconds and needs no compositor: Lua syntax, unit tests of both Lua modules against
a mock of Hyprland, palette and contrast checks, wallpaper sizes, the terminal files against Omarchy's own
templates, and install / reinstall / refuse-foreign / uninstall in scratch homes, `--appearance` included (fake
pinned archives, a stub `gsettings`, `curl` and `hyprctl`; no network) and `--taskbar` (a fixture `shell.json`). It never touches your real `~/.config`,
`~/.local` or settings. What it cannot show is how the result looks on a real desktop, or that a tap of Super fires the Start menu there.

`scripts/make-wallpapers.py` (python3, numpy, ImageMagick) draws the wallpapers again.

## Licence

MIT, see `LICENSE`. Credits and what was and was not used are in `CREDITS.md`.
