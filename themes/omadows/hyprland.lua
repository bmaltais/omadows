-- Omadows (dark). The window logic is in omadows.lua beside this file; this passes the dark colours.
local theme = "omarchy.current.theme."
require(theme .. "omadows").apply({
  border = { focus = "rgba(2b88d8ff)", rest = "rgba(ffffff1a)" },
  shadow = { color = "rgba(00000066)", inactive = "rgba(00000040)" },
  blur = { brightness = 0.9, vibrancy = 0.2, vibrancy_darkness = 0.0 },
  bar = {
    color = "rgba(202020f2)", inactive = "rgba(2b2b2bf2)",
    text = "rgb(f3f3f3)", glyph = "rgb(f3f3f3)", button_inactive = "rgba(00000000)",
  },
})
-- Windows-style keys. Skip them with an empty file ~/.config/omadows/no-keys.
require(theme .. "omadows_keys").apply()
