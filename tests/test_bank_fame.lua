-- Test: bank Hall of Fame (docs/RELEASE-bank-hof.md): reading the guild bank logs, lining up reads, the tally, the shared record, the two cards.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local NOW = 1800000000
local ns = { Widgets = {} }
local guild = { members = {}, sync = { guild = {}, officer = {} } }
function ns:Fire() end function ns:On() end function ns:RegisterEvent() end function ns:Print(m) print("  [print] " .. m) end
function ns.Debounce(_, _, fn) fn() end
function ns.Safe(fn) return fn end
function ns.Split(s, sep) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = p end return t end
function ns.Trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function ns.IsOfficer() return false end
function ns.PlayerFullName() return "Me Self-R" end
function ns.NormalizeName(n) return n end
local settings = {}
ns.DB = { PERM_BY_TYPE = {}, Guild = function() return guild end, Now = function() return NOW end,
  Settings = function() return settings end, EnsureMember = function(_, f) guild.members[f] = guild.members[f] or {} return guild.members[f] end,
  HasPerm = function() return true end }
local function m(full, class, main) return { full = full, short = full:gsub("%-.*", ""), classFile = class, main = main } end
ns.Roster = { members = {
  m("Me Self-R", "MAGE"),
  m("Big Main-R", "WARRIOR"),
  m("Big Alt-R", "PRIEST", "Big Main-R"),
  m("No Addon-R", "ROGUE"),
} }
ns.Roster.byName = {}
for _, e in ipairs(ns.Roster.members) do ns.Roster.byName[e.full] = e end
C_Timer = { After = function() end, NewTicker = function() end }
GetTime = function() return 1 end
IsInGuild = function() return true end
ns.Data = {}
assert(loadfile(ROOT .. "/Core/Records.lua"))("NGM", ns) assert(loadfile(ROOT .. "/Core/Sync.lua"))("NGM", ns)
ns.Sync.readyFor = "g"; ns.Sync.QueueOutgoing = function() end
assert(loadfile(ROOT .. "/Services/Sharing.lua"))("NGM", ns)
assert(loadfile(ROOT .. "/Services/HallOfFame.lua"))("NGM", ns)
assert(loadfile(ROOT .. "/Services/BankFame.lua"))("NGM", ns)
local HF, BF = ns.HallOfFame, ns.BankFame
local function check(name, got, want) print(("%-66s %s"):format(name, got == want and "ok" or ("FAIL (got " .. tostring(got) .. ")"))) assert(got == want) end
date, time = os.date, function(t) if t then return os.time(t) end return NOW end
HF.LAUNCH_MONTH = 0
-- NOW is 15 Jan 2027, so 500 hours ago is December, 10 hours ago is January
local DEC, JAN = 500, 10

-- entry helper: oldest-first list of { sig, age, donor, g|i }
local function money(kind, name, copper, age) return { sig = kind .. "|" .. name .. "|" .. copper, age = age, donor = kind == "deposit" and (name .. "-R") or nil, g = kind == "deposit" and copper or nil } end
local function item(kind, name, id, n, age) return { sig = kind .. "|" .. name .. "|" .. id .. "|" .. n, age = age, donor = kind == "deposit" and (name .. "-R") or nil, i = kind == "deposit" and n or nil } end

-- which end the game lists first is read from the ages
local a, b = money("deposit", "A", 1, 5), money("deposit", "B", 2, 1)
check("newest first is turned around", BF.Order({ b, a })[1] == a, true)
check("oldest first is kept", BF.Order({ a, b })[1] == a, true)

-- lining up a read against the last one
local function sigs(list) local t = {} for i, e in ipairs(list) do t[i] = e.sig end return t end
local l1 = { money("deposit", "A", 100, 9), money("deposit", "B", 200, 8), money("deposit", "A", 100, 7) }
check("an unchanged log has nothing new", #BF.NewEntries(sigs(l1), l1, 1), 0)
local l2 = { l1[2], l1[3], money("deposit", "C", 300, 1) }
check("a window that slid: only the newest entry is new", #BF.NewEntries(sigs(l1), l2, 5), 1)
check("and it is the right one", BF.NewEntries(sigs(l1), l2, 5)[1].donor, "C-R")
local same = { money("deposit", "A", 100, 9), money("deposit", "A", 100, 8) }
local more = { same[1], same[2], money("deposit", "A", 100, 1) }
check("identical deposits in a row stay separate", #BF.NewEntries(sigs(same), more, 5), 1)
local rolled = { money("deposit", "X", 5, 2), money("deposit", "Y", 6, 1) }
check("no overlap: only what is younger than the gap since the last read counts", #BF.NewEntries(sigs(l1), rolled, 3), 2)
check("no overlap and an old entry is not counted", #BF.NewEntries(sigs(l1), { money("deposit", "X", 5, 90) }, 3), 0)
check("a first read counts everything", #BF.NewEntries(nil, l1, 0), 3)

-- the tally, by month
guild.bankFame = nil
local log = { money("deposit", "Big Main", 50000, DEC), money("withdraw", "Big Main", 99999, DEC), money("deposit", "Big Alt", 20000, JAN), money("repair", "No Addon", 1000, JAN) }
check("the money log counts deposits only", BF:Ingest("money", log), 2)
local t = BF:Totals(202701)
check("Big Main: 5 gold in all time", t["Big Main-R"][1], 50000)
check("not this month", t["Big Main-R"][2], 0)
check("but last month", t["Big Main-R"][3], 50000)
check("Big Alt this month", t["Big Alt-R"][2], 20000)
check("repairs and withdrawals aren't donations", t["No Addon-R"] == nil, true)
check("reading the same log again adds nothing", BF:Ingest("money", log), 0)
local log2 = { log[1], log[2], log[3], log[4], money("deposit", "Big Main", 10000, 1) }
check("a new deposit is added once", BF:Ingest("money", log2), 1)
check("and again, nothing", BF:Ingest("money", log2), 0)
check("all time grew", BF:Totals(202701)["Big Main-R"][1], 60000)

-- items: any tab, deposits only, raw count
BF:Ingest("t1", { item("deposit", "Big Main", 2589, 20, JAN), item("withdraw", "Big Alt", 2589, 5, JAN), item("move", "Big Alt", 2589, 7, JAN) })
BF:Ingest("t2", { item("deposit", "Big Main", 4306, 3, JAN), item("deposit", "Big Alt", 4306, 2, DEC) })
t = BF:Totals(202701)
check("items from two tabs add up", t["Big Main-R"][4], 23)
check("this month", t["Big Main-R"][5], 23)
check("alt's December deposit is last month", t["Big Alt-R"][6], 2)

-- the shared record
local v = BF.Encode(202701, t)
local d = BF.Decode(v)
check("the record round-trips", d.month == 202701 and d.donors["Big Main-R"][1] == 60000 and d.donors["Big Main-R"][4] == 23, true)
check("a bad version is ignored", BF.Decode("9;202701;A~1"), nil)
guild.sync.guild["BH:Me Self-R"] = nil
check("publishing writes it", BF:Publish(), true)
local mine = ns.Sync:Value("BH:Me Self-R")
check("it is what Encode makes", mine, v)
check("publishing again changes nothing", BF:Publish(), false)

-- another copy saw less of Big Main, more of Big Alt: the higher number per person wins
ns.Sync:Set("BH:Big Main-R", BF.Encode(202701, { ["Big Main-R"] = { 30000, 0, 30000, 0, 0, 0 }, ["Big Alt-R"] = { 90000, 90000, 0, 0, 0, 0 } }), { force = true, author = "Big Main-R" })
local all = BF:Boards("all", 202701)
check("Big Main: the higher of two copies", all["Big Main-R"].gold, 60000)
check("Big Alt: the other copy knew more", all["Big Alt-R"].gold, 90000)
check("this month", BF:Boards("month", 202701)["Big Alt-R"].gold, 90000)
check("last month", BF:Boards("last", 202701)["Big Main-R"].gold, 50000)
check("a month later, January is last month", BF:Boards("last", 202702)["Big Alt-R"].gold, 90000)
check("and this month is empty", next(BF:Boards("month", 202702)) == nil or BF:Boards("month", 202702)["Big Alt-R"].gold == 0, true)

-- the two cards on the Hall of Fame boards: a main and its alt add up
local ob = HF:OwnBoards("all", 202701)
local function top(key) return ob.boards[key][1] end
check("gold board: Big Main and Big Alt are one person", top("bankgold").key, "Big Main-R")
check("their gold added up (60000 + 90000)", top("bankgold").n, 150000)
check("items board", top("bankitems").n, 23 + 2)
check("gold shows as gold", HF.Format(HF.BY_KEY.bankgold, 150000), "15 g")
check("a big number has commas", HF.Format(HF.BY_KEY.bankgold, 12345670000), "1,234,567 g")
check("items show as a count", HF.Format(HF.BY_KEY.bankitems, 1234), "1,234")
check("both cards are on by default", HF.On("bankgold") and HF.On("bankitems"), true)
check("both can win champion titles", HF.BY_KEY.bankgold.noChampion == nil and HF.BY_KEY.bankitems.noChampion == nil, true)
-- the Guild Bank setting hides both cards (even with their switch on), and they come back with it
do
  local saved = ns.Bank
  ns.Bank = { On = function() return false end }
  check("bank off: Gold donated is hidden", HF.On("bankgold"), false)
  check("bank off: Items donated is hidden", HF.On("bankitems"), false)
  check("bank off: their switch is still on", HF.Switch("bankgold") and HF.Switch("bankitems"), true)
  local shown = false
  for _, c in ipairs(HF:Cards()) do if c.key == "bankgold" or c.key == "bankitems" then shown = true end end
  check("bank off: neither is in the cards list", shown, false)
  check("bank off: other cards are untouched", HF.On("quests"), true)
  ns.Bank = { On = function() return true end }
  check("bank on: both show again", HF.On("bankgold") and HF.On("bankitems"), true)
  ns.Bank = saved
end

-- officers can leave someone out, as on every card
ns.Sync:Set("HX:Big Alt-R", "1", { force = true, author = "Gm Boss-R" })
ob = HF:OwnBoards("all", 202701)
check("a hidden person is left off the bank cards too", #ob.boards.bankgold, 0)

-- a big guild: the record stays under the size limit and keeps the biggest donors
do
  local big = {}
  for i = 1, 400 do big[("Donor%03d-Realm"):format(i)] = { i * 10000, i * 100, 0, i, i, 0 } end
  local s = BF.Encode(202701, big)
  check("a record for 400 donors fits in the limit", #s <= 3600, true)
  check("it passes the record check", ns.Sync.ValidValue("BH", s), true)
  local dd = BF.Decode(s)
  check("the biggest donor is kept", dd.donors["Donor400-Realm"] ~= nil, true)
  check("the smallest is left out", dd.donors["Donor001-Realm"], nil)
end
check("a record from another version is refused", ns.Sync.ValidValue("BH", "2;202701;A~1"), false)

print("OK")
