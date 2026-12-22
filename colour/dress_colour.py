"""The colour logic of `omadows dress`: read any Omarchy theme's colors.toml, adapt it to the Windows 11 look.

resolve_source  a theme's colors.toml text -> every key Omarchy resolves (omarchy-theme-color --all), validated
adapt           those keys -> the palette of the dressed theme, and the list of rules that fired

No file is read or written here. The rules (Fluent: neutral surfaces, colour only in the accent):
  surfaces      fixed Fluent neutrals, by the theme's resolved mode (or the mode you force)
  accent        the theme's accent through derive(): 4.5:1 on the surface; selection 7:1 with the brightest text
  foreground    the theme's when it reads 7:1 on the surface, else the Fluent text
  ANSI colours  verbatim; any under 3:1 on the surface gets its lightness moved (adjust_lightness)
  accent        optionally one you give instead of the theme's (`accent=`), through the same rules
"""
import re
from typing import NamedTuple

import accent_colour as ac

CONTRAST_FOREGROUND = 7.0
CONTRAST_ANSI = 3.0
# A neon accent (HSV saturation and value both high: #00ff9c, not the deep Fluent blue #0067c0) keeps its hue and
# saturation; only the selection, a large patch of colour behind text, is held to SELECTION_SATURATION_MAX.
NEON_SATURATION = 0.85
NEON_VALUE = 0.9
SELECTION_SATURATION_MAX = 0.65
# Under this HSL saturation an accent counts as grey (Windows allows grey accents).
GREY_SATURATION = 0.10

# The keys Omarchy needs of a palette, in the order the dressed colors.toml lists them.
SURFACE_KEYS = ("background", "dark_background", "darker_background", "lighter_background")
TEXT_KEYS = ("foreground", "dark_foreground", "light_foreground", "bright_foreground")
ANSI_KEYS = ("red", "yellow", "green", "cyan", "blue", "magenta", "orange", "brown",
             "bright_red", "bright_yellow", "bright_green", "bright_cyan", "bright_blue", "bright_magenta")
REQUIRED = ("accent", "background", "foreground", "red", "yellow", "green", "cyan", "blue", "magenta")
OUTPUT_KEYS = ("mode", "accent", "selection", "selection_background", "selection_foreground", "muted",
               *SURFACE_KEYS, *TEXT_KEYS, *ANSI_KEYS)

# The shipped Omadows palettes (themes/omadows*/colors.toml): what a dressed theme falls back to.
FLUENT = {
    "dark": {
        "accent": "#2b88d8", "selection": "#1e4a73", "muted": "#8a8a8a",
        "background": "#202020", "dark_background": "#1c1c1c", "darker_background": "#171717", "lighter_background": "#2b2b2b",
        "foreground": "#f3f3f3", "dark_foreground": "#a0a0a0", "light_foreground": "#cfcfcf", "bright_foreground": "#ffffff",
    },
    "light": {
        "accent": "#0067c0", "selection": "#c2daf3", "muted": "#6b6b6b",
        "background": "#f3f3f3", "dark_background": "#e8e8e8", "darker_background": "#dcdcdc", "lighter_background": "#ffffff",
        "foreground": "#1b1b1b", "dark_foreground": "#5c5c5c", "light_foreground": "#383838", "bright_foreground": "#000000",
    },
}

# Omarchy's aliases (omarchy-theme-color): the short names, the 16 ANSI slots and `purple`.
SHORT = {"background": "bg", "dark_background": "dark_bg", "darker_background": "darker_bg", "lighter_background": "lighter_bg",
         "foreground": "fg", "dark_foreground": "dark_fg", "light_foreground": "light_fg", "bright_foreground": "bright_fg"}
COLOUR_N = {"red": "color1", "green": "color2", "yellow": "color3", "blue": "color4", "magenta": "color5", "cyan": "color6",
            "bright_red": "color9", "bright_green": "color10", "bright_yellow": "color11", "bright_blue": "color12",
            "bright_magenta": "color13", "bright_cyan": "color14"}
# selection, selection_background and selection_foreground are not here: dress derives its own, so a value Omarchy
# accepts there (an 8-digit #rrggbbaa, say) is no reason to refuse the theme.
COLOUR_KEYS = ({*SHORT, *SHORT.values(), *COLOUR_N, *COLOUR_N.values(), "accent", "muted", "orange", "brown", "purple", "bright_purple"}
               | {f"color{i}" for i in range(16)} | set(ANSI_KEYS) | set(SURFACE_KEYS) | set(TEXT_KEYS))
HEX_ANY = re.compile(r"^#[0-9a-fA-F]{6}$")
# What omarchy-theme-color accepts as a key and as a value (it skips the others).
KEY_OK = re.compile(r"^[A-Za-z0-9_-]+$")
VALUE_OK = re.compile(r"^[A-Za-z0-9#(),._+/% -]*$")


class SourceError(Exception):
    """The source theme's colors.toml cannot be used; the message names the key."""


class Adapted(NamedTuple):
    palette: dict  # OUTPUT_KEYS -> value
    rules: list  # one sentence per rule that fired
    numbers: dict  # contrast figures for the report


def parse_colors(text):
    """{key: value} of a colors.toml the way omarchy-theme-color reads it: line by line, [headers] and TOML rules ignored,
    quotes stripped, the last of a repeated key wins, a key or value it would skip is skipped, an empty value is no value."""
    table = {}
    for line in text.splitlines():
        key, sep, value = line.partition("=")
        key = re.sub(r"[\"' ]", "", key)
        if not sep or not key or key.startswith("#"):
            continue
        quote = re.search(r"[\"']", value)
        value = value[quote.end():].split('"')[0].split("'")[0] if quote else value.strip()
        if KEY_OK.match(key) and VALUE_OK.match(value):
            table[key] = value
    return {key: value for key, value in table.items() if value}


def _mix(start, end, share):
    """Omarchy's mix_color: `share` of `end` into `start`, per channel, rounded."""
    a, b = ac.parse_hex(start), ac.parse_hex(end)
    return ac.to_hex(*[int(x * (1 - share) + y * share + 0.5) for x, y in zip(a, b)])


def resolve_source(text, light_mode_file=False):
    """The keys of a colors.toml the way Omarchy resolves them, as lowercase #rrggbb, plus `mode`.

    SourceError (naming the key) for a colour that is not #rrggbb, or a required colour with no value (after the
    aliases: bg, color0..15, purple...). `light_mode_file`: the theme has a light.mode file beside it."""
    table = parse_colors(text)
    values = {}
    for key, value in table.items():
        if key not in COLOUR_KEYS:
            continue
        if not HEX_ANY.match(value):
            raise SourceError(f"{key} is {value!r}, not a #rrggbb colour")
        values[key] = value.lower()

    def alias(key, *fallbacks):
        if key not in values:
            for other in fallbacks:
                if other in values:
                    values[key] = values[other]
                    return

    for key, short in SHORT.items():
        alias(key, short)
    alias("background", "color0")
    alias("foreground", "color7")
    for key, slot in COLOUR_N.items():
        alias(key, slot)
    alias("magenta", "purple")
    alias("bright_magenta", "bright_purple")
    alias("light_foreground", "color7", "foreground")
    alias("bright_foreground", "color15", "foreground")
    alias("lighter_background", "color0", "background")
    alias("dark_foreground", "color8", "foreground")
    alias("muted", "color8", "dark_foreground")
    for key in REQUIRED:
        if key == "accent":
            alias("accent", "color4", "blue")  # omarchy: accent falls back to color4, even when `blue` says otherwise
        if key not in values:
            raise SourceError(f"{key} is missing")
    alias("orange", "yellow")
    if "brown" not in values:
        values["brown"] = _mix(values["orange"], "#000000", 0.5)
    for key, base in (("red", "bright_red"), ("yellow", "bright_yellow"), ("green", "bright_green"), ("cyan", "bright_cyan"),
                      ("blue", "bright_blue"), ("magenta", "bright_magenta")):
        if base not in values:
            values[base] = _mix(values[key], "#ffffff", 0.2)
    for key, share in (("dark_background", 0.25), ("darker_background", 0.5)):
        if key not in values:
            values[key] = _mix(values["background"], "#000000", share)
    # Omarchy keeps a `mode` (else a `theme_type`) as written, and only "light" is light: "Light" or "sepia" are not.
    mode = table.get("mode") or table.get("theme_type")
    if not mode:
        if light_mode_file:
            mode = "light"
        else:
            r, g, b = ac.parse_hex(values["background"])
            mode = "light" if r + g + b > 382 else "dark"
    values["mode"] = "light" if mode == "light" else "dark"
    return values


def _saturation(colour):
    return ac.to_hsl(colour)[1]


def is_neon(colour):
    top, bottom = max(ac.parse_hex(colour)) / 255, min(ac.parse_hex(colour)) / 255
    return top >= NEON_VALUE and (top - bottom) / top >= NEON_SATURATION


def adapt(source, force_mode=None, accent=None):
    """The dressed palette for a resolved `source` (see resolve_source), under the Windows 11 look.

    `force_mode` is "light" or "dark", or None to follow the theme. `accent` is a #rrggbb that replaces the theme's own
    accent and then goes through the same rules. The rules list says what was changed and why."""
    rules = []
    if accent:
        rules.append(f"accent {accent} chosen by you replaces the theme's own {source['accent']}; it goes through the rules below like any accent")
        source = {**source, "accent": accent}
    mode = force_mode or source["mode"]
    if force_mode and force_mode != source["mode"]:
        rules.append(f"mode forced to {mode} (the theme is {source['mode']}): the Fluent {mode} surfaces are used and every colour is re-checked on them")
    fluent = FLUENT[mode]
    palette = {"mode": mode, **{key: fluent[key] for key in (*SURFACE_KEYS, *TEXT_KEYS, "muted")}}
    surface = palette["background"]
    numbers = {"surface": surface}
    rules.append(f"surfaces: the theme's background {source['background']} is replaced by the fixed Fluent {mode} neutrals ({surface}, {palette['dark_background']}, {palette['darker_background']}, {palette['lighter_background']})")

    # Foreground: the theme's own when it reads 7:1 on the Fluent surface.
    ratio = ac.contrast(source["foreground"], surface)
    numbers["foreground"] = (source["foreground"], ratio)
    if ratio >= CONTRAST_FOREGROUND:
        palette["foreground"] = source["foreground"]
    else:
        rules.append(f"foreground {source['foreground']} replaced by the Fluent text {fluent['foreground']}: it was {ratio:.1f}:1 on {surface}, under {CONTRAST_FOREGROUND:g}:1")

    # Accent and selection: derive() against the Fluent surface and the Fluent brightest text.
    base = source["accent"]
    sat = _saturation(base)
    neon = is_neon(base)
    derived = ac.derive(base, surface, palette["bright_foreground"], SELECTION_SATURATION_MAX if neon else None)
    if derived is None:
        rules.append(f"accent {base} cannot be made readable on {surface} with a selection to match: the Fluent accent {fluent['accent']} is used")
        palette["accent"], palette["selection"] = fluent["accent"], fluent["selection"]
    else:
        palette["accent"], palette["selection"] = derived.accent, derived.selection
        if derived.accent != base:
            rules.append(f"accent clamped for contrast: {base} -> {derived.accent} (lightness only), {ac.contrast(base, surface):.1f}:1 -> {derived.accent_ratio:.1f}:1 on {surface}")
        if neon:
            rules.append(f"neon accent {base}: its hue and saturation are kept, only its lightness moves; the selection's saturation is capped at {SELECTION_SATURATION_MAX:g}")
        elif sat < GREY_SATURATION:
            rules.append(f"grey accent (saturation {sat:.2f}) kept: it reads {derived.accent_ratio:.1f}:1, and Windows allows grey accents")
    palette["selection_background"] = palette["selection"]
    palette["selection_foreground"] = palette["bright_foreground"]
    numbers["accent"] = (palette["accent"], ac.contrast(palette["accent"], surface))
    numbers["selection"] = (palette["selection"], ac.contrast(palette["bright_foreground"], palette["selection"]))

    # ANSI colours: verbatim, lightness only when under 3:1 on the surface.
    fixed, stuck = [], []
    worst = 21.0
    for key in (*ANSI_KEYS, "muted"):
        colour = source[key] if key != "muted" else source["muted"]
        if ac.contrast(colour, surface) < CONTRAST_ANSI:
            moved = ac.adjust_lightness(colour, surface, CONTRAST_ANSI)
            if moved is None:
                stuck.append(f"{key} {colour}")
            else:
                fixed.append(f"{key} {colour} -> {moved}")
                colour = moved
        palette[key] = colour
        worst = min(worst, ac.contrast(colour, surface))
    if fixed:
        # Dull on a dark surface means too dark, so they are lightened; on a light surface too light, so darkened.
        rules.append(f"ANSI {'darkened' if mode == 'light' else 'lightened'} for {CONTRAST_ANSI:g}:1 on {surface}: " + ", ".join(fixed))
    if stuck:
        rules.append("ANSI left as the theme has them (no lightness reaches 3:1): " + ", ".join(stuck))
    numbers["ansi_worst"] = worst
    return Adapted({key: palette[key] for key in OUTPUT_KEYS}, rules, numbers)
