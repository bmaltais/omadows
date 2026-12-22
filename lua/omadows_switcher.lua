-- Omadows Alt+Tab keys, the Hyprland half of the switcher plugin (plugin-switcher/). Loaded by omadows_keys.lua, and only
-- when that plugin is installed and enabled.
--
-- Hyprland, not the plugin, sees the keys. Alt+Tab opens a session here; each Tab, arrow, Escape and the release of Alt
-- sends the plugin one message with the whole state of the session (omarchy-shell ... sync SESSION N H V FINAL; see
-- plugin-switcher/SwitcherModel.js). The plugin's card never takes the keyboard, so a bug or a hang there cannot leave the
-- keyboard grabbed. The arrow and Escape keys are bound only while a session is open, and the idle timeout below ends a
-- session that nobody finishes (and drops those keys) even if the plugin is dead.
--
-- The other way round, the plugin tells Lua when it ends a session on its own (a click on a tile or beside the card): it
-- dispatches `o.omadows_switcher_end(SESSION)`, which drops the steering keys at once. That message may be lost or late,
-- so it only ever hastens what Alt's release and the idle timeout would do anyway.

local M = {}

M.ID = "io.github.bmaltais.omadows-switcher"
M.IDLE_MS = 15000 -- a session with no key for this long is called off

-- The keys that steer an open session, with Alt held and with Alt+Shift held (so Shift can stay down after Shift+Tab).
local STEERING = {
  LEFT = { h = -1 }, RIGHT = { h = 1 }, UP = { v = -1 }, DOWN = { v = 1 }, ESCAPE = { cancel = true },
}

-- A new session: bigger than every earlier one, also across config reloads (the plugin drops smaller ones).
local function session_id(counter)
  return (os.time() % 1000000) * 1000 + (counter % 1000)
end

-- Hyprland's unbind() removes every bind on a chord, and any method of the handle of one that was removed dereferences
-- a dead pointer (Omarchy's own region-selection keys are guarded the same way), so a handle is checked before it is used.
local function alive(handle)
  return handle ~= nil and tostring(handle) ~= "HL.Keybind(expired)"
end

-- Makes the actions the keys run: `tab(direction)`, `release()` and `cancel()`, and `ended(session)` for the plugin. `exec` runs a shell command. The steering
-- keys are bound here once, off, and switched on only while a session is open: nothing is bound or unbound mid-session.
function M.new(exec)
  local s = { active = false, session = 0, n = 0, h = 0, v = 0, counter = 0, generation = 0 }
  local steering = {}

  local function send(final)
    s.n = s.n + 1
    exec(string.format("omarchy-shell -q %s sync %d %d %d %d %d", M.ID, s.session, s.n, s.h, s.v, final))
  end

  -- Switches the steering keys to match the session, a moment after the key that caused it has returned: Escape ends the
  -- session from inside its own bind, and Omarchy's own code does not touch a bind from within a callback either.
  local function steer()
    hl.timer(function()
      for _, handle in ipairs(steering) do
        if alive(handle) then handle:set_enabled(s.active) end
      end
    end, { timeout = 1, type = "oneshot" })
  end

  -- 1: Alt let go, take the selection. 2: call it off.
  local function finish(final)
    if not s.active then return end
    s.active = false
    s.generation = s.generation + 1
    steer()
    send(final)
  end

  local function arm()
    s.generation = s.generation + 1
    local mine = s.generation
    hl.timer(function()
      if s.active and s.generation == mine then finish(2) end
    end, { timeout = M.IDLE_MS, type = "oneshot" })
  end

  local function step(dh, dv)
    s.h, s.v = s.h + dh, s.v + dv
    arm()
    send(0)
  end

  for _, mods in ipairs({ "ALT", "ALT + SHIFT" }) do
    for key, move in pairs(STEERING) do
      local action = move.cancel and function() finish(2) end or function() step(move.h or 0, move.v or 0) end
      local handle = hl.bind(mods .. " + " .. key, action)
      if alive(handle) then handle:set_enabled(false) end
      steering[#steering + 1] = handle
    end
  end

  local actions = {}
  function actions.tab(direction)
    if not s.active then
      s.counter = s.counter + 1
      s.active, s.session, s.n, s.h, s.v = true, session_id(s.counter), 0, 0, 0
      steer()
    end
    step(direction, 0)
  end
  function actions.release() finish(1) end
  function actions.cancel() finish(2) end
  -- The plugin ended this session itself: no message back, it knows. A session id that is not the open one is a late
  -- message about an old session and does nothing; so does a second one.
  function actions.ended(session)
    if not s.active or s.session ~= session then return end
    s.active = false
    s.generation = s.generation + 1
    steer()
  end
  actions.state = s
  return actions
end

-- Binds the keys. `take` is omadows_keys.lua's: it unbinds Omarchy's own key first and leaves one the user binds.
function M.apply(take)
  local actions = M.new(hl.exec_cmd)
  -- `hyprctl dispatch 'o.omadows_switcher_end(SESSION)'`, the way Omarchy's own helpers are dispatched: an expression that
  -- returns the function to run (a reload binds a new one over this).
  o.omadows_switcher_end = function(session)
    return function() actions.ended(session) end
  end
  -- The card is drawn a little see-through; Hyprland blurs what is behind it (as for Omarchy's glassy dock), and it appears
  -- at once, as a key press should.
  if hl.layer_rule then
    hl.layer_rule({ match = { namespace = "^omadows-switcher$" }, blur = true, ignore_alpha = 0.3, no_anim = true, animation = "none" })
  end
  take("ALT + TAB", "Switch windows", function() actions.tab(1) end)
  take("ALT + SHIFT + TAB", "Switch windows (backwards)", function() actions.tab(-1) end)
  -- The release of Alt is what picks the window. Transparent, ignoring modifiers and non-consuming, as Omarchy's own hold
  -- binds are, because Hyprland skips a plain release bind once another key was released during the hold.
  for _, key in ipairs({ "Alt_L", "Alt_R" }) do
    hl.bind("ALT + " .. key, actions.release,
      { release = true, transparent = true, ignore_mods = true, non_consuming = true })
  end
  return actions
end

return M
