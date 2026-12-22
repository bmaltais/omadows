-- Omadows: the window look of omadows, shared by both themes.
--
-- A theme's hyprland.lua calls M.apply(tokens) with its colours. Everything else is here, once:
-- gaps, a 1px accent border, rounded corners, a soft shadow, light blur, and Windows 11-style
-- titlebars (minimize, maximize, close on the right) on top of Omarchy's own.
--
-- Omarchy sets its titlebars up after the theme loads (default.hypr.workspace-modes, M.apply).
-- So the titlebars wrap that function: let Omarchy do its work with its buttons set aside, then
-- lay Omadows' options and buttons on top. If any piece is not as expected (the plugin is not
-- installed, Omarchy renamed something, an option is unknown to this plugin build), the stock
-- titlebars stay, and there is no config error.
--
-- The wrapping idea comes from robertgarcia/omarchy-macos (MIT), through omatosh.

local M = {}

local BAR_HEIGHT = 32
local ROUNDING = 8
-- Pango reads a comma list as a fallback chain; a family that is not installed is skipped.
local FONT = "Selawik, Inter, Noto Sans, sans-serif"
-- Omarchy's blur values, set again after its Glassy toggles (which load after the theme and replace them).
local BLUR = { size = 6, passes = 2, new_optimizations = true, xray = false, noise = 0.01, contrast = 1.0, popups = true }

local function blur_values(t)
  local blur = {}
  for _, source in ipairs({ BLUR, t.blur or {} }) do
    for k, v in pairs(source) do blur[k] = v end
  end
  return blur
end

-- Borders, corners, shadow and blur. Runs while the theme loads, which is before the toggles.
local function look(t)
  hl.config({
    general = {
      gaps_in = 4, gaps_out = 8, border_size = 1,
      col = { active_border = t.border.focus, inactive_border = t.border.rest },
    },
    group = { col = { border_active = t.border.focus, border_inactive = t.border.rest } },
    decoration = {
      rounding = ROUNDING,
      shadow = { enabled = true, range = 24, render_power = 3, offset = { 0, 8 }, color = t.shadow.color, color_inactive = t.shadow.inactive },
      blur = blur_values(t),
    },
  })
end

local function has_option(name)
  return hl.get_config("plugin.hyprbars." .. name) ~= nil
end

-- Only the options this plugin build knows; an unknown one would be a config error.
local function known(options)
  local out = {}
  for name, value in pairs(options) do
    if has_option(name) then out[name] = value end
  end
  return out
end

local function bar_options(t)
  local bar = t.bar
  local options = known({
    bar_height = BAR_HEIGHT,
    bar_blur = false,
    bar_color = bar.color,
    bar_color_inactive = bar.inactive,
    bar_text_font = FONT,
    bar_text_size = 12,
    bar_text_weight = "normal",
    bar_text_align = "left",
    bar_title_enabled = true,
    bar_app_icon = false,
    bar_buttons_alignment = "right",
    bar_padding = 8,
    bar_button_padding = 4,
    button_rounding = 4,
    icon_on_hover = false,
    inactive_button_color = bar.button_inactive,
  })
  options.col = { text = bar.text }
  return options
end

-- The plugin has no hover colour for a button, so the Windows red close button on hover is not
-- possible: the buttons are plain glyphs. The first button added sits at the window's edge.
local function bar_buttons(t)
  local window = [[window = "address:%WINDOW%"]]
  local dispatch = "hyprctl dispatch 'hl.dsp.window."
  return {
    { icon = "×", shape = "close", action = dispatch .. "close({ " .. window .. " })'" },
    { icon = "□", shape = "maximize",
      action = dispatch .. "fullscreen({ mode = \"maximized\", action = \"toggle\", " .. window .. " })'" },
    { icon = "−", shape = "minimize", action = "omarchy-hyprland-window-minimize %WINDOW%" },
  }
end

local function lay_omadows_on_top(t, add_button)
  hl.config({ plugin = { hyprbars = bar_options(t) } })
  for _, b in ipairs(bar_buttons(t)) do
    add_button({ bg_color = "rgba(00000000)", fg_color = t.bar.glyph, size = 22, icon = b.icon, shape = b.shape, action = b.action })
  end
end

-- Runs Omarchy's apply with its buttons set aside, then lays Omadows on top.
local function omadows_apply(t, apply, ...)
  local bars = hl.plugin and hl.plugin.hyprbars
  -- No plugin yet: Omarchy loads it in this very call and reloads the config, and the next load
  -- finds it. Nothing to wrap now.
  if not bars or type(bars.add_button) ~= "function" then
    return apply(...)
  end

  local add_button = bars.add_button
  local set_aside = {}
  bars.add_button = function(button) set_aside[#set_aside + 1] = button end
  local done, err = pcall(apply, ...)
  bars.add_button = add_button
  if not done then error(err, 0) end

  -- If Omadows fails half way, Omarchy's own buttons go back, so the window is never left bare.
  local ours_done = pcall(lay_omadows_on_top, t, add_button)
  if not ours_done then
    for _, button in ipairs(set_aside) do pcall(add_button, button) end
  end
end

local function wrap_titlebars(t)
  local found, modes = pcall(require, "default.hypr.workspace-modes")
  if not found or type(modes) ~= "table" or type(modes.apply) ~= "function" then return end
  local apply = modes.apply
  modes.apply = function(...)
    omadows_apply(t, apply, ...)
    -- Omarchy's Glassy toggles ran before this; put the blur values back. `enabled` is left alone,
    -- so the no-animations toggle and software rendering still switch blur off.
    hl.config({ decoration = { blur = blur_values(t) } })
  end
end

-- install.sh --appearance leaves the name of its cursor theme in a file. Hyprland takes its cursor from the
-- environment when it starts (and copies it to gsettings), so a login into an Omadows theme needs it there.
-- The switch itself is done live by the theme-set hook (appearance/omadows-appearance); this only makes it stick.
local function cursor_env()
  if type(hl.env) ~= "function" then return end
  local state = os.getenv("XDG_STATE_HOME") or ((os.getenv("HOME") or "") .. "/.local/state")
  local file = io.open(state .. "/omadows/appearance/cursor", "r")
  if not file then return end
  local name = file:read("l")
  file:close()
  if name and name:match("^[%w_.-]+$") then hl.env("XCURSOR_THEME", name) end
end

function M.apply(t)
  look(t)
  cursor_env()
  wrap_titlebars(t)
end

return M
