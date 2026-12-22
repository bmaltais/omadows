-- Unit test of lua/omadows.lua and lua/omadows_keys.lua against a mock of Hyprland's `hl`, Omarchy's `o`
-- and its workspace-modes. Run: lua tests/omadows_test.lua (scripts/check does, with XDG_CONFIG_HOME
-- pointing at a scratch folder). Prints a line per failure; exits 1 on any.
package.path = "./lua/?.lua;" .. package.path

local failures = 0
local function expect(what, condition)
  if not condition then failures = failures + 1; print("FAIL: " .. what) end
end

local config_home = assert(os.getenv("XDG_CONFIG_HOME"), "XDG_CONFIG_HOME must be a scratch folder")
assert(config_home:find("tmp", 1, true), "refusing to run against " .. config_home)
local function write(path, text)
  os.execute("mkdir -p \"$(dirname '" .. config_home .. "/" .. path .. "')\"")
  local f = assert(io.open(config_home .. "/" .. path, "w"))
  f:write(text or "")
  f:close()
end
local function remove(path) os.execute("rm -rf '" .. config_home .. "/" .. path .. "'") end

local tokens = {
  border = { focus = "f", rest = "r" },
  shadow = { color = "c", inactive = "i" },
  blur = { brightness = 0.9 },
  bar = { color = "b", inactive = "bi", text = "t", glyph = "g", button_inactive = "x" },
}

-- ---------------------------------------------------------------- the window look
-- A fresh world: a mock hl, an Omarchy apply that adds two buttons, and Omadows loaded over it.
local function world(opts)
  opts = opts or {}
  local w = { configs = {}, added = {} }
  local plugin
  if not opts.no_plugin then
    plugin = { hyprbars = { add_button = function(b)
      if opts.ours_fails and b.shape then error("bad button") end
      w.added[#w.added + 1] = b
    end } }
  end
  w.original_add = plugin and plugin.hyprbars.add_button
  _G.hl = {
    plugin = plugin,
    config = function(t) w.configs[#w.configs + 1] = t end,
    get_config = function(name)
      local known = opts.known or { ["plugin.hyprbars.bar_height"] = true, ["plugin.hyprbars.bar_color"] = true,
        ["plugin.hyprbars.bar_buttons_alignment"] = true }
      return known[name]
    end,
  }
  w.apply_calls = 0
  local modes = { apply = function()
    w.apply_calls = w.apply_calls + 1
    if hl.plugin then
      hl.plugin.hyprbars.add_button({ icon = "omarchy-1" })
      hl.plugin.hyprbars.add_button({ icon = "omarchy-2" })
    end
    if opts.omarchy_raises then error("omarchy broke", 0) end
  end }
  if opts.no_apply then modes.apply = nil end
  package.preload["default.hypr.workspace-modes"] = opts.no_modes and function() error("no such module") end or function() return modes end
  package.loaded["default.hypr.workspace-modes"] = nil
  package.loaded["omadows"] = nil
  w.omadows = require("omadows")
  w.modes = modes
  return w
end

local function icons(w) local out = {} for _, b in ipairs(w.added) do out[#out + 1] = b.icon end return table.concat(out, ",") end
local function latest(w, path)
  for i = #w.configs, 1, -1 do
    local v = w.configs[i]
    for _, key in ipairs(path) do v = type(v) == "table" and v[key] or nil end
    if v ~= nil then return v end
  end
end

local w = world()
w.omadows.apply(tokens)
expect("look: 8px corners", latest(w, { "decoration", "rounding" }) == 8)
expect("look: 1px accent border", latest(w, { "general", "border_size" }) == 1 and latest(w, { "general", "col", "active_border" }) == "f")
w.modes.apply()
expect("normal: Omarchy's buttons set aside, ours on, close first (the window's edge)", icons(w) == "×,□,−")
expect("normal: add_button restored", hl.plugin.hyprbars.add_button == w.original_add)
expect("normal: shapes for the plugin", w.added[1].shape == "close" and w.added[2].shape == "maximize" and w.added[3].shape == "minimize")
expect("normal: buttons have no face of their own", w.added[1].bg_color == "rgba(00000000)")
expect("normal: buttons on the right", latest(w, { "plugin", "hyprbars", "bar_buttons_alignment" }) == "right")
expect("normal: only options this plugin build knows", latest(w, { "plugin", "hyprbars", "icon_on_hover" }) == nil and latest(w, { "plugin", "hyprbars", "bar_height" }) == 32)
local font_world = world({ known = { ["plugin.hyprbars.bar_text_font"] = true } })
font_world.omadows.apply(tokens)
font_world.modes.apply()
local font = latest(font_world, { "plugin", "hyprbars", "bar_text_font" })
expect("normal: a Selawik, Inter fallback chain, no Segoe", font and font:find("^Selawik, Inter") and not font:lower():find("segoe"))
expect("blur: values set again after Omarchy's apply, `enabled` left alone", w.configs[#w.configs].decoration.blur.size == 6 and w.configs[#w.configs].decoration.blur.enabled == nil and w.configs[#w.configs].decoration.blur.brightness == 0.9)

w = world({ omarchy_raises = true })
w.omadows.apply(tokens)
local ok, err = pcall(w.modes.apply)
expect("raise: error rethrown", not ok and err == "omarchy broke")
expect("raise: add_button restored, none of ours added", hl.plugin.hyprbars.add_button == w.original_add and #w.added == 0)

w = world({ ours_fails = true })
w.omadows.apply(tokens)
expect("ours fail: no error", pcall(w.modes.apply))
expect("ours fail: Omarchy's buttons replayed", icons(w) == "omarchy-1,omarchy-2")

w = world({ no_plugin = true })
w.omadows.apply(tokens)
expect("no plugin: stock path, no error", pcall(w.modes.apply) and w.apply_calls == 1)
expect("renamed apply: no error", pcall(world({ no_apply = true }).omadows.apply, tokens))
expect("missing module: no error", pcall(world({ no_modes = true }).omadows.apply, tokens))

-- ---------------------------------------------------------------- the cursor theme (install.sh --appearance)
local state_home = assert(os.getenv("XDG_STATE_HOME"), "XDG_STATE_HOME must be a scratch folder")
assert(state_home:find("tmp", 1, true), "refusing to run against " .. state_home)
local cursor_file = state_home .. "/omadows/appearance/cursor"
local function set_cursor_file(text)
  os.execute("rm -rf '" .. state_home .. "/omadows' && mkdir -p '" .. state_home .. "/omadows/appearance'")
  if text then local f = assert(io.open(cursor_file, "w")); f:write(text); f:close() end
end
local function cursor_envs(w_opts)
  local envs = {}
  local cw = world(w_opts)
  hl.env = function(name, value) envs[#envs + 1] = name .. "=" .. value end
  cw.omadows.apply(tokens)
  return envs
end
set_cursor_file(nil)
expect("cursor: no file, no environment", #cursor_envs() == 0)
set_cursor_file("Omadows-Cursors\n")
local envs = cursor_envs()
expect("cursor: the recorded theme goes into XCURSOR_THEME", #envs == 1 and envs[1] == "XCURSOR_THEME=Omadows-Cursors")
set_cursor_file("evil; rm -rf ~\n")
expect("cursor: a name that is not a plain theme name is ignored", #cursor_envs() == 0)
set_cursor_file("Omadows-Cursors\n")
expect("cursor: an hl without env is no error", pcall(world().omadows.apply, tokens))
os.execute("rm -rf '" .. state_home .. "/omadows'")

-- ---------------------------------------------------------------- the keys
local function keys_world(opts)
  opts = opts or {}
  local k = { binds = {}, unbinds = {}, dispatched = {}, exec = {} }
  local active = opts.window
  _G.hl = {
    plugin = opts.bars and { hyprbars = {} } or nil,
    unbind = function(keys) k.unbinds[#k.unbinds + 1] = keys; k.binds[keys] = nil end,
    bind = function(keys, dispatcher) k.binds[keys] = dispatcher end,
    get_active_window = function() return active end,
    dispatch = function(d) k.dispatched[#k.dispatched + 1] = d end,
    exec_cmd = function(c) k.exec[#k.exec + 1] = c end,
    dsp = {
      close = function() return { dsp = "close" } end,
      focus = function(a) return { dsp = "focus", direction = a.direction } end,
      window = {
        close = function() return { dsp = "wclose" } end,
        fullscreen = function(a) return { dsp = "fullscreen", mode = a.mode, action = a.action } end,
        resize = function(a) return { dsp = "resize", x = a.x, y = a.y } end,
        move = function(a) return { dsp = "move", x = a.x, y = a.y } end,
      },
    },
  }
  _G.o = { bind = function(keys, description, dispatcher, options)
    k.binds[keys] = { description = description, dispatcher = dispatcher, options = options }
    if type(dispatcher) == "function" then k.binds[keys].fn = dispatcher end
  end }
  package.loaded["omadows_keys"] = nil
  k.keys = require("omadows_keys")
  return k
end
local function run(k) k.keys.apply() end
local function disp(k, keys) local b = k.binds[keys]; return b and b.dispatcher end

remove("omadows"); remove("hypr"); remove("omarchy")
local k = keys_world()
run(k)
expect("keys: Super+E is files", disp(k, "SUPER + E").omarchy == "files")
expect("keys: Super+L locks", disp(k, "SUPER + L") == "omarchy-system-lock")
expect("keys: Super+I is the settings menu", disp(k, "SUPER + I").menu == "setup")
expect("keys: Super+V is clipboard history", disp(k, "SUPER + V").panel == "omarchy.clipboard")
expect("keys: Super+Shift+S is a region screenshot", disp(k, "SUPER + SHIFT + S") == "omarchy-capture-screenshot region")
expect("keys: Ctrl+Shift+Esc is btop", disp(k, "CTRL + SHIFT + ESCAPE").tui == "btop")
expect("keys: Alt+F4 closes", disp(k, "ALT + F4") ~= nil)
expect("keys: displaced layout cycle kept on Super+Shift+L", disp(k, "SUPER + SHIFT + L") == "omarchy-hyprland-workspace-layout-toggle")
expect("keys: displaced input language kept on Super+Alt+I", disp(k, "SUPER + ALT + I") == "omarchy-input-method cycle")
expect("keys: no StartBar, Super+D left to Omarchy", disp(k, "SUPER + D") == nil and disp(k, "SUPER + ALT + D") == nil)
expect("keys: no StartBar, no Super tap", disp(k, "SUPER + Super_L") == nil and disp(k, "SUPER + Super_R") == nil)
local unbound = {}
for _, u in ipairs(k.unbinds) do unbound[u] = true end
for _, chord in ipairs({ "SUPER + E", "SUPER + L", "SUPER + I", "SUPER + V", "SUPER + SHIFT + S", "ALT + F4", "SUPER + LEFT", "SUPER + DOWN" }) do
  expect("keys: Omarchy's default on " .. chord .. " unbound first", unbound[chord])
end

-- StartBar installed: Super+D is its show desktop, agent dialogue moves
write("omarchy/plugins/io.github.bmaltais.startbar/manifest.json", "{}")
k = keys_world(); run(k)
expect("keys: Super+D is StartBar's show desktop", disp(k, "SUPER + D") == "omarchy-shell io.github.bmaltais.startbar showDesktop")
expect("keys: agent dialogue moved to Super+Alt+D", disp(k, "SUPER + ALT + D") == "omarchy-voice toggle")
for _, key in ipairs({ "SUPER + Super_L", "SUPER + Super_R" }) do
  local tap = k.binds[key]
  expect("keys: " .. key .. " opens the Start menu", tap and tap.dispatcher == "omarchy-shell io.github.bmaltais.startbar startMenu")
  expect("keys: " .. key .. " is a release bind that is transparent and does not consume", tap and tap.options.release == true
    and tap.options.transparent == true and tap.options.non_consuming == true and tap.options.ignore_mods == nil)
end

-- a key the user binds in bindings.lua is theirs, and what it displaced is not moved either
write("hypr/bindings.lua", 'o.bind("super + d", "Show desktop", "x")\n-- o.bind("SUPER+L", ...)\n')
k = keys_world(); run(k)
expect("keys: the user's Super+D is left alone", disp(k, "SUPER + D") == nil and disp(k, "SUPER + ALT + D") == nil)
expect("keys: the Super tap is still there (the user's file does not name it)", disp(k, "SUPER + Super_L") ~= nil)
expect("keys: ... and nothing is unbound for it", not (function() for _, u in ipairs(k.unbinds) do if u == "SUPER + D" then return true end end end)())
expect("keys: a commented-out chord still counts as the user's (cheap rule)", disp(k, "SUPER + L") == nil)
expect("keys: the rest still apply", disp(k, "SUPER + E") ~= nil)

-- the user's own Super tap is theirs
write("hypr/bindings.lua", 'o.bind("SUPER + Super_L", "Menu", "x")\n')
k = keys_world(); run(k)
expect("keys: the user's Super_L bind is left alone, Super_R still ours", disp(k, "SUPER + Super_L") == nil and disp(k, "SUPER + Super_R") ~= nil)
write("hypr/bindings.lua", 'o.bind("SUPER + D", "Show desktop", "x")\n')

-- the opt-out file
write("omadows/no-keys", "")
k = keys_world(); run(k)
expect("keys: no-keys file: nothing bound or unbound", next(k.binds) == nil and #k.unbinds == 0)
remove("omadows"); remove("hypr")

-- the arrows
local monitor = { width = 2560, height = 1440, scale = 1, x = 0, y = 0, reserved = { top = 40, left = 0, right = 0, bottom = 0 } }
local function arrow(k, key) k.binds["SUPER + " .. key].fn() end
k = keys_world({ bars = true, window = { floating = true, fullscreen = 0, monitor = monitor } }); run(k)
arrow(k, "LEFT")
expect("arrows: floating Left resizes to half the usable width, under the titlebar", k.dispatched[1].dsp == "resize" and k.dispatched[1].x == 1268 and k.dispatched[1].y == 1400 - 16 - 30)
expect("arrows: ... and moves to the left edge", k.dispatched[2].dsp == "move" and k.dispatched[2].x == 8 and k.dispatched[2].y == 40 + 8 + 30)
k.dispatched = {}
arrow(k, "RIGHT")
expect("arrows: Right moves to the right half", k.dispatched[2].x == 8 + 1268 + 8 and k.dispatched[1].x == 1268)
k.dispatched = {}
arrow(k, "UP")
expect("arrows: Up maximizes", k.dispatched[1].dsp == "fullscreen" and k.dispatched[1].mode == "maximized" and k.dispatched[1].action == "set")
arrow(k, "DOWN")
expect("arrows: Down minimizes a window that is not maximized", k.exec[1] == "omarchy-hyprland-window-minimize")
_G.hl.get_active_window = function() return { floating = true, fullscreen = 1, monitor = monitor } end
k.dispatched = {}
arrow(k, "DOWN")
expect("arrows: Down restores a maximized window", k.dispatched[1].action == "unset" and #k.exec == 1)
_G.hl.get_active_window = function() return { floating = false, fullscreen = 0, monitor = monitor } end
k.dispatched = {}
arrow(k, "LEFT")
expect("arrows: a tiled window keeps Omarchy's focus move", k.dispatched[1].dsp == "focus" and k.dispatched[1].direction == "l")
_G.hl.get_active_window = function() return nil end
k.dispatched = {}
expect("arrows: no window is no error", pcall(k.binds["SUPER + UP"].fn))

print(failures == 0 and "lua tests: ok" or ("lua tests: " .. failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
