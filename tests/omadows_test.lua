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
  local k = { layer_rules = {}, binds = {}, raw = {}, timers = {}, unbinds = {}, dispatched = {}, exec = {}, subs = {} }
  k.active = opts.window
  _G.hl = {
    plugin = opts.bars and { hyprbars = {} } or nil,
    unbind = function(keys) k.unbinds[#k.unbinds + 1] = keys; k.binds[keys] = nil end,
    bind = function(keys, dispatcher, options)
      local handle = { enabled = true, expired = false }
      function handle:set_enabled(on)
        if self.expired then error("dereferenced an expired handle") end
        self.enabled = on
      end
      setmetatable(handle, { __tostring = function(self) return self.expired and "HL.Keybind(expired)" or "HL.Keybind(0x1)" end })
      k.raw[keys] = { dispatcher = dispatcher, options = options, handle = handle }
      return handle
    end,
    on = function(event, fn)
      local sub = { event = event, fn = fn, active = true }
      function sub:remove() self.active = false end
      k.subs[#k.subs + 1] = sub
      return sub
    end,
    layer_rule = function(spec) k.layer_rules[#k.layer_rules + 1] = spec end,
    timer = function(fn, options) k.timers[#k.timers + 1] = { fn = fn, options = options } end,
    get_active_window = function() return k.active end,
    dispatch = function(d) k.dispatched[#k.dispatched + 1] = d end,
    exec_cmd = function(c) k.exec[#k.exec + 1] = c end,
    dsp = {
      close = function() return { dsp = "close" } end,
      focus = function(a) return { dsp = "focus", direction = a.direction, workspace = a.workspace } end,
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
  k.universal_paste = function() end -- Omarchy's own (default/hypr/bindings/clipboard.lua)
  if not opts.no_universal_paste then _G.o.universal_paste = k.universal_paste end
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
expect("keys: universal paste moved to Super+Alt+V, as Omarchy had it",
  disp(k, "SUPER + ALT + V") == k.universal_paste and k.binds["SUPER + ALT + V"].description == "Universal paste")
expect("keys: the maps web app moved to Super+Alt+Shift+S, as Omarchy had it", disp(k, "SUPER + ALT + SHIFT + S").webapp == "https://maps.google.com/"
  and disp(k, "SUPER + ALT + SHIFT + S").focus == true and k.binds["SUPER + ALT + SHIFT + S"].description == "Google Maps")
expect("keys: no StartBar, Super+D left to Omarchy", disp(k, "SUPER + D") == nil and disp(k, "SUPER + ALT + D") == nil)
expect("keys: no StartBar, no Super tap", disp(k, "SUPER + Super_L") == nil and disp(k, "SUPER + Super_R") == nil)
expect("super tap: no StartBar, no key listener", #k.subs == 0)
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
  k.exec = {}; if tap and tap.fn then tap.fn() end
  expect("keys: " .. key .. " opens the Start menu", k.exec[1] == "omarchy-shell io.github.bmaltais.startbar startMenu")
  expect("keys: " .. key .. " is a release bind that is transparent and does not consume", tap and tap.options.release == true
    and tap.options.transparent == true and tap.options.non_consuming == true and tap.options.ignore_mods == nil)
end

-- The Super tap watches the raw key events (XKB codes: Super_L 133, Super_R 134, evdev + 8) so a chord that
-- opens a keyboard-grabbing UI does not count as a tap.
do
  local SUPER_L, SUPER_R, V, I, E, L, ENTER = 133, 134, 55, 31, 26, 46, 36
  local now = 1000
  k.keys.clock = function() return now end
  local function sub(world) for i = #world.subs, 1, -1 do if world.subs[i].active then return world.subs[i] end end end
  local function key(code, state) sub(k).fn(code, 0, state) end
  local function down(code) key(code, 1) end
  local function up(code) key(code, 0) end
  local function release(which) k.binds["SUPER + " .. which].fn() end -- the Super_L / Super_R release bind
  local function opened() local n = #k.exec; k.exec = {}; return n end
  local function tap_opens(what, steps, which)
    k.exec = {}; steps(); release(which or "Super_L")
    return opened() == 1, what
  end
  local function check(what, opens, steps, which)
    local got = tap_opens(what, steps, which)
    expect("super tap: " .. what .. (opens and " opens Start" or " does not open Start"), got == opens)
  end

  expect("super tap: one listener on input.keyboard.key for both Super keys",
    #k.subs == 1 and k.subs[1].event == "input.keyboard.key")
  expect("super tap: the bind is a function that runs StartBar's Start menu",
    type(k.binds["SUPER + Super_L"].dispatcher) == "function" and k.binds["SUPER + Super_L"].fn == k.binds["SUPER + Super_R"].fn)
  k.exec = {}; release("Super_L")
  expect("super tap: the release runs the Start menu command", k.exec[1] == "omarchy-shell io.github.bmaltais.startbar startMenu")

  check("a bare tap", true, function() down(SUPER_L); up(SUPER_L) end)
  check("a bare tap of Super_R", true, function() down(SUPER_R); up(SUPER_R) end, "Super_R")
  check("a tap with the pointer moved (no key event)", true, function() down(SUPER_L); now = now + 2; up(SUPER_L) end)
  check("a tap with the Super key repeating", true, function() down(SUPER_L); key(SUPER_L, 2); key(SUPER_L, 2); up(SUPER_L) end)
  check("Super+V, then the picker's Enter after Super is released", false,
    function() down(SUPER_L); down(V); up(V); up(SUPER_L) end)
  check("Super+V with the V release never seen (the picker took it)", false,
    function() down(SUPER_L); down(V); up(SUPER_L) end)
  check("Super+V, Enter while Super is still held", false,
    function() down(SUPER_L); down(V); down(ENTER); up(ENTER); up(SUPER_L) end)
  for name, code in pairs({ I = I, E = E, L = L }) do
    check("Super+" .. name, false, function() down(SUPER_L); down(code); up(code); up(SUPER_L) end)
  end
  check("a chord with the other key released first", false, function() down(SUPER_R); down(E); up(E); up(SUPER_R) end, "Super_R")
  check("a chord with Super released first", false, function() down(SUPER_L); down(E); up(SUPER_L); up(E) end)
  check("Super_L and Super_R together", false, function() down(SUPER_L); down(SUPER_R); up(SUPER_R); up(SUPER_L) end)
  check("a tap right after a chord", true, function()
    down(SUPER_L); down(E); up(E); up(SUPER_L) -- Hyprland skipped the release bind: the bind never ran
    down(SUPER_L); up(SUPER_L)
  end)
  check("keys typed with no Super down do not count", true, function() down(E); up(E); down(SUPER_L); up(SUPER_L) end)
  check("a key typed after a tap does not poison the next one", true, function()
    down(SUPER_L); up(SUPER_L); release("Super_L"); k.exec = {}; down(E); up(E); down(SUPER_L); up(SUPER_L)
  end)
  -- a stuck hold: the chord's release was never seen and the press of the next Super was missed
  k.exec = {}
  down(SUPER_L); down(V) -- then the lock screen / a grabbing app: nothing more is seen
  now = now + 60
  release("Super_L")
  expect("super tap: a stale chord does not swallow a later tap", opened() == 1)
  down(SUPER_L); down(V); up(V); up(SUPER_L); now = now + 60
  down(E); up(E) -- a lost Super release must not make a plain key look like a chord forever
  down(SUPER_L); up(SUPER_L); release("Super_L")
  expect("super tap: a stuck Super is dropped after a quiet spell", opened() == 1)

  -- a reload: the old subscription goes, state starts clean
  down(SUPER_L); down(V)
  local before = sub(k)
  k.keys.apply()
  expect("super tap: reload removes the old subscription and adds one", not before.active and sub(k) and sub(k) ~= before)
  expect("super tap: reload does not stack listeners", (function() local n = 0 for _, s in ipairs(k.subs) do if s.active then n = n + 1 end end return n end)() == 1)
  k.exec = {}; release("Super_L")
  expect("super tap: reload forgets a hold in progress", opened() == 1)

  -- The mouse: Omarchy's Super+mouse binds get a twin that only marks the hold as a chord.
  local POINTER = { "mouse:272", "mouse:273", "mouse_down", "mouse_up" }
  local function pointer(which) k.raw["SUPER + " .. which].dispatcher() end
  local twins_ok = true
  for _, which in ipairs(POINTER) do
    local twin = k.raw["SUPER + " .. which]
    twins_ok = twins_ok and twin ~= nil and twin.options.transparent == true and twin.options.non_consuming == true
      and twin.options.release == nil and type(twin.dispatcher) == "function" and twin.options.description == nil
      and k.binds["SUPER + " .. which] == nil
    for _, u in ipairs(k.unbinds) do twins_ok = twins_ok and u ~= "SUPER + " .. which end
  end
  expect("super tap: a transparent, non-consuming, undescribed twin on each Super+mouse chord, none unbound", twins_ok)
  local n_mouse = 0
  for keys in pairs(k.raw) do if keys:find("mouse", 1, true) then n_mouse = n_mouse + 1 end end
  expect("super tap: only those four mouse binds", n_mouse == 4)
  check("Super+drag (the mouse bind fired)", false, function() down(SUPER_L); pointer("mouse:272"); up(SUPER_L) end)
  check("Super+right-drag, resizing", false, function() down(SUPER_R); pointer("mouse:273"); up(SUPER_R) end, "Super_R")
  check("Super+wheel, scrolling workspaces", false, function() down(SUPER_L); pointer("mouse_down"); pointer("mouse_up"); up(SUPER_L) end)
  check("a drag that lasts longer than the stale time", false,
    function() down(SUPER_L); pointer("mouse:272"); now = now + 120; up(SUPER_L) end)
  check("a mouse bind with the press of Super not seen (a reload mid-hold)", false,
    function() k.keys.apply(); pointer("mouse:272"); up(SUPER_L) end)
  check("a tap right after a drag", true, function() down(SUPER_L); up(SUPER_L) end)
  check("a mouse bind before the Super press belongs to no hold", true, function()
    pointer("mouse:272"); release("Super_L"); k.exec = {}; down(SUPER_L); up(SUPER_L)
  end)

  -- The window: the same window at another place or size when Super is released.
  local function place(x, y, w, h) return { address = "0xa", at = { x = x, y = y }, size = { x = w, y = h } } end
  local window = place(100, 100, 800, 600)
  k.active = window
  check("no mouse bind, window moved (a drag the bind missed)", false,
    function() down(SUPER_L); window.at = { x = 300, y = 120 }; up(SUPER_L) end)
  check("no mouse bind, window resized", false,
    function() down(SUPER_L); window.size = { x = 900, y = 600 }; up(SUPER_L) end)
  check("no mouse bind, window moved and the hold is long", false,
    function() down(SUPER_R); window.at = { x = 5, y = 5 }; now = now + 120; up(SUPER_R) end, "Super_R")
  check("a tap with the window untouched", true, function() down(SUPER_L); up(SUPER_L) end)
  check("a tap with the pointer moved and the window untouched", true,
    function() down(SUPER_L); now = now + 2; up(SUPER_L) end)
  check("a tap after a drag does not inherit its snapshot", true, function()
    down(SUPER_L); window.at = { x = 1, y = 1 }; up(SUPER_L); release("Super_L"); k.exec = {}
    down(SUPER_L); up(SUPER_L)
  end)
  check("focus moved to another window during the hold", true, function()
    down(SUPER_L); k.active = place(0, 0, 50, 50); k.active.address = "0xb"; up(SUPER_L)
  end)
  k.active = window
  check("the window closed during the hold", true, function() down(SUPER_L); k.active = nil; up(SUPER_L) end)
  check("a window opened during the hold (none active at the press)", true,
    function() k.active = nil; down(SUPER_L); k.active = window; up(SUPER_L) end)
  k.active = window
  check("a window the API describes as numbers is no backstop and no error", true, function()
    k.active = { address = "0xa", at = 3, size = 4 }; down(SUPER_L); k.active.at = 5; up(SUPER_L)
  end)
  k.active = window
  local broken = hl.get_active_window
  hl.get_active_window = function() error("no window") end
  check("a window lookup that raises is no backstop and no error", true, function() down(SUPER_L); up(SUPER_L) end)
  hl.get_active_window = broken
  down(SUPER_L); window.at = { x = 77, y = 77 }
  k.keys.apply()
  k.exec = {}; release("Super_L")
  expect("super tap: reload forgets the window noted at the press", opened() == 1)
  k.keys.clock = os.time
end

-- StartBar's own Super tap (startOnSuperTap in its shell.json entry, SuperTap.lua in the plugin): when on, omadows
-- binds neither Super key and listens to nothing; anything else keeps omadows' tap
local startbar_id = "io.github.bmaltais.startbar"
local function startbar_shell(entry_fields, extra)
  write("omarchy/shell.json", '{ "bar": { "layout": { "left": [ {"id": "' .. startbar_id .. '", "startOnSuperTap": false} ] } },\n'
    .. '  "plugins": [ {"id": "x", "note": "a \\"quoted\\" \\u00e9 [ ] { }", "n": -1.5e3}, '
    .. '{"id": "' .. startbar_id .. '"' .. entry_fields .. '} ' .. (extra or "") .. '] }')
end
local function chord_unbound_in(kk, part) for _, u in ipairs(kk.unbinds) do if u:find(part, 1, true) then return true end end return false end
local function tap_state(label, want_tap)
  local kk = keys_world(); run(kk)
  local has = disp(kk, "SUPER + Super_L") ~= nil and disp(kk, "SUPER + Super_R") ~= nil
  local none = disp(kk, "SUPER + Super_L") == nil and disp(kk, "SUPER + Super_R") == nil
  expect("startbar tap: " .. label, want_tap and has and #kk.subs == 1 and next(kk.raw) ~= nil
    or not want_tap and none and #kk.subs == 0 and next(kk.raw) == nil)
  local unbound_super = chord_unbound_in(kk, "Super_")
  expect("startbar tap: " .. label .. ": Super keys " .. (want_tap and "taken from Omarchy" or "left alone"), unbound_super == want_tap)
  expect("startbar tap: " .. label .. ": Super+D is still StartBar's", disp(kk, "SUPER + D") ~= nil)
  return kk
end
local supertap_lua = "omarchy/plugins/" .. startbar_id .. "/SuperTap.lua"
write(supertap_lua, "")
startbar_shell(', "startOnSuperTap": true')
tap_state("setting true: no Super binds, no listener, no mouse twins", false)
startbar_shell(', "startOnSuperTap": true', ', {"id": "y", "startOnSuperTap": false}')
tap_state("setting true, with entries after it", false)
startbar_shell(', "startOnSuperTap" : true, "z": 1')
tap_state("setting true, other spacing and keys", false)
write("omarchy/shell.json", '{"plugins":[{"id":"' .. startbar_id .. '","startOnSuperTap":true}]}')
tap_state("setting true, minified", false)
startbar_shell(', "startOnSuperTap": false')
tap_state("setting false: omadows' tap", true)
startbar_shell("")
tap_state("setting absent: omadows' tap", true)
startbar_shell(', "startOnSuperTap": "true"')
tap_state("setting a string: omadows' tap", true)
startbar_shell(', "startOnSuperTap": 1')
tap_state("setting a number: omadows' tap", true)
write("omarchy/shell.json", '{ "bar": {"layout": {"left": [ {"id": "' .. startbar_id .. '", "startOnSuperTap": true} ] } }, "plugins": [] }')
tap_state("true only in the bar layout, not the plugins list: omadows' tap", true)
write("omarchy/shell.json", '{ "plugins": [ {"id": "other", "startOnSuperTap": true} ] }')
tap_state("true on another plugin's entry: omadows' tap", true)
write("omarchy/shell.json", '{ "plugins": [ {"id": "' .. startbar_id .. '", "startOnSuperTap": true} ')
tap_state("truncated shell.json: omadows' tap", true)
write("omarchy/shell.json", 'not json {"id": "' .. startbar_id .. '", "startOnSuperTap": true}')
tap_state("shell.json not JSON: omadows' tap", true)
write("omarchy/shell.json", '{"plugins":[{"id":"' .. startbar_id .. '","startOnSuperTap":true}]} trailing')
tap_state("shell.json with trailing text: omadows' tap", true)
write("omarchy/shell.json", "")
tap_state("empty shell.json: omadows' tap", true)
remove("omarchy/shell.json")
tap_state("no shell.json: omadows' tap", true)
startbar_shell(', "startOnSuperTap": true')
remove(supertap_lua)
tap_state("setting true but a StartBar without SuperTap.lua (2.0.2): omadows' tap", true)
write(supertap_lua, "")
write("hypr/bindings.lua", 'o.bind("SUPER + Super_L", "Menu", "x")\n')
tap_state("setting true and the user's own Super_L: no tap of ours either", false)
remove("hypr")
remove("omarchy/shell.json"); remove(supertap_lua)

-- a key the user binds in bindings.lua is theirs, and what it displaced is not moved either
write("hypr/bindings.lua", 'o.bind("super + d", "Show desktop", "x")\n-- o.bind("SUPER+L", ...)\n')
k = keys_world(); run(k)
expect("keys: the user's Super+D is left alone", disp(k, "SUPER + D") == nil and disp(k, "SUPER + ALT + D") == nil)
expect("keys: the Super tap is still there (the user's file does not name it)", disp(k, "SUPER + Super_L") ~= nil)
expect("keys: ... and nothing is unbound for it", not (function() for _, u in ipairs(k.unbinds) do if u == "SUPER + D" then return true end end end)())
expect("keys: a commented-out chord is not the user's", disp(k, "SUPER + L") == "omarchy-system-lock")
expect("keys: the rest still apply", disp(k, "SUPER + E") ~= nil)

-- the other two moved keys: the user's own bind on the original key, or on the new key, keeps them off
for _, case in ipairs({
  { "SUPER + V", "SUPER + ALT + V", 'o.bind("super+v", "Mine", "x")\n' },
  { "SUPER + SHIFT + S", "SUPER + ALT + SHIFT + S", 'o.bind("SUPER+SHIFT+S", "Mine", "x")\n' },
}) do
  write("hypr/bindings.lua", case[3])
  k = keys_world(); run(k)
  expect("keys: your own " .. case[1] .. " is left alone, and what it displaced is not moved to " .. case[2], disp(k, case[1]) == nil and disp(k, case[2]) == nil)
  write("hypr/bindings.lua", 'o.bind("' .. case[2] .. '", "Mine", "x")\n')
  k = keys_world(); run(k)
  expect("keys: your own " .. case[2] .. " stays yours, the original key is still taken", disp(k, case[2]) == nil and disp(k, case[1]) ~= nil)
  write("hypr/bindings.lua", '-- o.bind("' .. case[2] .. '", "Mine", "x")\n')
  k = keys_world(); run(k)
  expect("keys: a commented-out " .. case[2] .. " does not count", disp(k, case[2]) ~= nil)
end
write("omadows/no-keys", "")
write("hypr/bindings.lua", "")
k = keys_world(); run(k)
expect("keys: keys off, neither moved key is bound", disp(k, "SUPER + ALT + V") == nil and disp(k, "SUPER + ALT + SHIFT + S") == nil)
remove("omadows"); remove("hypr")
k = keys_world({ no_universal_paste = true }); run(k)
expect("keys: an Omarchy without universal paste has none to move; Super+V is still taken",
  disp(k, "SUPER + ALT + V") == nil and disp(k, "SUPER + V") ~= nil and disp(k, "SUPER + ALT + SHIFT + S") ~= nil)

-- comments are not binds: only code names a key (issue #2: a commented template line kept Omarchy's maps web app)
local function bound_with(text, keys)
  write("hypr/bindings.lua", text)
  local kk = keys_world(); run(kk)
  return disp(kk, keys) == nil
end
expect("comments: a commented-out bind is ignored", not bound_with('-- o.bind("SUPER + SHIFT + S", nil, "omarchy-capture-screenshot")\n', "SUPER + SHIFT + S"))
expect("comments: a real bind still wins", bound_with('o.bind("SUPER + SHIFT + S", "Mine", "x")\n', "SUPER + SHIFT + S"))
expect("comments: a real bind after a commented one still wins", bound_with('-- o.bind("SUPER + SHIFT + S", nil, "x")\no.bind("super+shift+s", "Mine", "x")\n', "SUPER + SHIFT + S"))
expect("comments: a trailing comment is cut, the bind before it kept", bound_with('o.bind("SUPER + SHIFT + S", "Mine", "x") -- my screenshot\n', "SUPER + SHIFT + S"))
expect("comments: a key named only in a trailing comment is ignored", not bound_with('o.bind("SUPER + E", "Mine", "x") -- was "SUPER + SHIFT + S"\n', "SUPER + SHIFT + S"))
expect("comments: '--' inside a string is text, the bind counts", bound_with('o.bind("SUPER + SHIFT + S", "a -- b", "x")\n', "SUPER + SHIFT + S"))
expect("comments: '--' in a string before the chord does not hide it", bound_with("local d = 'x -- y'; o.bind(\"SUPER + SHIFT + S\", d, \"x\")\n", "SUPER + SHIFT + S"))
expect("comments: a long comment is ignored", not bound_with('--[[ o.bind("SUPER + SHIFT + S", nil, "x")\n o.bind("SUPER + L", nil, "x") ]]\n', "SUPER + SHIFT + S"))
expect("comments: a levelled long comment is ignored", not bound_with('--[==[\no.bind("SUPER + SHIFT + S", nil, "x") ]] still\n]==]\n', "SUPER + SHIFT + S"))
expect("comments: code after a long comment counts", bound_with('--[[ note ]] o.bind("SUPER + SHIFT + S", "Mine", "x")\n', "SUPER + SHIFT + S"))
expect("comments: a long string holding '--[[' does not start a comment", bound_with('local t = [[ --[[ ]]\no.bind("SUPER + SHIFT + S", "Mine", "x")\n', "SUPER + SHIFT + S"))
expect("comments: an unclosed long comment ignores the rest", not bound_with('--[[ never closed\no.bind("SUPER + SHIFT + S", nil, "x")\n', "SUPER + SHIFT + S"))
expect("comments: an escaped quote does not end a string early", bound_with('local s = "a\\" -- b"; o.bind("SUPER + SHIFT + S", s, "x")\n', "SUPER + SHIFT + S"))
write("hypr/bindings.lua", '-- o.bind("SUPER + Super_L", "Menu", "x")\n')
k = keys_world(); run(k)
expect("comments: a commented-out Super_L leaves the Super tap ours", disp(k, "SUPER + Super_L") ~= nil)
remove("hypr")

-- the user's own Super tap is theirs
write("hypr/bindings.lua", 'o.bind("SUPER + Super_L", "Menu", "x")\n')
k = keys_world(); run(k)
expect("keys: the user's Super_L bind is left alone, Super_R still ours", disp(k, "SUPER + Super_L") == nil and disp(k, "SUPER + Super_R") ~= nil)
expect("super tap: Super_R still gets its listener", #k.subs == 1)
write("hypr/bindings.lua", 'o.bind("SUPER + Super_L", "Menu", "x")\no.bind("SUPER + Super_R", "Menu", "x")\n')
k = keys_world(); run(k)
expect("super tap: both Super keys the user's: no tap bind, no listener", disp(k, "SUPER + Super_R") == nil and #k.subs == 0)
write("hypr/bindings.lua", 'o.bind("SUPER + Super_L", "Menu", "x")\n')
write("hypr/bindings.lua", 'o.bind("SUPER + D", "Show desktop", "x")\n')

-- the opt-out file
write("omadows/no-keys", "")
k = keys_world(); run(k)
expect("keys: no-keys file: nothing bound or unbound", next(k.binds) == nil and #k.unbinds == 0)
expect("super tap: no-keys file: no key listener either", #k.subs == 0)
remove("omadows"); remove("hypr")

-- ---------------------------------------------------------------- Alt+Tab (the switcher plugin's keys)
local switcher_id = "io.github.bmaltais.omadows-switcher"
local function install_switcher(enabled)
  write("omarchy/plugins/" .. switcher_id .. "/manifest.json", "{}")
  write("omarchy/shell.json", enabled and ('{ "plugins": [ {"id": "x"}, { "id" : "' .. switcher_id .. '" } ] }') or '{ "plugins": [ {"id": "x"} ] }')
end
local function chord_unbound(k, chord) for _, u in ipairs(k.unbinds) do if u == chord then return true end end return false end

remove("omarchy"); remove("hypr"); remove("omadows")
k = keys_world(); run(k)
expect("switcher: not installed, Alt+Tab is Omarchy's", disp(k, "ALT + TAB") == nil and not chord_unbound(k, "ALT + TAB") and next(k.raw) == nil)
install_switcher(false)
k = keys_world(); run(k)
expect("switcher: installed but not enabled in shell.json, Alt+Tab is Omarchy's", disp(k, "ALT + TAB") == nil and next(k.raw) == nil)
remove("omarchy/plugins"); write("omarchy/shell.json", '{ "plugins": [ {"id": "' .. switcher_id .. '"} ] }')
k = keys_world(); run(k)
expect("switcher: enabled but not installed, Alt+Tab is Omarchy's", disp(k, "ALT + TAB") == nil and next(k.raw) == nil)

install_switcher(true)
k = keys_world(); run(k)
expect("switcher: Alt+Tab and Alt+Shift+Tab replace Omarchy's", disp(k, "ALT + TAB") ~= nil and disp(k, "ALT + SHIFT + TAB") ~= nil
  and chord_unbound(k, "ALT + TAB") and chord_unbound(k, "ALT + SHIFT + TAB"))
for _, key in ipairs({ "Alt_L", "Alt_R" }) do
  local release = k.raw["ALT + " .. key]
  expect("switcher: the release of " .. key .. " is a transparent, mod-blind, non-consuming release bind", release and release.options.release == true
    and release.options.transparent == true and release.options.ignore_mods == true and release.options.non_consuming == true)
end
expect("switcher: the card's layer is blurred (alpha above 0.3 only) and not animated", #k.layer_rules == 1
  and k.layer_rules[1].match.namespace == "^omadows-switcher$" and k.layer_rules[1].blur == true and k.layer_rules[1].ignore_alpha == 0.3
  and k.layer_rules[1].no_anim == true)
local steering_off = true
for _, mods in ipairs({ "ALT", "ALT + SHIFT" }) do
  for _, key in ipairs({ "LEFT", "RIGHT", "UP", "DOWN", "ESCAPE" }) do
    local b = k.raw[mods .. " + " .. key]
    if not b or b.handle.enabled then steering_off = false end
  end
end
expect("switcher: Escape and the arrows exist but are off until a session opens", steering_off)

-- The steering keys are switched a moment (a 1 ms timer) after the key that opened or ended the session.
local function flush() for _, t in ipairs(k.timers) do if t.options.timeout == 1 and not t.done then t.done = true; t.fn() end end end
local function steering_on() flush(); return k.raw["ALT + ESCAPE"].handle.enabled and k.raw["ALT + SHIFT + LEFT"].handle.enabled end
local function idle_timers() local out = {} for _, t in ipairs(k.timers) do if t.options.timeout == 15000 then out[#out + 1] = t end end return out end
local tab, back = disp(k, "ALT + TAB"), disp(k, "ALT + SHIFT + TAB")
local function last_sync() return k.exec[#k.exec] end
local function parts(cmd) local t = {} for w in cmd:gmatch("%S+") do t[#t + 1] = w end return t end
tab()
local m = parts(last_sync())
expect("switcher: Tab sends session 1 step to the plugin", m[1] == "omarchy-shell" and m[2] == "-q" and m[3] == switcher_id and m[4] == "sync"
  and tonumber(m[5]) > 0 and m[6] == "1" and m[7] == "1" and m[8] == "0" and m[9] == "0")
local session1 = tonumber(m[5])
expect("switcher: Escape and the arrows are on while the session is", steering_on())
expect("switcher: an idle timeout of 15 s was armed", #idle_timers() == 1 and idle_timers()[1].options.type == "oneshot")
tab(); back(); back(); back()
m = parts(last_sync())
expect("switcher: each key is a message with the net steps and a counter", m[5] == tostring(session1) and m[6] == "5" and m[7] == "-1" and m[9] == "0")
k.raw["ALT + RIGHT"].dispatcher()
k.raw["ALT + SHIFT + DOWN"].dispatcher()
m = parts(last_sync())
expect("switcher: arrows add left-right and up-down steps", m[6] == "7" and m[7] == "0" and m[8] == "1" and m[9] == "0")
local before = #k.exec
idle_timers()[1].fn() -- the first Tab's timer: the later keys re-armed, so this one is stale
expect("switcher: an old idle timer does nothing once a later key came", #k.exec == before and steering_on())
idle_timers()[#idle_timers()].fn() -- the latest
m = parts(last_sync())
expect("switcher: the idle timeout cancels (final 2) and switches the steering keys off", m[9] == "2" and not steering_on() and #k.exec == before + 1)
k.raw["ALT + Alt_L"].dispatcher()
expect("switcher: releasing Alt with no session open sends nothing", #k.exec == before + 1)
k.raw["ALT + ESCAPE"].dispatcher()
expect("switcher: Escape with no session open sends nothing", #k.exec == before + 1)

tab()
m = parts(last_sync())
expect("switcher: the next Alt+Tab is a new, bigger session counting from 1", tonumber(m[5]) > session1 and m[6] == "1")
k.raw["ALT + Alt_L"].dispatcher()
m = parts(last_sync())
expect("switcher: releasing Alt commits (final 1) and ends the steering", m[9] == "1" and m[6] == "2" and not steering_on())
tab()
k.raw["ALT + ESCAPE"].dispatcher()
m = parts(last_sync())
expect("switcher: Escape cancels (final 2)", m[9] == "2" and not steering_on())

-- The plugin ends a session itself (a click on a tile): `hyprctl dispatch 'o.omadows_switcher_end(SESSION)'`
local function plugin_ends(session) return _G.o.omadows_switcher_end(session)() end
tab()
m = parts(last_sync())
local session4, sent = tonumber(m[5]), #k.exec
expect("switcher end: the steering keys are on in the session", steering_on())
expect("switcher end: Omarchy's dispatch form returns a function to run", type(_G.o.omadows_switcher_end(session4)) == "function")
plugin_ends(session4)
expect("switcher end: the plugin ending the session drops the steering keys", not steering_on())
expect("switcher end: ... and nothing is sent back to the plugin", #k.exec == sent)
plugin_ends(session4)
expect("switcher end: a second end message changes nothing", not steering_on() and #k.exec == sent)
k.raw["ALT + Alt_L"].dispatcher()
k.raw["ALT + Alt_R"].dispatcher()
expect("switcher end: letting go of Alt afterwards is harmless and sends nothing", not steering_on() and #k.exec == sent)
k.raw["ALT + ESCAPE"].dispatcher()
expect("switcher end: ... as is Escape", #k.exec == sent)
idle_timers()[#idle_timers()].fn()
expect("switcher end: ... and the idle timeout of the ended session", #k.exec == sent and not steering_on())
tab()
m = parts(last_sync())
local session5 = tonumber(m[5])
expect("switcher end: a new session after an early end works, with a bigger id counting from 1", session5 > session4 and m[6] == "1" and steering_on())
plugin_ends(session4)
expect("switcher end: a late end message for the old session is ignored", steering_on())
plugin_ends(session5 + 1)
expect("switcher end: so is one for a session that never opened", steering_on())
k.raw["ALT + RIGHT"].dispatcher()
m = parts(last_sync())
expect("switcher end: the new session's keys still reach the plugin", m[5] == tostring(session5) and m[7] == "2")
plugin_ends(session5)
expect("switcher end: the end message for the open session drops the steering keys", not steering_on())
tab()
for _, bind in pairs(k.raw) do bind.handle.expired = true end -- another bind on a chord removed ours
expect("switcher end: ... an expired handle is never touched by it", pcall(plugin_ends, tonumber(parts(last_sync())[5])))
expect("switcher: an expired handle is never touched (Hyprland would crash)", pcall(k.raw["ALT + Alt_R"].dispatcher))
local fresh = keys_world(); run(fresh)
for _, bind in pairs(fresh.raw) do bind.handle.expired = true end
expect("switcher: ... nor at start, nor when ending", pcall(disp(fresh, "ALT + TAB")) and pcall(fresh.raw["ALT + Alt_L"].dispatcher))

write("hypr/bindings.lua", 'o.bind("ALT + TAB", "My own", "x")\n')
k = keys_world(); run(k)
expect("switcher: Alt+Tab in your own bindings.lua leaves the whole switcher out", disp(k, "ALT + TAB") == nil and disp(k, "ALT + SHIFT + TAB") == nil
  and next(k.raw) == nil and not chord_unbound(k, "ALT + SHIFT + TAB"))
write("hypr/bindings.lua", 'o.bind("alt+shift+tab", "My own", "x")\n')
k = keys_world(); run(k)
expect("switcher: so does Alt+Shift+Tab", next(k.raw) == nil and not chord_unbound(k, "ALT + TAB"))
write("hypr/bindings.lua", '-- o.bind("ALT + TAB", "My own", "x")\n')
k = keys_world(); run(k)
expect("switcher: a commented-out Alt+Tab does not leave it out", disp(k, "ALT + TAB") ~= nil)
remove("hypr")
write("omadows/no-keys", "")
k = keys_world(); run(k)
expect("switcher: the no-keys file turns it off with the other keys", next(k.raw) == nil and next(k.binds) == nil)
remove("omadows"); remove("omarchy")

-- ---------------------------------------------------------------- Win+Tab (the omaview plugin's key)
local view_id = "io.github.bmaltais.omaview"
local function install_view(enabled)
  write("omarchy/plugins/" .. view_id .. "/manifest.json", "{}")
  write("omarchy/shell.json", enabled and ('{ "plugins": [ {"id": "x"}, { "id" : "' .. view_id .. '" } ] }') or '{ "plugins": [ {"id": "x"} ] }')
end
local function view_untouched(k) return disp(k, "SUPER + TAB") == nil and not chord_unbound(k, "SUPER + TAB") and disp(k, "SUPER + CTRL + RIGHT") == nil and disp(k, "SUPER + CTRL + LEFT") == nil end

remove("omarchy"); remove("hypr"); remove("omadows")
k = keys_world(); run(k)
expect("taskview: not installed, Super+Tab is Omarchy's", view_untouched(k))
install_view(false)
k = keys_world(); run(k)
expect("taskview: installed but not enabled in shell.json, Super+Tab is Omarchy's", view_untouched(k))
remove("omarchy/plugins"); write("omarchy/shell.json", '{ "plugins": [ {"id": "' .. view_id .. '"} ] }')
k = keys_world(); run(k)
expect("taskview: enabled but not installed, Super+Tab is Omarchy's", view_untouched(k))

install_view(true)
k = keys_world(); run(k)
expect("taskview: Super+Tab toggles the plugin's panel and takes the key from Omarchy",
  type(disp(k, "SUPER + TAB")) == "table" and disp(k, "SUPER + TAB").panel == view_id and chord_unbound(k, "SUPER + TAB"))
expect("taskview: Omarchy's next workspace is on Super+Ctrl+Right", disp(k, "SUPER + CTRL + RIGHT").dsp == "focus" and disp(k, "SUPER + CTRL + RIGHT").workspace == "m+1")
expect("taskview: Omarchy's previous workspace is on Super+Ctrl+Left", disp(k, "SUPER + CTRL + LEFT").dsp == "focus" and disp(k, "SUPER + CTRL + LEFT").workspace == "m-1")
expect("taskview: Super+Shift+Tab, Super+Ctrl+Tab and Alt+Tab stay as they are", not chord_unbound(k, "SUPER + SHIFT + TAB")
  and not chord_unbound(k, "SUPER + CTRL + TAB") and disp(k, "ALT + TAB") == nil and not chord_unbound(k, "ALT + TAB"))

write("hypr/bindings.lua", 'o.bind("super+tab", "My own", "x")\n')
k = keys_world(); run(k)
expect("taskview: Super+Tab in your own bindings.lua wins: nothing taken, nothing moved", view_untouched(k))
write("hypr/bindings.lua", 'o.bind("SUPER + CTRL + LEFT", "My own", "x")\n')
k = keys_world(); run(k)
expect("taskview: your own Super+Ctrl+Left stays yours; the other moved key and Super+Tab are still taken",
  disp(k, "SUPER + TAB") ~= nil and disp(k, "SUPER + CTRL + LEFT") == nil and disp(k, "SUPER + CTRL + RIGHT") ~= nil)
write("hypr/bindings.lua", '-- o.bind("SUPER + TAB", "My own", "x")\n')
k = keys_world(); run(k)
expect("taskview: a commented-out Super+Tab does not count", disp(k, "SUPER + TAB") ~= nil)
remove("hypr")
write("omadows/no-keys", "")
k = keys_world(); run(k)
expect("taskview: the no-keys file turns it off with the other keys", next(k.binds) == nil)
remove("omadows"); remove("omarchy")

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
