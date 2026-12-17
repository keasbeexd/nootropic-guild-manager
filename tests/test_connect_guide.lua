-- Test: Get Connected (3.1): each step's state from NGM Peon's records (LK
-- linked, DX Discord in WoW, GS:gamechat); NGM Desktop isn't one; opens by itself only
-- with NGM Peon and something still to do.
local ROOT = arg[1]
local ns = {}
ns.GOLD = ""
local plan, peon, desktop = {}, true, false
ns.Sync = {
    Linked = function(_, n) local r = plan["LK:" .. n] return r ~= nil and r.v == "1" end,
    Plan = function(_, k) return plan[k] end,
    PeonGuild = function() return peon end,
}
ns.DiscordCode = { DesktopInstalled = function() return desktop end }
ns.DB = { RootOf = function(_, n) return n == "Ann Alt" and "Ann Main" or n end,
    GetAltsOf = function(_, n) return n == "Ann Main" and { "Ann Alt" } or {} end }
ns.PlayerFullName = function() return "Ann Alt" end
ns.Widgets = {}
assert(loadfile(ROOT .. "/UI/ConnectGuide.lua"))("NGM", ns)
local CG = ns.ConnectGuide
local function states()
    local out = {}
    for _, s in ipairs(CG:Steps()) do out[#out + 1] = s.title .. "=" .. s.state end
    return table.concat(out, ", ")
end

assert(states() == "NGM Addon=done, Link with NGM Peon=todo", states())
assert(CG:Needed(), "not linked: worth opening")
-- linked (any of their characters: the main counts for the alt playing)
plan["LK:Ann Main"] = { v = "1" }
assert(states() == "NGM Addon=done, Link with NGM Peon=done", states())
assert(not CG:Needed(), "all done")
assert(CG:Nudge() == nil, "linked: no recommendation")
plan["LK:Ann Main"] = nil
assert(CG:Nudge():find("Recommended: link", 1, true), "nothing linked: recommended")
plan["LK:Ann Main"] = { v = "1" }
-- the guild's chat reaches Discord: Discord in WoW joins the list
plan["GS:gamechat"] = { v = "1" }
assert(states():find("Discord in WoW=unknown", 1, true), states())
assert(not CG:Needed(), "not seen yet: listed, but no reason to open by itself")
plan["DX:Ann Alt"] = { v = "0" }
assert(states():find("Discord in WoW=todo", 1, true) and CG:Needed(), states())
assert(CG:Steps()[3].button and CG:Steps()[3].button.label == "Open Options")
plan["DX:Ann Main"] = { v = "1" }
assert(states():find("Discord in WoW=done", 1, true) and not CG:Needed(), states())
-- Don't Show Again: until the next version
local settings = {}
ns.DB.Settings = function() return settings end
ns.version = "3.1.0"
assert(not CG:Silenced())
settings.connectOff = "3.1.0"
assert(CG:Silenced(), "silenced on this version")
ns.version = "3.1.1"
assert(not CG:Silenced(), "a new version asks again")
settings.connectOff = true -- an earlier test copy's: asks again
assert(not CG:Silenced())
-- without NGM Peon: never opens by itself
plan, peon = {}, false
assert(not CG:Needed())
-- nor opens on request: an addon-only guild has nothing to connect
local said
ns.Print = function(_, m) said = m end
InCombatLockdown = function() return false end
CG:Open()
assert(said and said:find("guilds using NGM Peon", 1, true) and not CG.frame, said)
-- the Welcome tour's Get Connected page: only with NGM Peon, and not when the Guild Master turned it off
assert(not CG:Available(), "no NGM Peon: no page")
peon = true
assert(CG:Available())
ns.DB.FeatureOn = function(_, k) return k ~= "connect" end
assert(not CG:Available() and not CG:Needed(), "Get Connected off for the guild")
ns.DB.FeatureOn = nil
-- by itself only once the tour is done, and not while it's showing
local opened, later = 0, nil
C_Timer = { After = function(_, fn) later = fn end }
CG.Needed = function() return true end
CG.Open = function() opened = opened + 1 end
settings.connectOff = nil
settings.welcomeDone = nil
CG:Init() later()
assert(opened == 0, "tour not done: waits")
settings.welcomeDone = true
ns.Welcome = { frame = { IsShown = function() return true end } }
CG:Init() later()
assert(opened == 0, "tour showing: waits")
ns.Welcome = nil
CG:Init() later()
assert(opened == 1, "tour done: opens")
print("OK")
