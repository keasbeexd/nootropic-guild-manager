-- Test: Guild bank stock (3.6.5): where items are held, filters, one source per other guild, and the cleanup when a bank character is removed.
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
GetGuildInfo = function() return "Home" end
assert(loadfile(ROOT .. "/Core/Records.lua"))("NGM", ns) assert(loadfile(ROOT .. "/Core/Sync.lua"))("NGM", ns)
ns.Sync.Pump = function() end
ns.Sync.officers["Mira Officer-R"] = 1
ns.BankScan = { found = {} }
assert(loadfile(ROOT .. "/Services/Bank.lua"))("NGM", ns)
local B, S = ns.Bank, ns.Sync
local function check(name, got, want) print(("%-62s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end
local function as(name, rank) me, myRank = name, rank end
local function gm(key, v) S:Set(key, v, { force = true, author = "Gm Boss-R" }) end
function ns.DB:GuildKey() return "G" end
ns.Roster.byName["Mule1-R"] = nil
local function ctr(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

gm("GS:bank_on", "1")
gm("GS:bank_mules", "Mule1-R,Owner Main-R,bg;Mule2-R,Bob Member-R,bg;Solo-R,Bob Member-R,b")

-- the guild bank, scanned by a member
as("Bob Member-R", 4)
B:Remember("g1", { t = NOW - 100, items = { [10] = 5, [11] = 1 }, gold = 99, guild = "Home" })
B:PublishMine()
-- Mule1 and Mule2 are both in another guild, "Trade", and share its bank (same items seen by both)
local function mule(name, items, t)
    me = name
    B:Remember("g1", { t = t, items = items, gold = 5, guild = "Trade" })
    B:Remember("bags", { t = t, items = { [20] = 3 } })
end
mule("Mule1-R", { [30] = 7, [31] = 2 }, NOW - 50)
mule("Mule2-R", { [30] = 7, [31] = 2 }, NOW - 40)
me = "Bob Member-R"
B:Remember("bags", { t = NOW - 30, items = { [10] = 1 } }) -- Bob's own bags are not a bank character's
me = "Solo-R"
B:Remember("bags", { t = NOW - 20, items = { [10] = 4 } })
as("Owner Main-R", 4) B:SetConsent("Mule1-R", true)
as("Bob Member-R", 4) B:SetConsent("Mule2-R", true) B:SetConsent("Solo-R", true)

local src = B:Sources()
local o = {}
for _, s in ipairs(src) do if s.kind == "other-guild" then o[#o + 1] = s end end
check("two bank characters in one guild make one source", #o, 1)
check("named with the characters in it", o[1] and o[1].label, "Trade's bank (Mule1, Mule2)")
check("its stock is not doubled", o[1] and o[1].items[30], 7)
check("no old per-character guild source is left", ctr((function() local t = {} for _, s in ipairs(src) do if s.kind == "mule-guild" then t[#t + 1] = s end end return t end)()), 0)
check("totals add the guild bank, the mules' bags and the other guild once", B:Totals()[30] == 7 and B:Totals()[10] == 9 and B:Totals()[20] == 6, true)

-- holders, order and green lines
as("Bob Member-R", 4)
local h = B:Holders(10)
check("the guild bank comes first", h[1].kind, "guild")
check("then the bank characters", #h, 2)
check("Bob owns Solo: its line is his", h[2].mine, true)
local h30 = B:Holders(30)
check("the shared guild bank line is mine when I own one character in it", h30[1].mine, true)
as("Gm Boss-R", 0)
check("someone who owns none sees no green", B:Holders(30)[1].mine, false)

-- filters
check("filter by the guild bank", #B:Sources({ sources = { guild = true } }), 1)
check("filter by one bank character", #B:Sources({ sources = { ["Solo-R"] = true } }), 1)
check("filter by owner (Bob: Mule2, Solo and the shared guild)", #B:Sources({ owner = "Bob Member-R" }), 3)
check("other guilds' banks off", #B:Sources({ noOther = true }), #src - 1)
check("the owners list", table.concat(B:Owners(), ","), "Bob Member-R,Owner Main-R")
local f = { sources = { ["Solo-R"] = true } }
check("a filtered holder list only has that source", #B:Holders(10, f), 1)

-- a declined bank character is not shown
as("Bob Member-R", 4) B:SetConsent("Solo-R", false)
check("declined: gone from the stock", #B:Holders(10), 1)
check("Purge deletes a declined character's pages", (function() B:Purge() return guild.sync.guild["BK:mSolo-R:1"] end)(), nil)

-- authority for the shared source
local page = guild.sync.guild["BK:oTrade:1"].v
check("the page carries its characters", page:match("^%w+;%d+;%d*;([^;]+);"), "Mule1-R,Mule2-R")
local bad = page:gsub("Mule1%-R,Mule2%-R", "Mule1-R,Ghost-R")
check("an unlisted character in the list is refused", S:PermitsAuthor("BK", "Bob Member-R", nil, "oTrade:1", { v = bad }), false)
check("an author who owns none of them is refused", S:PermitsAuthor("BK", "Gm Boss-R", nil, "oTrade:1", { v = page }), false)
check("an owner of one is accepted", S:PermitsAuthor("BK", "Bob Member-R", nil, "oTrade:1", { v = page }), true)
check("the shape is valid", S.ValidValue("BK", page), true)

-- removing one character keeps the shared source while another is in it
B:Purge() -- remembers the list
gm("GS:bank_mules", "Mule2-R,Bob Member-R,bg;Solo-R,Bob Member-R,b")
ns:Fire("GUILD_SETTINGS_CHANGED")
as("Bob Member-R", 4) B:PublishMine()
local o2
for _, s in ipairs(B:Sources()) do if s.kind == "other-guild" then o2 = s end end
check("the source stays", o2 ~= nil, true)
check("and now names the one still in it", o2 and o2.label, "Trade's bank (Mule2)")
check("Mule1's consent is deleted", guild.sync.guild["BC:Mule1-R"], nil)
check("Mule1's scans are deleted from the account data", ns.DB.sv.bank["Mule1-R"], nil)
check("Mule2's scans stay", ns.DB.sv.bank["Mule2-R"] ~= nil, true)

-- removing the last one deletes the source and its pages
gm("GS:bank_mules", "Solo-R,Bob Member-R,bg")
ns:Fire("GUILD_SETTINGS_CHANGED")
local left = false
for _, s in ipairs(B:Sources()) do if s.kind == "other-guild" then left = true end end
check("no shared source is left", left, false)
check("its pages are deleted", guild.sync.guild["BK:oTrade:1"], nil)
check("Mule2's scans are deleted too", ns.DB.sv.bank["Mule2-R"], nil)

-- a login in a guild whose list hasn't arrived deletes nothing
local keep = ns.DB.sv.bank["Solo-R"]
guild.sync.guild["GS:bank_mules"] = nil
B:Purge()
check("no list yet: nothing is removed", ns.DB.sv.bank["Solo-R"], keep)
print("OK")
