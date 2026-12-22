"""The files of an Omadows theme, written from a palette: colors.toml, hyprland.lua, foot.ini and ghostty.conf.

One source of truth for what the shipped themes/omadows* files hold besides their colours: tests/dress_test.py renders the
shipped palettes and compares them with those files, so the two cannot drift apart. `./dress` uses the same functions.
"""
from dress_colour import OUTPUT_KEYS

# What differs between the dark and the light look, apart from the colours of the palette.
MODE = {
    "dark": {
        "rest": "rgba(ffffff1a)", "shadow": "rgba(00000066)", "shadow_inactive": "rgba(00000040)", "brightness": "0.9",
        "bar_inactive": None,  # the palette's lighter_background
        "alpha": "0.95",
    },
    "light": {
        "rest": "rgba(0000001f)", "shadow": "rgba(00000033)", "shadow_inactive": "rgba(00000022)", "brightness": "1.0",
        "bar_inactive": "fafafa",
        "alpha": None,
    },
}

GHOSTTY_LIGHT_NOTE = """# {name}: solid on purpose. Ghostty multiplies its background by the opacity in linear light,
# which Hyprland adds up as sRGB, so light colours go white as soon as they are see-through."""


def raw(colour):
    """#rrggbb -> rrggbb"""
    return colour[1:]


def colors_toml(palette):
    """colors.toml text for `palette`, in the order of the shipped files, with a blank line between the groups."""
    lines = [f'mode = "{palette["mode"]}"', ""]
    groups = (("accent", "selection", "selection_background", "selection_foreground", "muted"),
              ("background", "dark_background", "darker_background", "lighter_background"),
              ("foreground", "dark_foreground", "light_foreground", "bright_foreground"),
              ("red", "yellow", "green", "cyan", "blue", "magenta", "orange", "brown"),
              ("bright_red", "bright_yellow", "bright_green", "bright_cyan", "bright_blue", "bright_magenta"))
    assert {k for g in groups for k in g} | {"mode"} == set(OUTPUT_KEYS)
    for group in groups:
        lines += [f'{key} = "{palette[key]}"' for key in group]
        lines.append("")
    return "\n".join(lines[:-1]) + "\n"


def hyprland_lua(palette, title):
    """The theme's hyprland.lua: the tokens omadows.lua's apply() takes. `title` opens the first comment line."""
    m = MODE[palette["mode"]]
    bar_inactive = m["bar_inactive"] or raw(palette["lighter_background"])
    return f"""-- {title}. The window logic is in omadows.lua beside this file; this passes the {palette["mode"]} colours.
local theme = "omarchy.current.theme."
require(theme .. "omadows").apply({{
  border = {{ focus = "rgba({raw(palette["accent"])}ff)", rest = "{m["rest"]}" }},
  shadow = {{ color = "{m["shadow"]}", inactive = "{m["shadow_inactive"]}" }},
  blur = {{ brightness = {m["brightness"]}, vibrancy = 0.2, vibrancy_darkness = 0.0 }},
  bar = {{
    color = "rgba({raw(palette["background"])}f2)", inactive = "rgba({bar_inactive}f2)",
    text = "rgb({raw(palette["foreground"])})", glyph = "rgb({raw(palette["foreground"])})", button_inactive = "rgba(00000000)",
  }},
}})
-- Windows-style keys. Skip them with an empty file ~/.config/omadows/no-keys.
require(theme .. "omadows_keys").apply()
"""


def foot_ini(palette):
    """foot.ini: Omarchy's template with the palette in it, plus alpha= on the dark look."""
    p = {k: raw(v) for k, v in palette.items() if k != "mode"}
    alpha = MODE[palette["mode"]]["alpha"]
    return f"""[colors-dark]
foreground={p["foreground"]}
background={p["background"]}
{f"alpha={alpha}" + chr(10) if alpha else ""}# Blur only applies while the background is see-through, as with Glassy windows,
# and foot reads it only at launch, so it is on from the start.
blur=yes
selection-foreground={p["selection_foreground"]}
selection-background={p["selection_background"]}

cursor={p["background"]} {p["bright_foreground"]}

regular0={p["background"]}
regular1={p["red"]}
regular2={p["green"]}
regular3={p["yellow"]}
regular4={p["blue"]}
regular5={p["magenta"]}
regular6={p["cyan"]}
regular7={p["foreground"]}

bright0={p["muted"]}
bright1={p["bright_red"]}
bright2={p["bright_green"]}
bright3={p["bright_yellow"]}
bright4={p["bright_blue"]}
bright5={p["bright_magenta"]}
bright6={p["bright_cyan"]}
bright7={p["bright_foreground"]}
"""


def ghostty_conf(palette, name):
    """ghostty.conf: Omarchy's template with the palette in it, then `name`'s own lines (see-through on the dark look only)."""
    alpha = MODE[palette["mode"]]["alpha"]
    tail = (f"# {name}: a hint of see-through (Mica-like), with blur behind it.\nbackground-opacity = {alpha}\nbackground-blur = true\n"
            if alpha else GHOSTTY_LIGHT_NOTE.format(name=name) + "\n")
    p = palette
    palette_lines = "\n".join(f"palette = {i}={colour}" for i, colour in enumerate(
        [p["background"], p["red"], p["green"], p["yellow"], p["blue"], p["magenta"], p["cyan"], p["foreground"],
         p["muted"], p["bright_red"], p["bright_green"], p["bright_yellow"], p["bright_blue"], p["bright_magenta"],
         p["bright_cyan"], p["bright_foreground"]]))
    return f"""background = {p["background"]}
foreground = {p["foreground"]}
cursor-color = {p["bright_foreground"]}
selection-background = {p["selection_background"]}
selection-foreground = {p["selection_foreground"]}

{palette_lines}

{tail}"""
