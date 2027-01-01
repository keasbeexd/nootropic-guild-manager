-- Test: Guild bank service (3.6): publishing scans, bank characters outside the guild, consent, stock totals, the request stages, limits, log retention and needs.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local NOW = 1800000000
local ns = {}
local guild = { members = {}, sync = { guild = {}, officer = {} } }
local me, myRank = "Owner Main-R", 4
local listeners = {}
function ns:Fire(m, ...) for _, f in ipairs(listeners[m] or {}) do f(...) end end
function ns:On(m, f) listeners[m] = listeners[m] or {} table.insert(listeners[m], f) end
function ns:RegisterEvent() end
function ns.Debounce(_, _, fn) fn() end
function ns:Print() end
function ns.Split(s, sep) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = p end return t end
function ns.IsOfficer() return myRank <= 1 end
function ns.PlayerFullName() return me end
function ns.NormalizeName(n) if n:find("-") then return n end return n .. "-R" end
function ns.ShortName(n) return (n:gsub("%-.*", "")) end
local permRanks = {}
local settings = { auditDays = 30 }
ns.DB = { PERM_BY_TYPE = {}, sv = {} }
function ns.DB:Guild() return guild end
function ns.DB:Now() return NOW end
function ns.DB:Settings() return settings end
function ns.DB:EnsureMember(f) guild.members[f] = guild.members[f] or {} return guild.members[f] end
function ns.DB:RootOf(n) return n end
function ns.DB:PermRanks(k) return permRanks[k] end
function ns.DB:PermDef() return {} end
function ns.DB:MyRankIndex() return myRank end
function ns.DB:HasPerm(k) return ns.Sync:Allowed(me, k) end
ns.Roster = { byName = {
  ["Gm Boss-R"] = { rankIndex = 0 }, ["Mira Officer-R"] = { rankIndex = 1 },
  ["Bob Member-R"] = { rankIndex = 4 }, ["Owner Main-R"] = { rankIndex = 4 } } }
C_Timer = { After = function() end }
GetTime = function() return 100 end
IsInGuild = function() return true end
assert(loadfile(ROOT .. "/Core/Records.lua"))("NGM", ns) assert(loadfile(ROOT .. "/Core/Sync.lua"))("NGM", ns)
ns.Sync.Pump = function() end
ns.Sync.officers["Mira Officer-R"] = 1
ns.BankScan = { found = {} }
assert(loadfile(ROOT .. "/Services/Bank.lua"))("NGM", ns)
local B, S = ns.Bank, ns.Sync
local function check(name, got, want) print(("%-62s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end
local function as(name, rank) me, myRank = name, rank end
local function gm(key, v) S:Set(key, v, { force = true, author = "Gm Boss-R" }) end

-- settings: off until the Guild Master turns it on
check("the bank is off by default", B:On(), false)
check("a member can't request while it is off", B:Request(19019, 1) == nil, true)
gm("GS:bank_on", "1")
gm("GS:bank_mules", "Mule-R,Owner Main-R,bkm")
check("on", B:On(), true)
check("the mule list is read", #B:Mules() == 1 and B:Mules()[1].name == "Mule-R" and B:Mules()[1].reads == "bkm", true)
check("a member can't change the bank settings", (B:SetOn(false)) == nil, true)
as("Gm Boss-R", 0)
check("the Guild Master sets a limit for rank 4", B:SetLimit(4, 2), true)
check("and reads it back", B:Limit(4), 2)
check("other ranks are unlimited", B:Limit(3), nil)
check("a limit can be cleared", B:SetLimit(4, nil) and B:Limit(4) == nil, true)
B:SetLimit(4, 2)

-- stock: a guild bank tab, written by a member who had it open
as("Bob Member-R", 4)
local items = {}
for i = 1, 600 do items[1000 + i] = i end
B:Remember("g1", { t = NOW - 60, items = items, gold = 123456 })
B:PublishMine()
local pages = tonumber(guild.sync.guild["BK:g1:1"].v:match("^%w+;(%d+);"))
check("a big tab goes out in several pages", pages > 1, true)
local r = B:ReadSource("g1")
local ok = r ~= nil and r.gold == 123456
for id, n in pairs(items) do if r.items[id] ~= n then ok = false end end
check("and reads back whole, with the gold", ok, true)
local before = guild.sync.guild["BK:g1:1"].t
B:PublishMine()
check("publishing the same stock again changes nothing", guild.sync.guild["BK:g1:1"].t, before)
B:Remember("g1", { t = NOW, items = { [5] = 5 }, gold = 1 })
B:PublishMine()
check("a smaller tab removes the surplus pages", B:ReadSource("g1").items[5] == 5 and next(B:ReadSource("g1").items, 5) == nil, true)
check("surplus pages are gone from the guild's store", (guild.sync.guild["BK:g1:2"] or { v = "" }).v, "")

-- another guildmate's older look at the same tab must not replace the newer one
local newest = guild.sync.guild["BK:g1:1"].v
B:Remember("g1", { t = NOW - 3600, items = { [7] = 7 }, gold = 2 })
B:PublishMine()
check("an older scan never replaces a newer one", guild.sync.guild["BK:g1:1"].v, newest)
B:Remember("g1", { t = NOW, items = { [5] = 5 }, gold = 1 })

-- a bank character, scanned on another guild's character, published by the owner
local savedBefore = ns.DB.sv.bank
me = "Mule-R" -- the mule logs in (maybe in another guild): its scans are remembered
B:Remember("bags", { t = NOW - 10, items = { [101] = 10, [102] = 5 } })
B:Remember("bank", { t = NOW - 9, items = { [101] = 5, [103] = 1 } })
B:Remember("mail", { t = NOW - 8, items = { [104] = 2 } })
as("Owner Main-R", 4) -- the owner's guild character logs in: nothing yet, no consent
B:PublishMine()
check("no consent: nothing published for the mule", guild.sync.guild["BK:mMule-R:1"], nil)
check("the owner has one bank character to be asked about", #B:UnaskedMine(), 1)
ns.DB.sv.bank["Mule-R"] = savedBefore["Mule-R"]
B:SetConsent("Mule-R", true)
local mr = B:ReadSource("mMule-R")
check("consented: bags, bank and mail are added up", mr and mr.items[101] == 15 and mr.items[102] == 5 and mr.items[103] == 1 and mr.items[104] == 2, true)
check("nobody is left to ask", #B:UnaskedMine(), 0)
as("Bob Member-R", 4)
check("members see the mule's stock", #B.Sources(B) >= 2, true)
check("totals add every source", B:Totals()[101] == 15 and B:Totals()[5] == 5, true)
as("Owner Main-R", 4)
B:SetConsent("Mule-R", false)
as("Bob Member-R", 4)
check("declined: the stock is no longer shown", B:Totals()[101], nil)
as("Owner Main-R", 4)
B:SetConsent("Mule-R", true)
check("shared again later", B:Totals()[101], 15)
gm("GS:bank_mules", "Mule-R,Owner Main-R,b")
B:PublishMine()
check("reads follow the Guild Master's list (bags only)", B:ReadSource("mMule-R").items[104], nil)

-- requests
as("Bob Member-R", 4)
local id1 = B:Request(19019, 2, "for raid; thanks")
check("a member requests", id1 ~= nil, true)
local req = B.ParseRequest(guild.sync.guild["BR:" .. id1].v)
check("the note keeps no separators", req.note, "for raid  thanks")
local id2 = B:Request(19020, 1)
check("a second one is fine", id2 ~= nil, true)
check("a third is over the rank's limit of 2", B:Request(19021, 1), nil)
check("open requests are counted per requester", B:OpenCount("Bob Member-R"), 2)
check("a member can't approve", (B:Approve(id1)) == nil, true)
as("Mira Officer-R", 1)
check("an officer approves", B:Approve(id1), true)
check("it is approved, not yet sent", B.ParseRequest(guild.sync.guild["BR:" .. id1].v).stage, "a")
check("still an open request", #B:Open(), 2)
check("an officer sends it", B:Send(id1), true)
local sent = B.ParseRequest(guild.sync.guild["BR:" .. id1].v)
check("it records who approved and who sent", sent.approver .. "/" .. sent.sender, "Mira Officer-R/Mira Officer-R")
check("a sent request leaves the open list", #B:Open(), 1)
check("a finished request can't be moved again", (B:Decline(id1)) == nil, true)
check("an officer declines the other", B:Decline(id2), true)
check("declined leaves the open list too", #B:Open(), 0)
as("Bob Member-R", 4)
check("once finished, a member can request again", B:Request(19021, 1) ~= nil, true)
local id4 = B:Request(19022, 1)
check("a member cancels his own open request", B:Cancel(id4), true)

-- needs
check("a member can't post a need", (B:PostNeed(7910, 40, "raid prep")) == nil, true)
as("Mira Officer-R", 1)
local nid = B:PostNeed(101, 40, "raid prep")
check("an officer posts a need", nid ~= nil, true)
local n = B:Needs()[1]
check("a need shows what the guild has of it", n.have .. "/" .. n.wanted, "10/40") -- bags only since the list changed
check("an officer takes it down", B:RemoveNeed(nid), true)
check("and it's gone", #B:Needs(), 0)

-- saved guild bank tabs stay with their guild after a guild change
local mine = "New Comer-R"
ns.Roster.byName[mine] = { rankIndex = 4 }
local now_in = "Old Guild"
GetGuildInfo = function() return now_in end
as(mine, 4)
gm("GS:bank_on", "1")
guild.sync.guild["BK:g7:1"], guild.sync.guild["BK:g8:1"] = nil, nil
B:Remember("g7", { t = NOW - 100, items = { [7001] = 7 }, gold = 1, guild = "Old Guild" })
now_in = "New Guild"
B:Remember("g8", { t = NOW, items = { [8001] = 8 }, gold = 1, guild = "New Guild" })
B:PublishMine()
check("the old guild's tabs stay out of the new guild", guild.sync.guild["BK:g7:1"], nil)
check("this guild's tabs go out", B:ReadSource("g8").items[8001], 8)

-- a bank character that moved comes off the old guild's bank
gm("GS:bank_mules", "Mover-R," .. mine .. ",g")
as("Mover-R", 4)
B:Remember("g1", { t = NOW - 50, items = { [9001] = 1 }, guild = "Guild A" })
as(mine, 4)
B:SetConsent("Mover-R", true)
check("another guild's bank is shared", B:ReadSource("oGuild A").items[9001], 1)
as("Mover-R", 4)
B:Remember("g2", { t = NOW - 10, items = { [9002] = 2 }, guild = "Guild B" })
as(mine, 4)
B:PublishMine()
local b = B:ReadSource("oGuild B")
check("the new guild's bank, without the old one's tabs", b.items[9002] == 2 and b.items[9001] == nil, true)
check("the old guild's bank is gone", B:ReadSource("oGuild A"), nil)
as("Mover-R", 4)
B:Remember("g3", { t = NOW, items = { [9003] = 3 }, guild = "New Guild" })
as(mine, 4)
B:PublishMine()
check("a bank character in this guild makes no other-guild bank", B:ReadSource("oNew Guild"), nil)
check("and comes off the one it left", B:ReadSource("oGuild B"), nil)
print("OK")
