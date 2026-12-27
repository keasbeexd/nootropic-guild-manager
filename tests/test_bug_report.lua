-- Test: /ngm bug: blocks of the NGM Addon (and only it) and its own errors
-- are noted, repeats counted, kept to 15 for 14 days; the report carries
-- versions, options and what happened, and no character or guild names.
local ROOT = arg[1]
local ns = { version = "3.1.1" }
local settings = {}
local handlers, printed = {}, {}
ns.DB = { Settings = function() return settings end }
function ns:RegisterEvent(e, fn) handlers[e] = fn end
function ns:Print(m) printed[#printed + 1] = m end
ns.Sync = { PeonGuild = function() return true end, Store = function() return { a = {}, b = {}, c = {} } end }
ns.Roster = { members = { {}, {} } }
ns.DiscordCode = { DesktopInstalled = function() return false end }
ns.IsOfficer = function() return true end
ns.PlayerFullName = function() return "Secret Name" end
local clock = 1800000000
time = function() return clock end
date = function(_, t) return tostring(t) end
InCombatLockdown = function() return false end
GetBuildInfo = function() return "1.60.1", "12345", "Nov 1 2026", 16001 end
GetLocale = function() return "enUS" end
C_AddOns = { GetNumAddOns = function() return 2 end, GetAddOnInfo = function(i) return ({ "NootropicGuildManager", "Details" })[i] end,
  IsAddOnLoaded = function() return true end }
CommunitiesFrame = { IsShown = function() return true end }
assert(loadfile(ROOT .. "/Services/BugReport.lua"))("NGM", ns)
local B = ns.BugReport
B:Init()

handlers.ADDON_ACTION_BLOCKED(nil, "SomeOtherAddon", "CastSpellByName()")
assert(#(settings.bugLog or {}) == 0, "another addon's block isn't ours")
handlers.ADDON_ACTION_BLOCKED(nil, "NootropicGuildManager", "C_GuildInfo.SetNote()")
handlers.ADDON_ACTION_BLOCKED(nil, "NootropicGuildManager", "C_GuildInfo.SetNote()")
assert(#settings.bugLog == 1 and settings.bugLog[1].n == 2, "the same block counted, not listed twice")
assert(settings.bugLog[1].windows == "CommunitiesFrame", "which window was open")
assert(#printed == 1 and printed[1]:find("/ngm bug", 1, true), "told once a session")

-- what the NGM Addon was handling when it happened (this frame only)
GetTime = function() return 50 end
ns.doing = { name = "GUILD_ROSTER_UPDATE", at = 50 }
handlers.ADDON_ACTION_BLOCKED(nil, "NootropicGuildManager", "UNKNOWN()")
assert(settings.bugLog[1].what == "UNKNOWN() during GUILD_ROSTER_UPDATE", settings.bugLog[1].what)
ns.doing = { name = "PLAYER_LOGIN", at = 10 }
handlers.ADDON_ACTION_FORBIDDEN(nil, "NootropicGuildManager", "UNKNOWN()")
assert(settings.bugLog[1].what == "UNKNOWN()", "an old name isn't used")
ns.doing = nil

-- where: the call stack's files and lines (ours and the game's; not the report's own)
debugstack = function() return '[string "@Interface/AddOns/NootropicGuildManager/Services/BugReport.lua"]:70: in x\n[string "@Interface/AddOns/Blizzard_Communities/GuildInfo.lua"]:62: in y\n' end
handlers.ADDON_ACTION_FORBIDDEN(nil, "NootropicGuildManager", "UNKNOWN()")
assert(settings.bugLog[1].what == "UNKNOWN() at Blizzard_Communities/GuildInfo.lua:62", settings.bugLog[1].what)
debugstack = nil
local text = B:Text()
assert(text:find("NGM Addon 3.1.1", 1, true) and text:find("C_GuildInfo.SetNote() x2", 1, true), text)
assert(text:find("Other addons: Details", 1, true), "other addons by name")
assert(not text:find("Secret Name", 1, true), "no character names")

-- a new version: the older version's entries go (its builds are gone)
ns.version = "3.1.2"
handlers.ADDON_ACTION_BLOCKED(nil, "NootropicGuildManager", "C_GuildInfo.SetNote()")
assert(#settings.bugLog == 1 and settings.bugLog[1].version == "3.1.2" and (settings.bugLog[1].n or 1) == 1, "only this version's")
B:Clear()
assert(#settings.bugLog == 0, "/ngm bug clear")
for i = 1, 20 do B:Note("error", "boom " .. i) end
assert(#settings.bugLog == 5, "the newest 5")
clock = clock + 15 * 86400
B:Note("error", "new")
assert(#settings.bugLog == 1, "older than 14 days: gone")
-- the frame-time watchdog: slow things are listed once each with the slowest time, at most 3 names
B:Clear()
B:Slow("HALL_OF_FAME_CHANGED", 120.7)
B:Slow("HALL_OF_FAME_CHANGED", 80)
assert(#settings.bugLog == 1 and settings.bugLog[1].n == 2 and settings.bugLog[1].ms == 120, "one line per name, slowest kept")
assert(settings.bugLog[1].what == "HALL_OF_FAME_CHANGED, slowest 120 ms", settings.bugLog[1].what)
B:Note("error", "real error")
for i = 1, 5 do B:Slow("timer " .. i, 60 + i) end
local slow, errors = 0, 0
for _, e in ipairs(settings.bugLog) do if e.kind == "slow" then slow = slow + 1 else errors = errors + 1 end end
assert(slow == 3 and errors == 1, "slow entries never push out errors: " .. slow .. "/" .. errors)
local text2 = B:Text()
assert(text2:find("Guild size: 2 members known, 3 shared records.", 1, true), "guild size, counts only")
assert(text2:find("slowest 65 ms", 1, true), text2)
print("OK")
