# Credits

## Wallpapers

Thirteen wallpapers, in two kinds. Both are released under the repo's MIT licence.

**Four "bloom" wallpapers are drawn by code.** `scripts/make-wallpapers.py` makes them from nothing but the numbers
in that file (soft ellipses laid out as petals over a gradient, plus a little noise). Nothing was traced, photographed
or taken from another work.

| File | What it is |
| --- | --- |
| `themes/omadows/backgrounds/1-bloom-night.jpg` | Nine blue petals on deep navy, centred |
| `themes/omadows/backgrounds/2-bloom-azure.jpg` | Seven petals, right of centre |
| `themes/omadows-light/backgrounds/1-bloom-day.jpg` | Nine pale petals on white-blue, centred |
| `themes/omadows-light/backgrounds/2-bloom-sky.jpg` | Seven petals, left of centre |

**Nine are AI-generated** (2026-12-22) by the author with Fugue, the author's own image app, on the author's own
machine, from the text prompts in [`docs/wallpapers-provenance.md`](docs/wallpapers-provenance.md) (which also gives
seeds and settings, so they can be regenerated). Model: FLUX.2 Klein 4B (fp8; Apache-2.0, Black Forest Labs), text
encoder Qwen3-4B (Apache-2.0, Alibaba Cloud), and the FLUX.2 VAE, checked equal to the one in the Apache-2.0 klein
repo. No FLUX dev or other non-commercial weights, no input picture, no upscaler and no negative prompt were used,
and no prompt names an artist. They are 1920x1080. The images are released under the repo's MIT licence. Be aware
that whether copyright subsists in AI-generated images is unsettled in some jurisdictions (in some, a work needs a
human author); the author gives whatever rights exist, and the Apache-2.0 model licences put no restriction on the
output that conflicts with this.

| File | What it is |
| --- | --- |
| `themes/omadows/backgrounds/3-blue-silk.jpg` | Azure satin ribbons on deep navy |
| `themes/omadows/backgrounds/4-teal-glass.jpg` | Overlapping teal and cyan glass panes |
| `themes/omadows/backgrounds/5-violet-aurora.jpg` | Violet and indigo light ribbons on near-black purple |
| `themes/omadows/backgrounds/6-graphite-satin.jpg` | Charcoal satin folds with a cool rim light |
| `themes/omadows/backgrounds/7-cyan-ribbons.jpg` | Thin glowing cyan ribbons on midnight blue |
| `themes/omadows/backgrounds/8-amber-ember.jpg` | One amber silk ribbon on black-brown |
| `themes/omadows/backgrounds/9-emerald-night.jpg` | Emerald waves and glass on dark green |
| `themes/omadows-light/backgrounds/3-sky-mist.jpg` | Pale white and sky-blue glass and ribbons |
| `themes/omadows-light/backgrounds/4-sand-silk.jpg` | Cream and champagne silk folds |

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
- The palettes are original, chosen to feel like Windows 11's neutral surfaces and blue accent. They
  are not copied from Windows Terminal's schemes or from any Microsoft file.

## Downloaded by `install.sh --appearance`

None of this is in the repo or copied into it: `install.sh --appearance` fetches each file from GitHub at a pinned
commit or release, checks its sha256 against `appearance/assets.conf`, and installs it under `~/.local/share`
(`uninstall.sh` removes it). These are other people's works under their own licences; omadows only uses them.

| What | Source | Licence | Pinned |
| --- | --- | --- | --- |
| GTK theme (`Omadows-Light`, `Omadows-Dark`; Fluent, the files copied as they are) | [vinceliuice/Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme) | GPL-3.0 | commit `7a49a46` (2026-08-17) |
| Icon theme (`Omadows-Win11`, `-dark`; the upstream installer is run, then the name and fallback lines of `index.theme` are edited) | [yeyushengfan258/Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme), made from [Yaru](https://github.com/ubuntu/yaru) | GPL-3.0 | commit `a5b460a` (2025-11-14) |
| Cursor theme (`Omadows-Cursors`; the white arrow set, `cursors/dist-dark`) | [vinceliuice/Fluent-icon-theme](https://github.com/vinceliuice/Fluent-icon-theme), after [capitaine-cursors](https://github.com/keeferrourke/capitaine-cursors) and Qogir | GPL-3.0 | commit `c8a244f` (2026-08-30) |
| UI font Selawik | [microsoft/Selawik](https://github.com/microsoft/Selawik) | SIL OFL 1.1 (not MIT) | release 1.01 |

The Win11 icons and the cursors are drawn in the spirit of Windows 11 by their authors; they are not files taken
from Windows. omadows has not checked them against Microsoft's artwork, and does not vouch for them beyond their
own licence statements.

## Fonts

The titlebar asks for Selawik, then Inter, then Noto Sans, then the system sans-serif, and uses the first one
installed. Selawik is Microsoft's open-source (SIL OFL) metric-compatible stand-in for Segoe UI;
`install.sh --appearance` installs it (above), otherwise install it yourself. No Segoe font is used or named by any
file that ships.

## Not used

No Microsoft wallpaper, font, icon, sound or logo. "Windows" and "Windows 11" appear only to say what
the look is going for. Windows is a trademark of Microsoft; this project is not affiliated with, endorsed by
or sponsored by Microsoft.
