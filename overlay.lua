-- OmaLumo overlay: Lumo lives on a special workspace of its own and slides
-- down over whatever you're doing, the way Omarchy's Quake console does
-- (same slide, same dimming behind it). The window is drawn once and then
-- only shown and hidden, so it never re-renders or resizes on the way in.
--
-- Panel.qml loads this into Hyprland at runtime with `hyprctl eval`. Nothing
-- is written to the user's Hyprland config, and a config reload clears it all;
-- the next click loads it again.

local NAME = "omalumo"
local SPECIAL = "special:" .. NAME
local CLASS = "lumo-desktop"

local function lumo_window()
  for _, window in ipairs(hl.get_windows()) do
    if window.class == CLASS then
      return window
    end
  end
  return nil
end

-- Where and how big the popup is. Panel.qml builds the expressions from
-- numbers only (the bar's size and side). The rule is replaced only when they
-- change, so calling this on every click costs nothing.
function _G.omalumo_setup(geometry)
  local key = table.concat({ "v3", geometry.x, geometry.y, geometry.w, geometry.h }, "|")
  if _G.omalumo_overlay_key == key and _G.omalumo_overlay and _G.omalumo_overlay:is_enabled() then
    return
  end
  if _G.omalumo_overlay then
    _G.omalumo_overlay:set_enabled(false)
  end
  _G.omalumo_overlay = hl.window_rule({
    match = { class = "^" .. CLASS .. "$" },
    workspace = SPECIAL,
    float = true,
    size = { geometry.w, geometry.h },
    move = { geometry.x, geometry.y },
  })
  _G.omalumo_overlay_key = key
end

-- The "Normal window" setting: Lumo opens as an ordinary window again.
function _G.omalumo_off()
  if _G.omalumo_overlay then
    _G.omalumo_overlay:set_enabled(false)
  end
  _G.omalumo_overlay, _G.omalumo_overlay_key = nil, nil
end

-- One click on the bar icon:
--   Lumo not running, or closed to its tray: start it; it opens on the overlay.
--   On the overlay: slide the overlay in, or back out if it's showing.
--   On a normal workspace: floating, put it back on the overlay; tiled,
--   bring it forward, and on the next press tuck it back into the overlay.
function _G.omalumo_toggle()
  local window = lumo_window()
  if not window then
    _G.omalumo_launching = true
    hl.exec_cmd("uwsm-app -- gtk-launch lumo.desktop")
    return "launch"
  end
  local workspace = window.workspace
  if workspace and workspace.name == SPECIAL then
    hl.dispatch(hl.dsp.workspace.toggle_special(NAME))
    return "toggle"
  end
  -- Lumo is on a normal workspace. Floating there means it lost its way
  -- back to the overlay: return it and show it. Tiled there (Super+T): the
  -- first press brings it forward, the next tucks it back into the overlay.
  local address = "address:" .. window.address
  local active = hl.get_active_window()
  local focused = active and active.address == window.address
  if window.floating or focused then
    local overlay = hl.get_workspace(SPECIAL)
    local showing = overlay and overlay.visible
    hl.dispatch(hl.dsp.window.move({ workspace = SPECIAL, window = address, follow = false }))
    if window.floating and not showing then
      hl.dispatch(hl.dsp.workspace.toggle_special(NAME))
    end
    return window.floating and "return" or "tuck"
  end
  hl.dispatch(hl.dsp.focus({ window = address }))
  return "focus"
end

-- Lumo's overlay holds Lumo and nothing else. While it's showing, it is the
-- focused workspace, so any other app that opens then lands on it too: the
-- browser Lumo opens to sign in, a file picker's app, anything launched from
-- a keybind. Such a window is moved to the normal workspace underneath and
-- the overlay slides away, so the new window is in front and doesn't vanish
-- with Lumo on the next toggle.
local function evict(window)
  local monitor = window.monitor or hl.get_active_monitor()
  local target = monitor and monitor.active_workspace
  if not target then
    return
  end
  hl.dispatch(hl.dsp.window.move({
    workspace = tostring(target.id),
    window = "address:" .. window.address,
    follow = false,
  }))
  local overlay = hl.get_workspace(SPECIAL)
  if overlay and overlay.visible then
    hl.dispatch(hl.dsp.workspace.toggle_special(NAME))
  end
  hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
end

-- Registered once while the plugin runs, and removed by omalumo_shutdown()
-- when the plugin is disabled or removed (a config reload also clears it).
-- Skipped while OmaLumo 0.1.0's listener (marked by _G.omalumo_listening) is
-- still loaded: it does the same job until the user's next config reload.
if not _G.omalumo_listener and _G.omalumo_listening == nil then
  _G.omalumo_listener = hl.on("window.open", function(window)
    if not window then
      return
    end
    if window.class == CLASS then
      -- A window ruled onto a special workspace maps there without showing
      -- it, so the overlay opens once Lumo's window arrives from a click.
      if _G.omalumo_launching then
        _G.omalumo_launching = false
        local overlay = hl.get_workspace(SPECIAL)
        if not (overlay and overlay.visible) then
          hl.dispatch(hl.dsp.workspace.toggle_special(NAME))
        end
      end
      return
    end
    local workspace = window.workspace
    if workspace and workspace.name == SPECIAL then
      evict(window)
    end
  end)
end

-- The plugin was disabled or removed: take everything OmaLumo added back out
-- of Hyprland. The listener is removed, a pending launch is forgotten, the
-- shortcut and popup rule go, and the overlay is put away if it's showing,
-- so nothing of OmaLumo acts on windows afterwards.
function _G.omalumo_shutdown()
  if _G.omalumo_listener then
    _G.omalumo_listener:remove()
    _G.omalumo_listener = nil
  end
  _G.omalumo_launching = false
  if _G.omalumo_unbind then
    _G.omalumo_unbind()
  end
  _G.omalumo_off()
  local overlay = hl.get_workspace(SPECIAL)
  if overlay and overlay.visible then
    hl.dispatch(hl.dsp.workspace.toggle_special(NAME))
  end
end

-- Super+Shift+L does what clicking the bar icon does, the way Super+Shift
-- plus a letter opens Omarchy's other apps. Added once per config load, and
-- only when nothing else already uses the key (`taken` comes from Panel.qml
-- reading `hyprctl binds`), so a user's own binding always wins.
local KEYS = "SUPER + SHIFT + L"

function _G.omalumo_bind(taken)
  if _G.omalumo_bound or taken then
    return
  end
  _G.omalumo_bound = true
  local command = "omarchy-shell -q io.github.grichard99.omalumo lumo"
  if o and o.bind then
    o.bind(KEYS, "Lumo", command)
  else
    hl.bind(KEYS, hl.dsp.exec_cmd(command), { description = "Lumo" })
  end
end

-- The keybind setting turned off: remove the binding, but only ours.
function _G.omalumo_unbind()
  if _G.omalumo_bound then
    hl.unbind(KEYS)
    _G.omalumo_bound = false
  end
end
