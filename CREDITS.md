# Credits

## Wallpapers

All four are original: drawn by `scripts/make-wallpapers.py` from nothing but the numbers in that
file (soft ellipses laid out as petals over a gradient, plus a little noise). Nothing was traced,
photographed or taken from another work. They are released under the repo's MIT licence.

| File | What it is |
| --- | --- |
| `themes/omadows/backgrounds/1-bloom-night.jpg` | Nine blue petals on deep navy, centred |
| `themes/omadows/backgrounds/2-bloom-azure.jpg` | Seven petals, right of centre |
| `themes/omadows-light/backgrounds/1-bloom-day.jpg` | Nine pale petals on white-blue, centred |
| `themes/omadows-light/backgrounds/2-bloom-sky.jpg` | Seven petals, left of centre |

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
- The palettes are original, chosen to feel like Windows 11's neutral surfaces and blue accent. They
  are not copied from Windows Terminal's schemes or from any Microsoft file.

## Fonts

None is bundled. The titlebar asks for Selawik, then Inter, then Noto Sans, then the system sans-serif, and
uses the first one installed. Selawik is Microsoft's open-source (SIL OFL) metric-compatible stand-in for Segoe
UI; if you want it, install it yourself. No Segoe font is used or named by any file that ships.

## Not used

No Microsoft wallpaper, font, icon, sound or logo. "Windows" and "Windows 11" appear only to say what
the look is going for. Windows is a trademark of Microsoft; this project is not affiliated with, endorsed by
or sponsored by Microsoft.
