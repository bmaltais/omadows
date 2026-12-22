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
- **Keys**: see below.

## Install

```bash
git clone <this repo>
cd omadows
./install.sh --floating   # without --floating, your workspace layout is left alone
```

`--floating` makes windows float by default, as in Windows: titlebars, dragging and snapping only apply to
floating windows. It sets Omarchy's default workspace layout (Appearance > Workspace Layout); `uninstall.sh`
puts the earlier one back. Workspaces with windows on them keep their current layout.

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

## Update

`git pull && ./install.sh`, then `omarchy theme set omadows` again to load it. (`omarchy theme set` on the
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
- Not done: a tray or Quick Settings, File Explorer or Settings clones. See StartBar for the taskbar and Start menu.

## Testing

`scripts/check` runs in about a second and needs no compositor: Lua syntax, unit tests of both Lua modules against
a mock of Hyprland, palette and contrast checks, wallpaper sizes, the terminal files against Omarchy's own
templates, and install / reinstall / refuse-foreign / uninstall in scratch homes. It never touches your real
`~/.config`. What it cannot show is how the result looks on a real desktop.

`scripts/make-wallpapers.py` (python3, numpy, ImageMagick) draws the wallpapers again.

## Licence

MIT, see `LICENSE`. Credits and what was and was not used are in `CREDITS.md`.
