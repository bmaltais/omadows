#!/usr/bin/env python3
"""Checks every themes/*/colors.toml: all the keys Omarchy's themes have, the right mode, contrast,
and that the accent is a blue of the Windows 11 kind. Also the terminals stay near-opaque."""
import re
import sys
import tomllib
from pathlib import Path

KEYS = """mode accent selection muted background dark_background darker_background lighter_background
foreground dark_foreground light_foreground bright_foreground red yellow green cyan blue magenta orange brown
bright_red bright_yellow bright_green bright_cyan bright_blue bright_magenta""".split()
# Text colours: they have to read on the background. The rest of the palette is surfaces.
ACCENTS = "accent red yellow green cyan blue magenta orange brown muted".split() + [f"bright_{c}" for c in "red yellow green cyan blue magenta".split()]
MODES = {"omadows": "dark", "omadows-light": "light"}
HEX = re.compile(r"^#[0-9a-f]{6}$")


def luminance(hex_colour):
    channels = [int(hex_colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    r, g, b = [c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4 for c in channels]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    hi, lo = sorted((luminance(a), luminance(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def hue(hex_colour):
    r, g, b = [int(hex_colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    hi, lo = max(r, g, b), min(r, g, b)
    if hi == lo:
        return 0
    d = hi - lo
    h = ((g - b) / d) % 6 if hi == r else (b - r) / d + 2 if hi == g else (r - g) / d + 4
    return h * 60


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
