-- Test: the main window stays shut in combat. Its Hall of Fame Post buttons
-- are secure, so the game treats the whole window as protected and blocks
-- showing it in combat (3.5.2 bug report: the Guild & Communities tab's
-- click was blocked twice). Every way in says "not in combat" instead, and
-- the window closes as combat starts.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local src = assert(io.open(ROOT .. "/UI/MainFrame.lua")):read("*a")

-- Create closes the window on PLAYER_REGEN_DISABLED
local create = src:match("function UI:Create%(%).-\nend\n")
assert(create:find('f:RegisterEvent%("PLAYER_REGEN_DISABLED"%)'), "the window listens for combat starting")
assert(create:find('f:SetScript%("OnEvent", function%(self%) self:Hide%(%) end%)'), "and closes then")

-- the public part, run against stand-ins
local chunk = src:match("(function UI:InCombat.-\nend\n\nfunction UI:Toggle%(%).-\nend)\n")
assert(chunk, "public window code found")
local select = src:match("function UI:SelectTab%(id%)\n(    if self:InCombat%(true%) then return end)")
assert(select, "SelectTab does nothing in combat")
local search = src:match("function UI:SetSearch%(text%)\n(    if self:InCombat%(true%) then return end)")
assert(search, "SetSearch does nothing in combat")
local reset = src:match("function UI:ResetPosition%(%)\n(    if self:InCombat%(%) then return false end)")
assert(reset, "ResetPosition says no in combat")

local combat = false
InCombatLockdown = function() return combat end
local printed = {}
local ns = { Print = function(_, m) printed[#printed + 1] = m end }
local shows, hides = 0, 0
local frame = { shown = false }
function frame:Show() shows = shows + 1; self.shown = true end
function frame:Hide() hides = hides + 1; self.shown = false end
function frame:IsShown() return self.shown end
function frame:SetShown(on) if on then self:Show() else self:Hide() end end
local UI = { TAB_ROSTER = 1 }
function UI:Create() self.frame = frame; return frame end
function UI:SelectTab(id) self.tab = id end
ns.RosterView = { Refresh = function() end }
assert(load("local UI, ns = ...\n" .. chunk))(UI, ns)

combat = true
UI:Show(); UI:Toggle(); UI:OpenTab(1, true)
assert(shows == 0, "nothing opens in combat")
assert(#printed == 3 and printed[1] == "Not in combat. Try again after the fight.", "each says why")
UI:Hide()
assert(hides == 0, "no hiding in combat either (blocked too)")

combat = false
UI:Show()
assert(shows == 1 and frame.shown, "opens out of combat")
UI:Toggle()
assert(not frame.shown, "toggles out of combat")
UI:OpenTab(1, true)
assert(frame.shown and UI.tab == 1, "opens on a tab out of combat")
assert(#printed == 3, "no message out of combat")
print("OK")
