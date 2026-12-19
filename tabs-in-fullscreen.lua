-- Tabs in fullscreen: a browser put in fullscreen with the Omarchy key
-- (SUPER + F) keeps its tabs and address bar.
--
-- Loaded by a dofile line in ~/.config/hypr/bindings.lua.
--
-- How it works: Hyprland keeps two fullscreen states per window, the one it
-- lays the window out by and the one it tells the app. A browser told it is
-- fullscreen hides its tabs. For the windows listed below, the fullscreen key
-- sets only the first state: the window fills the screen and the browser is
-- not told. Fullscreen the browser starts itself (F11, a video) is untouched.

local M = {}

-- Windows that keep their tabs: Lua patterns matched against the window
-- class. Web apps (class "chrome-...") have no tabs and are left alone.
M.classes = { "^chromium$", "^google%-chrome$", "^brave%-browser$" }

-- Keys that toggle fullscreen. Omarchy's default.
M.keys = { "SUPER + F" }

-- true: the window fills the screen below the bar. false: it covers the bar.
-- nil: below the bar when the "bar always visible" tweak is loaded from
-- ~/.config/hypr/bindings.lua, over the bar otherwise.
M.below_bar = nil

local NONE, MAXIMIZED, FULLSCREEN = 0, 1, 2

local function bar_always_visible_loaded()
  local file = io.open(os.getenv("HOME") .. "/.config/hypr/bindings.lua")
  if not file then
    return false
  end
  local found = false
  for line in file:lines() do
    -- Any line that is not a comment: the result of the dofile may be kept
    -- in a variable ("local bar = dofile(...)") to change its settings.
    if not line:match("^%s*%-%-") and line:match("dofile") and line:match("bar%-always%-visible") then
      found = true
      break
    end
  end
  file:close()
  return found
end

local below_bar = M.below_bar
if below_bar == nil then
  below_bar = bar_always_visible_loaded()
end
local LAYOUT = below_bar and MAXIMIZED or FULLSCREEN

-- By window address:
local tabbed = {} -- windows this script keeps fullscreen with their tabs
local own = {} -- of those, the ones now in the browser's own fullscreen (a video)
local settling = {} -- of those, the ones whose state is being put back

-- True for a moment after a window left fullscreen: a window that goes
-- fullscreen in that moment took fullscreen over from it (ALT + TAB).
local window_left = false
local tabbed_left = false

local function after(ms, action)
  hl.timer(action, { type = "oneshot", timeout = ms })
end

local function note_left(was_tabbed)
  window_left = true
  after(100, function()
    window_left = false
  end)
  if was_tabbed then
    tabbed_left = true
    after(100, function()
      tabbed_left = false
    end)
  end
end

function M.matches(window)
  local class = window.class or ""
  for _, pattern in ipairs(M.classes) do
    if class:match(pattern) then
      return true
    end
  end
  return false
end

local function set_state(window, internal, client)
  hl.dispatch(hl.dsp.window.fullscreen_state({ internal = internal, client = client, window = window }))
end

-- Another script may undo the state just after it is set (one that takes a
-- window out of fullscreen when the app leaves fullscreen by itself). So the
-- state is checked again a moment later, and only for the window in use.
local function settle(window)
  local address = window.address
  settling[address] = true
  after(40, function()
    settling[address] = nil
    local active = hl.get_active_window()
    if not tabbed[address] or not window.mapped then
      return
    end
    if not active or active.address ~= address then
      if window.fullscreen == NONE then
        tabbed[address] = nil
      end
      return
    end
    if window.fullscreen ~= LAYOUT or window.fullscreen_client ~= NONE then
      set_state(window, LAYOUT, NONE)
    end
  end)
end

local function keep_tabs(window)
  tabbed[window.address] = true
  own[window.address] = nil
  set_state(window, LAYOUT, NONE)
  settle(window)
end

local function release(window)
  tabbed[window.address] = nil
  own[window.address] = nil
  set_state(window, NONE, NONE)
end

-- The fullscreen key. Without a window, acts on the active one.
function M.toggle(window)
  window = window or hl.get_active_window()
  if not window then
    return
  end
  if not M.matches(window) then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", window = window }))
  elseif window.fullscreen ~= NONE then
    release(window)
  else
    keep_tabs(window)
  end
end

-- Looks at a window whose fullscreen state has just changed.
function M.update(window)
  if not window or not window.mapped then
    return
  end
  local address = window.address
  local internal, client = window.fullscreen, window.fullscreen_client

  if not M.matches(window) then
    if internal == NONE then
      note_left(false)
    elseif client ~= FULLSCREEN and tabbed_left then
      -- Took fullscreen over from a browser that kept its tabs, so it was
      -- handed the browser's state. Any other app gets real fullscreen.
      set_state(window, FULLSCREEN, FULLSCREEN)
    end
    return
  end

  if client == FULLSCREEN then
    if tabbed[address] then
      own[address] = true
    elseif window_left then
      -- Took fullscreen over from another window.
      keep_tabs(window)
    end
  elseif tabbed[address] then
    if own[address] then
      -- The video left fullscreen: back to fullscreen with tabs.
      own[address] = nil
      settle(window)
    elseif internal == NONE and not settling[address] then
      tabbed[address] = nil
      note_left(true)
    end
  elseif internal == NONE then
    note_left(false)
  elseif tabbed_left then
    -- Took fullscreen over from another browser window that kept its tabs.
    keep_tabs(window)
  end
end

-- Looked at twice: at once, to act before any other script does, and just
-- after, because the state may still be being committed when the event fires.
hl.on("window.fullscreen", function(window)
  M.update(window)
  after(1, function()
    M.update(window)
  end)
end)

-- A browser leaving its own fullscreen may raise no fullscreen event, but the
-- window's rules are worked out again.
hl.on("window.update_rules", function(window)
  if window and tabbed[window.address] then
    after(1, function()
      M.update(window)
    end)
  end
end)

hl.on("window.destroy", function(window)
  local open = {}
  for _, other in ipairs(hl.get_windows()) do
    if other.address then
      open[other.address] = true
    end
  end
  for address in pairs(tabbed) do
    if not open[address] then
      tabbed[address], own[address], settling[address] = nil, nil, nil
    end
  end
end)

-- Reachable from outside: hyprctl dispatch 'o.tabs_in_fullscreen.toggle_active'.
-- The keybindings menu runs the binding through this expression.
o.tabs_in_fullscreen = M
local function toggle_active()
  M.toggle()
end
M.toggle_active = toggle_active
o.bind_expressions[toggle_active] = "o.tabs_in_fullscreen.toggle_active"

for _, keys in ipairs(M.keys) do
  hl.unbind(keys)
  o.bind(keys, "Full screen", toggle_active)
end

-- Browser windows that were fullscreen with tabs before this file was loaded.
for _, window in ipairs(hl.get_windows()) do
  if M.matches(window) and window.fullscreen == LAYOUT and window.fullscreen_client == NONE then
    tabbed[window.address] = true
  end
end

return M
