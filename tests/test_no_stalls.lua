-- Test: work that used to hold one frame in a big guild. The roster is built
-- over a few frames (changes made meanwhile still land), and the ban list is
-- read once until a synced record changes.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local function check(name, ok) print(("%-66s %s"):format(name, ok and "ok" or "FAIL")) assert(ok) end

unpack = unpack or table.unpack
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function frame() local due = timers; timers = {}; for _, fn in ipairs(due) do fn() end end
IsInGuild = function() return true end
local total, zone = 300, "Elwynn Forest"
GetNumGuildMembers = function() return total end
GetGuildRosterInfo = function(i)
  return "Member" .. i .. " Surname", "Member", 3, 30, "Warrior", zone, "", "", true, 0, "WARRIOR",
    nil, nil, nil, nil, nil, "Player-" .. i
end
GetGuildRosterLastOnline = function() return 0, 0, 0, 0 end
UnitGUID = function() return "Player-4" end
UnitName = function() return "Member4" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitLevel = function() return 30 end

local members, handlers, fired = {}, {}, 0
local g = { members = members }
local store = {}
local ns = { version = "3.6.24", DB = {}, Sync = { storeVersion = 0 } }
function ns.DB:Guild() return g end
function ns.DB:GetMember(f) return members[f] end
function ns.DB:Settings() return {} end
function ns:On(ev, fn) handlers[ev] = fn end
function ns:Fire(ev) if ev == "ROSTER_UPDATED" then fired = fired + 1 end end
function ns:RegisterEvent() end
function ns.Safe(f) return f end
function ns.Debounce(_, _, fn) C_Timer.After(0, fn) end
function ns.NormalizeName(n) return n end
function ns.ShortName(n) return n end
function ns.PlayerFullName() return "Member4 Surname" end
function ns.SplitName(n) local a, b = n:match("^(%S+)%s*(.*)$") return a, b end
function ns.IsOfficer() return true end
function ns.CompareVersions() return 0 end
function ns.Sync:PeonGuild() return false end
function ns.Sync:Get() return nil end
function ns.Sync:Linked() return false end
function ns.Sync:Store() return store end
for _, f in ipairs({ "Core/Data.lua", "Services/Profile.lua", "Services/Roster.lua", "Services/Bans.lua" }) do
  assert(loadfile(ROOT .. "/" .. f))("NGM", ns)
end
local R = ns.Roster
ns.RosterLog = { OnRoster = function() end }
R.StartVersionCheck, R.Request, R.StartRefresh = function() end, function() end, function() end
R:Init()

------------------------------------------------------------------------
-- the roster
------------------------------------------------------------------------
R:RebuildSoon()
check("the first roster is built at once", #R.members == 300 and fired == 1 and #timers == 0)

zone, fired = "Westfall", 0
R:RebuildSoon()
check("the next one waits, the old list stays", fired == 0 and R.members[1].zone == "Elwynn Forest")
frame()
members["Member1 Surname"] = { version = "9.9.9" } -- arrives mid-build
handlers.MEMBER_CHANGED("Member1 Surname")
members["Member5 Surname"] = { main = "Member6 Surname" } -- and a new link
handlers.LINKS_CHANGED()
local frames = 1
while R.building do frame() frames = frames + 1 end
check(("300 members take %d frames"):format(frames), frames == 3)
check("then the new roster is in place", R.members[300].zone == "Westfall" and #R.members == 300)
check("by name and by GUID too", R.byName["Member300 Surname"] == R.members[300] and R.byGuid["Player-300"] == R.members[300])
check("a change made meanwhile is on it", R.byName["Member1 Surname"].version == "9.9.9")
check("and so is a new link", R.byName["Member5 Surname"].main == "Member6 Surname")

-- asked again while building: one more pass afterwards
zone = "Duskwood"
R:RebuildSoon()
zone = "Redridge"
R:RebuildSoon()
for _ = 1, 20 do frame() end
check("a second request while building is not lost", not R.building and R.members[300].zone == "Redridge")

total = 301
R:RebuildSoon()
R:Rebuild()
for _ = 1, 20 do frame() end
check("an immediate rebuild drops the one in progress", not R.building and #R.members == 301)

------------------------------------------------------------------------
-- the ban list
------------------------------------------------------------------------
local B = ns.Bans
store["BN:Bad Guy"] = { v = "100;Gm Boss;Player-9;Bad Guy;", t = 100 }
ns.Sync.storeVersion = 1
check("a ban is found", B:IsBanned("Bad Guy"))
check("and the list is not read again", B:All() == B:All())
store["BN:Worse Guy"] = { v = "200;Gm Boss;;Worse Guy;", t = 200 }
ns.Sync.storeVersion = 2
check("a changed record is seen", B:IsBanned("Worse Guy") and #B:All() == 2)
store = { ["BN:Other"] = { v = "1;Gm Boss;;Other;", t = 1 } }
check("another guild's data is not mixed up", B:IsBanned("Other") and not B:IsBanned("Bad Guy"))

print("OK")
