-- Omadows Light. The window logic is in omadows.lua beside this file; this passes the light colours.
local theme = "omarchy.current.theme."
require(theme .. "omadows").apply({
  border = { focus = "rgba(0067c0ff)", rest = "rgba(0000001f)" },
  shadow = { color = "rgba(00000033)", inactive = "rgba(00000022)" },
  blur = { brightness = 1.0, vibrancy = 0.2, vibrancy_darkness = 0.0 },
  bar = {
    color = "rgba(f3f3f3f2)", inactive = "rgba(fafafaf2)",
    text = "rgb(1b1b1b)", glyph = "rgb(1b1b1b)", button_inactive = "rgba(00000000)",
  },
})
-- Windows-style keys. Skip them with an empty file ~/.config/omadows/no-keys.
require(theme .. "omadows_keys").apply()
