-- Omadows keys: Windows muscle memory on top of Omarchy's default bindings.
--
-- Loaded by each Omadows theme, so the keys come with the theme and go with it: switch to another
-- theme and Omarchy's own keys are back.
-- Skip all of it with an empty file ~/.config/omadows/no-keys.
--
--   Super+E             Files                      (new)
--   Super (tap)         Start menu                 (new; needs StartBar)
--   Super+D             Show desktop               (replaces Omarchy's agent dialogue; needs StartBar)
--   Super+L             Lock                       (replaces cycling the workspace layout)
--   Super+I             Omarchy settings menu      (replaces switching input language)
--   Super+V             Clipboard history          (replaces Omarchy's universal paste)
--   Super+Shift+S       Region screenshot          (replaces Omarchy's maps web app)
--   Ctrl+Shift+Esc      Task manager (btop)        (new)
--   Alt+F4              Close window               (new)
--   Alt+Tab             Window switcher            (replaces cycling focus; needs the omadows-switcher plugin)
--   Super+arrows        Snap and maximize a floating window; a tiled window moves focus as before
--
-- The displaced actions get a key of their own: cycling the workspace layout moves to Super+Shift+L
-- (Super+Alt+L still goes back), input language to Super+Alt+I (Super+Shift+I still goes back),
-- agent dialogue to Super+Alt+D. A key that your own ~/.config/hypr/bindings.lua binds is left to you.

local M = {}

-- This file's own name, to find omadows_switcher.lua beside it (the themes load both under one prefix).
local PREFIX = ((...) or ""):match("^(.*%.)") or ""

local TITLEBAR_HEIGHT = 30 -- Omarchy's, from default.hypr.workspace-modes
local INSET = 8

local function file_exists(path)
  local file = io.open(path, "r")
  if file then file:close() end
  return file ~= nil
end

local function config_home()
  local base = os.getenv("XDG_CONFIG_HOME")
  if not base or base == "" then base = (os.getenv("HOME") or "") .. "/.config" end
  return base
end

-- The part of a monitor windows have to themselves, as Omarchy computes it.
local function usable_area(monitor)
  local width = math.floor(monitor.width / monitor.scale + 0.5)
  local height = math.floor(monitor.height / monitor.scale + 0.5)
  if (monitor.transform or 0) % 2 == 1 then width, height = height, width end
  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

-- Super+Left / Super+Right on a floating window: the left or right half of its monitor.
local function snap(window, side)
  local monitor = window.monitor
  if not monitor or not monitor.width then return end
  if (window.fullscreen or 0) ~= 0 then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = window }))
  end
  local area = usable_area(monitor)
  local bar = (hl.plugin and hl.plugin.hyprbars) and TITLEBAR_HEIGHT or 0
  local width = math.floor((area.width - INSET * 3) / 2)
  local height = area.height - INSET * 2 - bar
  hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false, window = window }))
  hl.dispatch(hl.dsp.window.move({
    x = area.x + INSET + (side == "r" and width + INSET or 0),
    y = area.y + INSET + bar,
    relative = false, window = window,
  }))
end

-- Super+Up: maximize. Super+Down: restore a maximized window, minimize any other.
local function arrow(direction)
  return function()
    local window = hl.get_active_window()
    if not window or not window.floating then
      hl.dispatch(hl.dsp.focus({ direction = direction })) -- Omarchy's own key
    elseif direction == "l" or direction == "r" then
      snap(window, direction)
    elseif direction == "u" then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "set", window = window }))
    elseif (window.fullscreen or 0) ~= 0 then
      hl.dispatch(hl.dsp.window.fullscreen({ mode = "maximized", action = "unset", window = window }))
    else
      hl.exec_cmd("omarchy-hyprland-window-minimize")
    end
  end
end

local function read(path)
  local file = io.open(path, "r")
  if not file then return "" end
  local text = file:read("a") or ""
  file:close()
  return text
end

-- "SUPER + SHIFT + S" and "super+shift+s" are the same chord.
local function squash(text) return (text:upper():gsub("%s+", "")) end

local function named(keys) return M.user_binds:find(squash('"' .. keys .. '"'), 1, true) ~= nil end

-- Takes a key for itself, unless the user's own bindings.lua names it: that file loads later and wins.
-- Omarchy's default on the key (if any) goes first, and `moved` gives the actions it displaced a new key.
local function take(keys, description, dispatcher, moved, options)
  if named(keys) then return end
  hl.unbind(keys)
  o.bind(keys, description, dispatcher, options)
  for _, move in ipairs(moved or {}) do
    o.bind(move[1], move[2], move[3])
  end
end

-- The Alt+Tab switcher is a plugin: the key is taken only where it is installed and enabled (an entry in shell.json).
local function switcher_enabled(config, switcher)
  if not file_exists(config .. "/omarchy/plugins/" .. switcher.ID .. "/manifest.json") then return false end
  return squash(read(config .. "/omarchy/shell.json")):find(squash('"id":"' .. switcher.ID .. '"'), 1, true) ~= nil
end

function M.apply()
  local config = config_home()
  if file_exists(config .. "/omadows/no-keys") then return end
  M.user_binds = squash(read(config .. "/hypr/bindings.lua"))

  take("SUPER + E", "Files", { omarchy = "files" })
  take("ALT + F4", "Close window", hl.dsp.window.close())
  take("CTRL + SHIFT + ESCAPE", "Task manager", { tui = "btop", focus = true })
  take("SUPER + SHIFT + S", "Screenshot (region)", "omarchy-capture-screenshot region")
  take("SUPER + V", "Clipboard history", { panel = "omarchy.clipboard" })
  take("SUPER + I", "Omarchy settings", { menu = "setup" }, {
    { "SUPER + ALT + I", "Switch input language", "omarchy-input-method cycle" },
  })
  take("SUPER + L", "Lock", "omarchy-system-lock", {
    { "SUPER + SHIFT + L", "Cycle workspace layout", "omarchy-hyprland-workspace-layout-toggle" },
  })

  -- Show desktop is StartBar's: with no StartBar the key stays Omarchy's.
  if file_exists(config .. "/omarchy/plugins/io.github.bmaltais.startbar/manifest.json") then
    take("SUPER + D", "Show desktop", "omarchy-shell io.github.bmaltais.startbar showDesktop", {
      { "SUPER + ALT + D", "Agent dialogue", "omarchy-voice toggle" },
    })
    -- A tap of Super opens StartBar's Start menu, as in Windows. It is the release of the Super key itself,
    -- which Hyprland skips once another key or a mouse button was released during the hold (Omarchy's
    -- bind_hold relies on the same), so Super+E, Super+drag and the like never open it. It does not consume
    -- the release: apps still see the key come up. A Super_L / Super_R in your own bindings.lua is yours.
    for _, key in ipairs({ "Super_L", "Super_R" }) do
      if not M.user_binds:find(squash(key), 1, true) then
        take("SUPER + " .. key, "Start menu", "omarchy-shell io.github.bmaltais.startbar startMenu", nil,
          { release = true, transparent = true, non_consuming = true })
      end
    end
  end

  -- Alt+Tab and Alt+Shift+Tab go together: if your own bindings.lua names either, the switcher is left out.
  local switcher = require(PREFIX .. "omadows_switcher")
  if switcher_enabled(config, switcher) and not named("ALT + TAB") and not named("ALT + SHIFT + TAB") then
    switcher.apply(take)
  end

  take("SUPER + LEFT", "Snap left", arrow("l"))
  take("SUPER + RIGHT", "Snap right", arrow("r"))
  take("SUPER + UP", "Maximize", arrow("u"))
  take("SUPER + DOWN", "Restore or minimize", arrow("d"))
end

return M
