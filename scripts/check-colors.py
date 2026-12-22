#!/usr/bin/env python3
"""Checks every themes/*/colors.toml: all the keys Omarchy's themes have, the right mode, contrast,
and that the accent is a blue of the Windows 11 kind. Also the terminals stay near-opaque."""
import re
import sys
import tomllib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "colour"))
from accent_colour import contrast, hue  # noqa: E402  (the one place the WCAG maths lives)

KEYS = """mode accent selection muted background dark_background darker_background lighter_background
foreground dark_foreground light_foreground bright_foreground red yellow green cyan blue magenta orange brown
bright_red bright_yellow bright_green bright_cyan bright_blue bright_magenta""".split()
# Text colours: they have to read on the background. The rest of the palette is surfaces.
ACCENTS = "accent red yellow green cyan blue magenta orange brown muted".split() + [f"bright_{c}" for c in "red yellow green cyan blue magenta".split()]
MODES = {"omadows": "dark", "omadows-light": "light"}
HEX = re.compile(r"^#[0-9a-f]{6}$")


def main(root):
    failures = []
    for folder in sorted((root / "themes").iterdir()):
        colours = tomllib.loads((folder / "colors.toml").read_text())
        name = folder.name
        for key in KEYS:
            if key not in colours:
                failures.append(f"{name}: colors.toml has no {key}")
            elif key != "mode" and not HEX.match(colours[key]):
                failures.append(f"{name}: {key} is not a lowercase #rrggbb colour")
        if colours.get("mode") != MODES.get(name):
            failures.append(f"{name}: mode is {colours.get('mode')!r}, expected {MODES.get(name)!r}")
        if any(k not in colours for k in KEYS):
            continue
        bg = colours["background"]
        if contrast(colours["foreground"], bg) < 7:
            failures.append(f"{name}: foreground on background is under 7:1")
        if contrast(colours["bright_foreground"], colours["selection"]) < 7:
            failures.append(f"{name}: selection text is under 7:1")
        for key in ACCENTS:
            if contrast(colours[key], bg) < 3:
                failures.append(f"{name}: {key} on background is under 3:1")
        if not 200 <= hue(colours["accent"]) <= 215:
            failures.append(f"{name}: accent is not in the Windows blue range (hue 200 to 215)")
        # The window border and titlebar of hyprland.lua use the same blue as the accent.
        lua = (folder / "hyprland.lua").read_text()
        focus = re.search(r'focus = "rgba\(([0-9a-f]{6})ff\)"', lua)
        if not focus or "#" + focus.group(1) != colours["accent"]:
            failures.append(f"{name}: hyprland.lua focus border is not the accent colour")
        # The terminals carry the selection as a fixed value too, and ./accent rewrites it in the same places.
        for fname, pattern in (("foot.ini", r"^selection-background=([0-9a-f]{6})$"), ("ghostty.conf", r"^selection-background = #([0-9a-f]{6})$")):
            found = re.search(pattern, (folder / fname).read_text(), re.M)
            if not found or "#" + found.group(1) != colours["selection"]:
                failures.append(f"{name}: {fname} selection-background is not the selection colour")
        # Terminals stay close to solid: Mica is not glass, and Ghostty brightens light colours when see-through.
        foot = re.search(r"^alpha=([0-9.]+)$", (folder / "foot.ini").read_text(), re.M)
        ghostty = re.search(r"^background-opacity = ([0-9.]+)$", (folder / "ghostty.conf").read_text(), re.M)
        for label, found in (("foot alpha", foot), ("ghostty background-opacity", ghostty)):
            if found and float(found.group(1)) < 0.9:
                failures.append(f"{name}: {label} is under 0.9")
            if found and name == "omadows-light" and float(found.group(1)) < 1:
                failures.append(f"{name}: {label} must stay solid (Ghostty light-colour trap)")
    for line in failures:
        print("FAIL", line)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(Path(__file__).resolve().parent.parent))
