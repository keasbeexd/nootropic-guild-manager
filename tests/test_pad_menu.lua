-- Test: right-click menus in gamepad style (3.5.5). They open as our own
-- small window, never Blizzard's context menu (its gamepad code takes in an
-- addon's menu without a taint barrier). Same items, submenus open in place
-- with a Back row, check boxes stay open, everything else closes and runs.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]

-- a frame that takes any call; the scripts and a few states are kept
local function Frame(name)
  local f = { scripts = {}, shown = true, name = name }
  setmetatable(f, { __index = function(t, k)
    return function() end
  end })
  function f:SetScript(e, fn) self.scripts[e] = fn end
  function f:Show() if not self.shown then self.shown = true if self.scripts.OnShow then self.scripts.OnShow(self) end end end
  function f:Hide() if self.shown then self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetShown(v) if v then self:Show() else self:Hide() end end
  function f:SetEnabled(v) self.enabled = v end
  function f:CreateFontString()
    local t = Frame()
    function t:SetText(x) self.text = x end
    function t:GetStringWidth() return #(self.text or "") * 6 end
    return t
  end
  function f:CreateTexture() return Frame() end
  function f:GetParent() return nil end
  return f
end
CreateFrame = function(_, name) local f = Frame(name) if name then _G[name] = f end return f end
UIParent = Frame()
UISpecialFrames = {}
GameTooltip = Frame()
tinsert = table.insert
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
InCombatLockdown = function() return false end

local ns = { Theme = { Box = function() end, SkinButton = function(_, b) return b end } }
local blizzardMenus = 0
MenuUtil = { CreateContextMenu = function() blizzardMenus = blizzardMenus + 1 end }
local padStyle = false
local registered
ns.Gamepad = { Active = function() return padStyle end, Register = function(_, f, kind) registered = { f, kind } end }
assert(loadfile(ROOT .. "/UI/Widgets.lua"))("NGM", ns)
local W = ns.Widgets

local ran, ticked = {}, false
local items = {
  { text = "Options", isTitle = true },
  { text = "Profile", func = function() ran[#ran + 1] = "profile" end },
  { text = "Off limits", disabled = true, func = function() ran[#ran + 1] = "nope" end },
  { divider = true },
  { text = "Show alts", checked = function() return ticked end, func = function() ticked = not ticked end },
  { text = "Rank", submenu = {
    { text = "Officer", radio = true, checked = false, func = function() ran[#ran + 1] = "officer" end },
  } },
}

-- keyboard and mouse: Blizzard's menu, as before
W.ShowMenu(Frame(), items)
assert(blizzardMenus == 1 and registered == nil)

-- gamepad style: ours
padStyle = true
local owner = Frame()
W.ShowMenu(owner, items)
assert(blizzardMenus == 1, "never Blizzard's menu in gamepad style")
local f = NootropicGMPadMenu
assert(f and f.shown and f.owner == owner)
assert(registered[1] == f and registered[2] == "popup", "joins the gamepad interface as a popup")
assert(UISpecialFrames[1] == "NootropicGMPadMenu", "Escape closes it")

local function Rows()
  local out = {}
  for _, b in ipairs(f.rows) do if b.shown then out[#out + 1] = b end end
  return out
end
local rows = Rows()
assert(#rows == 4, "titles and dividers aren't rows")
assert(rows[1].Text.text == "Profile" and rows[2].enabled == false and rows[4].Text.text:find(">"))

-- a disabled row does nothing
W.PadMenuClick(f, rows[2])
assert(#ran == 0 and f.shown)

-- a check box runs and stays open
W.PadMenuClick(f, rows[3])
assert(ticked and f.shown)

-- a submenu opens in place with Back on top, and Back returns
W.PadMenuClick(f, rows[4])
rows = Rows()
assert(#rows == 2 and rows[1].kind == "back" and rows[2].Text.text == "Officer")
assert(f.shown and f.owner == owner, "still open, same owner")
W.PadMenuClick(f, rows[1])
rows = Rows()
assert(#rows == 4 and rows[1].Text.text == "Profile")

-- a radio in a submenu closes the menu and runs
W.PadMenuClick(f, rows[4])
W.PadMenuClick(f, Rows()[2])
assert(not f.shown and ran[1] == "officer")

-- a plain item closes and runs
W.ShowMenu(owner, items)
W.PadMenuClick(f, Rows()[1])
assert(not f.shown and ran[2] == "profile")

-- it closes with its window (and so in combat)
W.ShowMenu(owner, items)
owner.shown = false
f.scripts.OnUpdate(f)
assert(not f.shown)

-- not in combat
InCombatLockdown = function() return true end
W.ShowMenu(owner, items)
assert(not f.shown)
print("OK")
