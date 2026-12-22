-- Omadows keys: Windows muscle memory on top of Omarchy's default bindings.
--
-- Loaded by each Omadows theme, so the keys come with the theme and go with it: switch to another
-- theme and Omarchy's own keys are back.
-- Skip all of it with an empty file ~/.config/omadows/no-keys.
--
--   Super+E             Files                      (new)
--   Super (tap)         Start menu                 (new; needs StartBar; StartBar's own tap when its startOnSuperTap is on)
--   Super+D             Show desktop               (replaces Omarchy's agent dialogue; needs StartBar)
--   Super+L             Lock                       (replaces cycling the workspace layout)
--   Super+I             Omarchy settings menu      (replaces switching input language)
--   Super+V             Clipboard history          (replaces Omarchy's universal paste)
--   Super+Shift+S       Region screenshot          (replaces Omarchy's Google Maps web app)
--   Ctrl+Shift+Esc      Task manager (btop)        (new)
--   Alt+F4              Close window               (new)
--   Alt+Tab             Window switcher            (replaces cycling focus; needs the omadows-switcher plugin)
--   Super+Tab           Task View                  (replaces next workspace; needs the omaview plugin, extras on taskview)
--   Super+arrows        Snap and maximize a floating window; a tiled window moves focus as before
--
-- The displaced actions get a key of their own: cycling the workspace layout moves to Super+Shift+L
-- (Super+Alt+L still goes back), input language to Super+Alt+I (Super+Shift+I still goes back),
-- agent dialogue to Super+Alt+D, universal paste to Super+Alt+V, the Google Maps web app to Super+Alt+Shift+S,
-- and next / previous workspace (Super+Tab, while the Task View has it) to Super+Ctrl+Right / Left
-- (Super+Shift+Tab still goes back as before). A key that your own ~/.config/hypr/bindings.lua binds is left to you (a commented-out line does not count).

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

-- The text of a Lua file without its comments: `-- ...` to the end of the line (also after code) and long comments
-- `--[[ ... ]]` / `--[==[ ... ]==]`. String contents stay, quoted or long-bracket ("--" inside a string is text), so a
-- bind written as code still counts and one the owner commented out does not.
local function strip_comments(text)
  local out, pos, len = {}, 1, #text
  local function long_open(at) -- "[", "="*, "[" at `at`: the level, and where the body starts
    local equals = text:match("^%[(=*)%[", at)
    return equals and #equals, equals and at + #equals + 2
  end
  local function long_close(level, from) -- the end of a long bracket body that starts at `from` (len + 1 when unclosed)
    local _, stop = text:find("]" .. string.rep("=", level) .. "]", from, true)
    return stop or len
  end
  while pos <= len do
    local c = text:sub(pos, pos)
    if c == "-" and text:sub(pos + 1, pos + 1) == "-" then
      local level, body = long_open(pos + 2)
      if level then
        pos = long_close(level, body) + 1
      else
        pos = (text:find("\n", pos, true) or len + 1) -- the newline itself stays: lines keep apart
      end
      out[#out + 1] = " "
    elseif c == '"' or c == "'" then
      local stop = pos + 1
      while stop <= len do
        local d = text:sub(stop, stop)
        if d == "\\" then stop = stop + 1 elseif d == c or d == "\n" then break end
        stop = stop + 1
      end
      out[#out + 1] = text:sub(pos, stop)
      pos = stop + 1
    elseif c == "[" and long_open(pos) then
      local level, body = long_open(pos)
      local stop = long_close(level, body)
      out[#out + 1] = text:sub(pos, stop)
      pos = stop + 1
    else
      local stop = text:find("[-\"'%[]", pos + 1) or len + 1
      out[#out + 1] = text:sub(pos, stop - 1)
      pos = stop
    end
  end
  return table.concat(out)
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
    if not named(move[1]) then o.bind(move[1], move[2], move[3]) end
  end
end

-- The Alt+Tab switcher and the Win+Tab Task View are plugins: their keys are taken only where the plugin is installed and
-- enabled (an entry in shell.json).
local function plugin_enabled(config, id)
  if not file_exists(config .. "/omarchy/plugins/" .. id .. "/manifest.json") then return false end
  return squash(read(config .. "/omarchy/shell.json")):find(squash('"id":"' .. id .. '"'), 1, true) ~= nil
end

-- A small JSON reader for shell.json (Lua has none here): objects, arrays, strings, numbers, true/false/null.
-- Returns the value, or nil plus a message for anything it does not follow; callers treat that as "unknown".
local function json_decode(text)
  local pos = 1
  local function fail(why) error("json: " .. why .. " at " .. pos, 0) end
  local function skip() pos = text:find("[^ \t\r\n]", pos) or #text + 1 end
  local value
  local function str()
    local out = {}
    pos = pos + 1
    while true do
      local stop = text:find('["\\]', pos)
      if not stop then fail("unterminated string") end
      out[#out + 1] = text:sub(pos, stop - 1)
      if text:sub(stop, stop) == '"' then pos = stop + 1; return table.concat(out) end
      local esc = text:sub(stop + 1, stop + 1)
      if esc == "u" then
        local hex = text:match("^%x%x%x%x", stop + 2) or fail("bad escape")
        local code = tonumber(hex, 16)
        out[#out + 1] = code < 128 and string.char(code) or "?" -- only equality of ASCII keys matters here
        pos = stop + 6
      else
        out[#out + 1] = ({ b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" })[esc] or fail("bad escape")
        pos = stop + 2
      end
    end
  end
  local function collection(close, item)
    pos = pos + 1
    skip()
    if text:sub(pos, pos) == close then pos = pos + 1; return end
    while true do
      skip(); item(); skip()
      local c = text:sub(pos, pos)
      pos = pos + 1
      if c == close then return end
      if c ~= "," then fail("expected , or " .. close) end
    end
  end
  function value()
    skip()
    local c = text:sub(pos, pos)
    if c == "{" then
      local obj = {}
      collection("}", function()
        if text:sub(pos, pos) ~= '"' then fail("expected a key") end
        local key = str()
        skip()
        if text:sub(pos, pos) ~= ":" then fail("expected :") end
        pos = pos + 1
        obj[key] = value()
      end)
      return obj
    elseif c == "[" then
      local arr = {}
      collection("]", function() arr[#arr + 1] = value() end)
      return arr
    elseif c == '"' then return str()
    end
    for word, result in pairs({ ["true"] = true, ["false"] = false }) do
      if text:sub(pos, pos + #word - 1) == word then pos = pos + #word; return result end
    end
    if text:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil end
    local number = text:match("^-?%d+%.?%d*[eE]?[+-]?%d*", pos)
    if not number or number == "" then fail("unexpected character") end
    pos = pos + #number
    return tonumber(number) or fail("bad number")
  end
  local ok, result = pcall(function()
    local top = value()
    skip()
    if pos <= #text then fail("trailing text") end
    return top
  end)
  if ok then return result end
  return nil, result
end

-- StartBar's own Super tap (its setting `startOnSuperTap`, docs/keyboard.md "For tools that bind the Super tap
-- themselves"): when it is on in StartBar's entry of shell.json, StartBar binds the tap and Omadows binds neither Super
-- key and listens to nothing, or Start would toggle twice. Anything unclear (no file, not JSON, no entry, any value
-- but true) or a StartBar without SuperTap.lua (2.0.2 and older ignore the setting) keeps Omadows' own tap.
local STARTBAR_ID = "io.github.bmaltais.startbar"
local TASKVIEW_ID = "io.github.bmaltais.omaview" -- omaview, its own repo; installed by `extras on taskview`

local function startbar_taps_super(config)
  if not file_exists(config .. "/omarchy/plugins/" .. STARTBAR_ID .. "/SuperTap.lua") then return false end
  local shell = json_decode(read(config .. "/omarchy/shell.json"))
  if type(shell) ~= "table" or type(shell.plugins) ~= "table" then return false end
  for _, entry in ipairs(shell.plugins) do -- the plugins list only: bar.layout can name the same id
    if type(entry) == "table" and entry.id == STARTBAR_ID then return entry.startOnSuperTap == true end
  end
  return false
end

-- The Super tap. A tap is the release of Super with nothing else done during the hold; this block decides
-- "was the hold a chord" in one place (was_chord), from three signals:
--  1. Keys. Hyprland's "input.keyboard.key" event is (XKB keycode, time, state: 0 up, 1 down, 2 repeat), XKB
--     being evdev + 8, so Super_L is 133 and Super_R 134. The press of V in Super+V comes while the terminal
--     still has focus, before the picker opens, so what the picker does to later events does not matter: a press
--     of any other key while a Super is down marks the hold as a chord.
--  2. The mouse. Buttons and the wheel are not key events, so Omarchy's Super+mouse binds (move, resize,
--     workspace scroll) get a twin on the same chord that only marks the hold. Hyprland runs every bind that
--     matches a chord; the twin is transparent and non-consuming, so Omarchy's own bind is unaffected.
--  3. The window. A backstop that needs no events: the active window is noted when the hold starts, and a hold
--     that ends with the same window at another position or size was a drag, a resize or a snap, whichever
--     bind did it. Another window being active at the end is a focus change, which a tap can cause: no signal.
-- Key state is bounded: one that has seen no key event for STALE_AFTER seconds is dropped, so a missed release
-- (lock screen, a grabbing app) cannot leave a hold stuck, and a Super press starts a fresh hold anyway. A mouse
-- mark does not go stale: a drag can last longer, and only a Super press or the release ends the hold.
local SUPER_CODES = { [133] = true, [134] = true }
local STALE_AFTER = 10
local START_MENU = "omarchy-shell io.github.bmaltais.startbar startMenu"
local POINTER_KEYS = { "mouse:272", "mouse:273", "mouse_down", "mouse_up" } -- what Omarchy binds with Super alone

M.clock = os.time

local super_tap = { down = {}, chord = false, pressed = false, last = 0, pointer = false, window = nil }

function super_tap.reset()
  super_tap.down, super_tap.chord, super_tap.pressed, super_tap.last = {}, false, false, 0
  super_tap.pointer, super_tap.window = false, nil
end

-- Where the active window is: nil when there is none or the API does not say (then there is no backstop).
local function window_place()
  local ok, place = pcall(function()
    local window = hl.get_active_window()
    if not window then return nil end
    return { window.address, window.at.x, window.at.y, window.size.x, window.size.y }
  end)
  return ok and place or nil
end

local function window_moved(before)
  local now = before and window_place()
  if not now or now[1] ~= before[1] then return false end
  for i = 2, 5 do
    if now[i] ~= before[i] then return true end
  end
  return false
end

local function on_key(code, _, state)
  local tap, now = super_tap, M.clock()
  if state == 0 then -- never drops the hold: the release of Super may come before its bind runs, after a long drag
    tap.down[code] = nil
    return
  end
  if next(tap.down) and now - tap.last > STALE_AFTER then tap.reset() end
  if SUPER_CODES[code] then
    if state ~= 1 then return end -- a repeat of a Super already held
    local other = false
    for held in pairs(tap.down) do other = other or held ~= code end
    tap.chord = other -- the second Super of a pair is a chord, a lone one starts a hold
    if not other then tap.pointer, tap.window = false, window_place() end
    tap.pressed = true
    tap.down[code] = true
    tap.last = now
  elseif next(tap.down) then
    tap.chord, tap.last = true, now
  end
end

-- The twin of Omarchy's Super+mouse binds. Hyprland runs it only with Super held, so the hold is known to be
-- on even when the press of Super was not seen (a reload during the hold).
function super_tap.mouse_used()
  super_tap.pressed, super_tap.pointer, super_tap.last = true, true, M.clock()
end

-- (Re)subscribe once per apply; a reload removes the old subscription and starts from a clean state.
function super_tap.listen()
  if super_tap.subscription then return end -- both Super keys share the one listener
  super_tap.subscription = hl.on("input.keyboard.key", on_key)
  -- No unbind first: that would take Omarchy's own bind on the chord away. No description: the keybindings
  -- menu lists a Lua bind only when it has one.
  for _, button in ipairs(POINTER_KEYS) do
    hl.bind("SUPER + " .. button, super_tap.mouse_used, { transparent = true, non_consuming = true })
  end
end

function super_tap.stop()
  if super_tap.subscription then pcall(function() super_tap.subscription:remove() end) end
  super_tap.subscription = nil
  super_tap.reset()
end

-- Was the hold a chord? Only a hold we saw (or the mouse bind proved) can be.
local function was_chord()
  local tap = super_tap
  if not tap.pressed then return false end
  if tap.pointer or window_moved(tap.window) then return true end
  return tap.chord and M.clock() - tap.last <= STALE_AFTER
end

-- The release of Super. A hold that was a chord opens nothing; any other release (a bare tap, a tap with a
-- pointer move, or a hold whose press we never saw) is a tap.
function super_tap.open()
  local chord = was_chord()
  super_tap.reset()
  if not chord then hl.exec_cmd(START_MENU) end
end

function M.apply()
  super_tap.stop()
  local config = config_home()
  if file_exists(config .. "/omadows/no-keys") then return end
  M.user_binds = squash(strip_comments(read(config .. "/hypr/bindings.lua"))) -- a commented-out bind is not yours

  take("SUPER + E", "Files", { omarchy = "files" })
  take("ALT + F4", "Close window", hl.dsp.window.close())
  take("CTRL + SHIFT + ESCAPE", "Task manager", { tui = "btop", focus = true })
  take("SUPER + SHIFT + S", "Screenshot (region)", "omarchy-capture-screenshot region", {
    { "SUPER + ALT + SHIFT + S", "Google Maps", { webapp = "https://maps.google.com/", focus = true } },
  })
  -- Omarchy's universal paste is `o.universal_paste` (default/hypr/bindings/clipboard.lua); an Omarchy without it has none to move.
  take("SUPER + V", "Clipboard history", { panel = "omarchy.clipboard" },
    o.universal_paste and { { "SUPER + ALT + V", "Universal paste", o.universal_paste } } or nil)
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
    -- A tap of Super opens StartBar's Start menu, as in Windows. It is the release of the Super key itself.
    -- Unless StartBar does it itself (its startOnSuperTap setting, above): then none of this.
    -- Being transparent, that bind runs after any chord too, so super_tap (above) decides whether the hold was
    -- one: another key, a Super+mouse bind, or the window moved. It does not consume the release: apps still
    -- see the key come up. A Super_L / Super_R in your own bindings.lua is yours.
    local startbar_taps = startbar_taps_super(config)
    for _, key in ipairs(startbar_taps and {} or { "Super_L", "Super_R" }) do
      if not M.user_binds:find(squash(key), 1, true) then
        take("SUPER + " .. key, "Start menu", super_tap.open, nil,
          { release = true, transparent = true, non_consuming = true })
        super_tap.listen()
        if o.bind_commands then o.bind_commands[super_tap.open] = START_MENU end -- the keybindings menu runs this
      end
    end
  end

  -- Alt+Tab and Alt+Shift+Tab go together: if your own bindings.lua names either, the switcher is left out.
  local switcher = require(PREFIX .. "omadows_switcher")
  if plugin_enabled(config, switcher.ID) and not named("ALT + TAB") and not named("ALT + SHIFT + TAB") then
    switcher.apply(take)
  end

  -- Win+Tab is a toggle (an overlay plugin, Omarchy's `{ panel = id }` dispatcher). Omarchy's next / previous workspace on that
  -- key go to Windows' switch-desktop keys, Super+Ctrl+Right / Left. Only while the plugin is installed and enabled, and the
  -- user's bindings.lua does not name Super+Tab; with the plugin gone the themes leave Super+Tab to Omarchy again.
  if plugin_enabled(config, TASKVIEW_ID) then
    take("SUPER + TAB", "Task View", { panel = TASKVIEW_ID }, {
      { "SUPER + CTRL + RIGHT", "Next workspace", hl.dsp.focus({ workspace = "m+1" }) },
      { "SUPER + CTRL + LEFT", "Previous workspace", hl.dsp.focus({ workspace = "m-1" }) },
    })
  end

  take("SUPER + LEFT", "Snap left", arrow("l"))
  take("SUPER + RIGHT", "Snap right", arrow("r"))
  take("SUPER + UP", "Maximize", arrow("u"))
  take("SUPER + DOWN", "Restore or minimize", arrow("d"))
end

return M
