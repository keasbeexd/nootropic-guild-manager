-- Test: the Guild Feed's 3.5.2 lines, as NGM Peon's guild feed minus what the
-- game says itself: max level (its own sound), name changes (same character),
-- and joins in place of the game's line, with who invited them from the
-- guild event log, or without when the log has none.
local ROOT = arg[1]
local settings, handlers, printed, files, filters = {}, {}, {}, {}, {}
local feature = true
local ns = {
    DB = { Settings = function() return settings end, FeatureOn = function() return feature end },
    On = function(_, ev, fn) handlers[ev] = fn end,
    RegisterEvent = function(_, ev, fn) handlers[ev] = fn end,
    Print = function(_, m) printed[#printed + 1] = m end,
    PlaySound = function() end,
    ClassHex = function() return "ffffffff" end,
    NormalizeName = function(n) return (n and n ~= "") and n or nil end,
    ShortName = function(n) return n end,
    PlayerFullName = function() return "Marc Druid" end,
    Recruit = { MaxLevel = function() return 60 end },
    Roster = { members = {}, byName = {} },
}
PlaySoundFile = function(f) files[#files + 1] = f end
ChatFrameUtil = { AddMessageEventFilter = function(ev, fn) filters[ev] = fn end }
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local log, queried = {}, 0
QueryGuildEventLog = function() queried = queried + 1 end
GetNumGuildEvents = function() return #log end
GetGuildEventInfo = function(i) return unpack(log[i]) end
assert(loadfile(ROOT .. "/Services/GuildFeed.lua"))("NGM", ns)
local F = ns.GuildFeed
F:Init()
local function check(name, ok) print(("%-62s %s"):format(name, ok and "ok" or "FAIL")) assert(ok) end
local function roster(list) ns.Roster.members = list handlers.ROSTER_UPDATED() end

-- first roster: noted only
roster({ { full = "Pip Tink", level = 59, guid = "G1" }, { full = "Bo Orc", level = 20, guid = "G2" } })
check("first roster: nothing said", #printed == 0)
-- max level (fanfare by default) and a rename in one roster
roster({ { full = "Pip Tink", level = 60, guid = "G1" }, { full = "Bob Orc", level = 20, guid = "G2" } })
check("max level line", printed[1]:find("reached level 60, the highest!", 1, true) ~= nil)
check("rename line", printed[2] == "Bo Orc is now |cffffffffBob Orc|r.")
check("max level sound: fanfare by default", files[#files]:match("Fanfare%.ogg$") ~= nil)
-- max level off: no line, no sound
settings.maxLevel = false
local n, f = #printed, #files
roster({ { full = "Pip Tink", level = 60, guid = "G1" }, { full = "Bob Orc", level = 21, guid = "G2" }, { full = "Al Gnome", level = 59, guid = "G3" } })
check("a plain level-up still shows", #printed == n + 1 and printed[#printed]:find("reached level 21!", 1, true) ~= nil)
check("level-up sound off by default", #files == f)

-- a join: the game's line is hidden, ours waits for the event log
local msg = "Cara Elf has joined the guild."
check("the game's join line is hidden", filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", msg) == true)
check("other system lines aren't", filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", "Bo Orc has left the guild.") == nil)
n = #printed
handlers.CHAT_MSG_SYSTEM(nil, msg)
check("asked the game for the event log", queried == 1 and #printed == n)
log = { { "invite", "Old Hand", "Cara Elf", nil, 0, 2, 0, 0 }, { "invite", "Marc Druid", "Cara Elf", nil, 0, 0, 0, 0 } }
handlers.GUILD_EVENT_LOG_UPDATE()
check("joined, with the newest inviter", printed[#printed] == "|cffffffffCara Elf|r joined the guild, invited by Marc Druid.")
check("join sound: bells by default", files[#files]:match("Bells%.ogg$") ~= nil)
timers[#timers]()
check("...said once", #printed == n + 1)
-- no inviter in the log: the line still goes, after the wait
handlers.CHAT_MSG_SYSTEM(nil, "Dax Troll has joined the guild.")
handlers.GUILD_EVENT_LOG_UPDATE()
check("no inviter yet: waits", #printed == n + 1)
timers[#timers]()
check("...then joined, without one", printed[#printed] == "|cffffffffDax Troll|r joined the guild.")
-- joins off: the game's own line stays
settings.joins = false
check("joins off: the game's line shows", select("#", filters.CHAT_MSG_SYSTEM(nil, "CHAT_MSG_SYSTEM", msg)) == 0)
print("OK")
