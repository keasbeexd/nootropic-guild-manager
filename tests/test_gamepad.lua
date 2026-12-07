-- Test: controller support, step 1 (UI/Gamepad.lua): our windows tell the
-- game's gamepad interface when they open and close, only in gamepad
-- style, never in combat, and nothing breaks when the game has none.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
assert(loadfile(ROOT .. "/UI/Gamepad.lua"))("NGM", ns)
local GP = ns.Gamepad

local function Frame()
  local f = { hooks = {} }
  function f:HookScript(event, fn) self.hooks[event] = fn end
  function f:Fire(event) if self.hooks[event] then self.hooks[event](self) end end
  return f
end

-- no gamepad interface at all: nothing happens, nothing errors
local w = Frame()
GP:Register(w)
w:Fire("OnShow"); w:Fire("OnHide")
assert(not GP:Active() and not w.ngmGamepad)

-- the game's gamepad interface
local calls = {}
Enum = { InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 } }
local style = 0
C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }
-- the frame manager's focus: the newest shown frame (as Blizzard's does)
local shownList = {}
local function Refocus(m)
  m.focusedFrame = shownList[#shownList]
  m.isUIFocused = m.focusedFrame ~= nil
end
GamepadMode = { FrameControlsManager = {
  FrameShown = function(self, frame, isPopup)
    calls[#calls + 1] = { "shown", frame, isPopup }
    shownList[#shownList + 1] = frame
    Refocus(self)
    return true
  end,
  FrameHidden = function(self, frame)
    calls[#calls + 1] = { "hidden", frame }
    for i = #shownList, 1, -1 do if shownList[i] == frame then table.remove(shownList, i) end end
    Refocus(self)
  end,
} }
local combat = false
InCombatLockdown = function() return combat end

-- keyboard and mouse: left alone
w:Fire("OnShow"); w:Fire("OnHide")
assert(#calls == 0, "keyboard and mouse: nothing")

-- gamepad style: shown and hidden
style = 1
w:Fire("OnShow")
assert(#calls == 1 and calls[1][1] == "shown" and calls[1][2] == w and calls[1][3] == false)
w:Fire("OnHide")
assert(#calls == 2 and calls[2][1] == "hidden" and calls[2][2] == w)
w:Fire("OnHide")
assert(#calls == 2, "hidden twice: told once")

-- popups are passed as popups
local p = Frame()
GP:Register(p, "popup")
p:Fire("OnShow")
assert(calls[3][1] == "shown" and calls[3][3] == true)
p:Fire("OnHide")

-- registering twice hooks once
GP:Register(w)
w:Fire("OnShow"); w:Fire("OnHide")
assert(#calls == 6)

-- in combat: never
combat = true
w:Fire("OnShow"); w:Fire("OnHide")
assert(#calls == 6, "combat: nothing")
combat = false

-- an error in the game's code doesn't reach ours
local realShown = GamepadMode.FrameControlsManager.FrameShown
GamepadMode.FrameControlsManager.FrameShown = function() error("boom") end
w:Fire("OnShow")
assert(not w.ngmGamepad)
GamepadMode.FrameControlsManager.FrameShown = realShown
w:Fire("OnHide")

-- Step 3: shoulders, X and Y while one of our windows is open
local bindings, clicks = {}, {}
local function Widget(kind, name)
  local o = { scripts = {}, events = {}, name = name, shown = true }
  function o:SetScript(e, fn) self.scripts[e] = fn end
  function o:RegisterEvent(e) self.events[e] = true end
  return o
end
UIParent = {}
CreateFrame = function(kind, name) local o = Widget(kind, name) if name then _G[name] = o end return o end
SetOverrideBindingClick = function(owner, prio, key, button) assert(prio == true) bindings[key] = button end
ClearOverrideBindings = function() bindings = {} end
local function Press(key) local b = _G[bindings[key]] b.scripts.OnClick(b) end

local tabSteps, focused = {}, 0
local box = { IsVisible = function() return true end, SetFocus = function() focused = focused + 1 end }
local main = Frame()
main.fs = nil
function main:CreateFontString()
  local t = { text = "", shown = false }
  function t:SetPoint() end
  function t:SetText(x) self.text = x end
  function t:SetShown(v) self.shown = v end
  self.fs = t
  return t
end
local versionShown = true
GP:Register(main, "window", { tabs = function(step) tabSteps[#tabSteps + 1] = step end,
  search = function() return box end, menu = true, legend = true,
  onLegend = function(shown) versionShown = not shown end })

-- keyboard and mouse: nothing bound
style = 0
main:Fire("OnShow")
assert(next(bindings) == nil and not GP.bound)
main:Fire("OnHide")

style = 1
main:Fire("OnShow")
assert(bindings.PADLSHOULDER and bindings.PADRSHOULDER and bindings.PAD3 and bindings.PAD4, "bound while open")
assert(main.fs and main.fs.shown and main.fs.text:find("Tabs") and main.fs.text:find("Menu") and main.fs.text:find("Search"))
assert(not versionShown, "legend takes the version's place")

Press("PADLSHOULDER"); Press("PADRSHOULDER")
assert(tabSteps[1] == -1 and tabSteps[2] == 1)
Press("PAD4")
assert(focused == 1, "Y focuses the search box")

-- X: only a marked row inside the window gets a right-click
local current
SmartNavigation = { GetCurrentButton = function() return current end }
local rightClicks = 0
local function Row(parent)
  local r = { Click = function(self, button) if button == "RightButton" then rightClicks = rightClicks + 1 end end }
  function r:GetParent() return parent end
  return r
end
current = Row(main)
Press("PAD3")
assert(rightClicks == 0, "unmarked controls are left alone")
GP:Menu(current)
Press("PAD3")
assert(rightClicks == 1, "X right-clicks the selected row")
current = Row(Frame())
GP:Menu(current)
Press("PAD3")
assert(rightClicks == 1, "rows of other windows are left alone")

-- combat clears the bindings, leaving combat brings them back
local owner = GP.owner
combat = true
owner.scripts.OnEvent(owner, "PLAYER_REGEN_DISABLED")
combat = false -- the event comes just before the lockdown
owner.scripts.OnEvent(owner, "PLAYER_REGEN_DISABLED")
assert(next(bindings) == nil and not GP.bound, "cleared for combat")
owner.scripts.OnEvent(owner, "PLAYER_REGEN_ENABLED")
assert(bindings.PAD3, "back after combat")

-- a window without tabs or search: shoulders and Y do nothing
local small = Frame()
GP:Register(small, "popup")
small:Fire("OnShow")
assert(GP:Top() == small)
Press("PADLSHOULDER"); Press("PAD4")
assert(#tabSteps == 2 and focused == 1)
small:Fire("OnHide")
assert(GP:Top() == main and GP.bound, "still bound for the main window")

-- a Blizzard popup takes the focus (a StaticPopup: its X and Y are its own
-- buttons): our buttons go back to the game until the focus comes back
local m = GamepadMode.FrameControlsManager
local popup = {}
m:FrameShown(popup, true)
owner.scripts.OnUpdate(owner, 1)
assert(next(bindings) == nil and not GP.bound, "a Blizzard popup in front: unbound")
assert(GP:Press("menu") == false and GP:Top() == nil)
m:FrameHidden(popup)
owner.scripts.OnUpdate(owner, 1)
assert(bindings.PAD3 and GP.bound, "focus back on our window: bound again")
-- the player hands the controller back to the game (UI unfocused)
m.isUIFocused = false
owner.scripts.OnUpdate(owner, 1)
assert(not GP.bound, "game in front: unbound")
m.isUIFocused = true
owner.scripts.OnUpdate(owner, 1)
assert(GP.bound)

-- the last window closes: cleared, legend gone
main:Fire("OnHide")
assert(next(bindings) == nil and not GP.bound)
assert(not main.fs.shown and versionShown)
assert(owner.scripts.OnUpdate == nil, "no check running once our windows are shut")

-- markers: called outside combat only, harmless when the game has none
assert(GP:Ignore({}) == false)
local marked = {}
SmartNavigation_MarkFrameIgnored = function(f) marked[#marked + 1] = f end
SmartNavigation_MarkFrameFocusable = function(f) marked[#marked + 1] = f end
assert(GP:Ignore({}) and GP:Focusable({}) and #marked == 2)
combat = true
assert(GP:Focusable({}) == false and #marked == 2)
combat = false
print("OK")
