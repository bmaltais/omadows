# Credits

## Sounds

Two short notification sounds in `sounds/`, installed only by `./extras on sounds` (`install.sh --sounds`). **They are not
Windows sounds**; omadows ships no Microsoft sound. Both are CC0 (public domain dedication), so nothing needs to be
credited, and they are credited here anyway. They come from one pack and were not changed:

- Pack: "UI Sound Effects (Button Clicks, User Feedback, Notifications)" by Robin Lamb, OpenGameArt, published 2022-07-23,
  licence CC0 as listed on the page: <https://opengameart.org/content/ui-sound-effects-button-clicks-user-feedback-notifications>
- Download used (2026-12-22): <https://opengameart.org/sites/default/files/ui_ogg.zip> (`ui_ogg.zip`, 231,225 bytes,
  sha256 `9e24099c1625f34077d890ed09e5351afb8025e51d80871e3c40e991c5fd991b`).
- The pack page says its sounds come from the public-domain sample libraries VCSL (Versilian Community Sample Library,
  CC0 1.0, <https://github.com/sgossner/VCSL>) and VSCO 2 CE (CC0-1.0, <https://github.com/sgossner/VSCO-2-CE>), some
  tweaked by the author. Checked 2026-12-22: both repositories carry CC0-1.0 as their licence.

| File | From the pack | Used for | sha256 |
| --- | --- | --- | --- |
| `sounds/notification.ogg` (19,098 bytes, 1.0 s) | `ui_ogg/Ding.ogg` | a notification | `bc69b15effae9314e8afb86229bb83acdab6afd79d552b786f53a4812d902980` |
| `sounds/critical.ogg` (46,395 bytes, 2.0 s) | `ui_ogg/chimes.ogg` | a critical notification | `bb9c1826553beb87e47a534f9608a7dcd236614bb6194f4323d4661df81e895e` |

Looked at and not used: the freedesktop sound theme (CC-BY-SA / GPL parts), Pixabay (its licence is not a clear
redistribution licence) and Freesound (mostly CC-BY, which needs per-file credit).

## Code and ideas

- The way these themes wrap Omarchy's workspace-mode `apply` to restyle its titlebars comes from
  [omatosh](https://github.com/bmaltais/omatosh) (MIT, same author), which took the idea from
  [robertgarcia/omarchy-macos](https://github.com/robertgarcia/omarchy-macos) (MIT).
- [mxhm11cr/WinShell](https://github.com/mxhm11cr/WinShell) (Apache-2.0) was the prompt for this project.
  It is a macOS app and bundles Microsoft assets. It was read as a reference only: no code and no
  asset of it is used here.
- Titlebars are drawn by Omarchy's `omarchy-hyprland-titlebars` plugin, a fork of hyprbars
  (BSD-3-Clause).
- Show desktop (Super+D) calls [StartBar](https://github.com/bmaltais/StartBar) (MIT, same author) when it is
  installed; nothing of it is copied.
- The Alt+Tab switcher (`plugin-switcher/`, `lua/omadows_switcher.lua`) is original code. It follows Omarchy's own patterns
  (MIT, [omacom/omarchy](https://github.com/omacom-io/omarchy)): the transparent, modifier-blind release bind of its
  push-to-talk keys, guarded bind handles, and the dock's way of bringing a minimized window back; and
  [StartBar](https://github.com/bmaltais/StartBar) (MIT, same author) for window pictures through Quickshell's screencopy. No code is
  copied. It is tested with [omarchy-plugin-devkit](https://github.com/bmaltais/omarchy-plugin-devkit) (MIT, same author), which is
  not part of what ships.
- The Win+Tab Task View is the shell plugin [bmaltais/omaview](https://github.com/bmaltais/omaview) (MIT, same author), a separate repo
  that `install.sh --taskview` fetches at the commit pinned in `taskview/omaview.conf`; none of it is copied here.
- The notification toasts (`themes/*/shell.notifications.toml`) use the file mechanism of Omarchy's own theme system
  (MIT, [omacom/omarchy](https://github.com/omacom-io/omarchy)); nothing of Omarchy's is copied or edited. The colours
  are original, picked to read like Windows 11 toasts.
- `sounds/omadows-sounds` is original code.
- The palettes are original, chosen to feel like Windows 11's neutral surfaces and blue accent. They
  are not copied from Windows Terminal's schemes or from any Microsoft file.

## Cursors

`appearance/cursors/` (`Omadows-Cursors`, installed by `install.sh --appearance`) is **original artwork drawn for omadows**, MIT like the rest of the repo. Every shape was drawn by eye as vector geometry from a written description; no Microsoft cursor file, no pack made from one, and no screenshot of a Windows cursor was used or traced, and no other cursor theme's artwork was read. How, and the list of names: [docs/cursors.md](docs/cursors.md). `scripts/build-cursors` builds it from the SVG sources.

## Downloaded by `install.sh --appearance`

None of this is in the repo or copied into it: `install.sh --appearance` fetches each file from GitHub at a pinned
commit or release, checks its sha256 against `appearance/assets.conf`, and installs it under `~/.local/share`
(`uninstall.sh` removes it). These are other people's works under their own licences; omadows only uses them.

| What | Source | Licence | Pinned |
| --- | --- | --- | --- |
| GTK theme (`Omadows-Light`, `Omadows-Dark`; Fluent, the files copied as they are) | [vinceliuice/Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme) | GPL-3.0 | commit `7a49a46` (2026-08-17) |
| Icon theme (`Omadows-Win11`, `-dark`; the upstream installer is run, then the name and fallback lines of `index.theme` are edited) | [yeyushengfan258/Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme), made from [Yaru](https://github.com/ubuntu/yaru) | GPL-3.0 | commit `a5b460a` (2025-11-14) |
| UI font Selawik | [microsoft/Selawik](https://github.com/microsoft/Selawik) | SIL OFL 1.1 (not MIT) | release 1.01 |

The Win11 icons are drawn in the spirit of Windows 11 by their authors; they are not files taken
from Windows. omadows has not checked them against Microsoft's artwork, and does not vouch for them beyond their
own licence statements.

## Fonts

The titlebar asks for Selawik, then Inter, then Noto Sans, then the system sans-serif, and uses the first one
installed. Selawik is Microsoft's open-source (SIL OFL) metric-compatible stand-in for Segoe UI;
`install.sh --appearance` installs it (above), otherwise install it yourself. No Segoe font is used or named by any
file that ships.

## Not used

No Microsoft wallpaper, font, icon, sound or logo (the two notification sounds above are CC0 sounds from a game-art pack). "Windows" and "Windows 11" appear only to say what
the look is going for. Windows is a trademark of Microsoft; this project is not affiliated with, endorsed by
or sponsored by Microsoft.
