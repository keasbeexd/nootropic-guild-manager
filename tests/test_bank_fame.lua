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
function ns.ShortName(n) return (n:gsub("%-.*", "")) end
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

-- entries as the readers make them: { kind, who, tab (0 = money), what, n, age }
local K = BF.KINDS
local function money(kind, name, copper, age) return { kind = K[kind], who = name .. "-R", tab = 0, what = 0, n = copper, age = age } end
local function item(kind, name, id, n, age, tab) return { kind = K[kind], who = name .. "-R", tab = tab or 1, what = id, n = n, age = age } end

-- merging: the same entry again, or seen an hour later by another copy, is the same entry
local function ent(who, n, t, kind) return { t = t, kind = kind or "d", tab = 0, who = who, what = 0, n = n } end
local held = { ent("A-R", 100, NOW) }
check("the same entry is not added", #BF.Merge(held, { ent("A-R", 100, NOW + 3600) }), 0)
check("another amount is", #BF.Merge(held, { ent("A-R", 200, NOW) }), 1)
check("the same far apart in time is another entry", #BF.Merge(held, { ent("A-R", 100, NOW - 86400) }), 1)
check("two identical entries one copy saw stay two", #BF.Merge({}, { ent("A-R", 5, NOW), ent("A-R", 5, NOW) }), 2)
local two = { ent("A-R", 5, NOW), ent("A-R", 5, NOW) }
check("and another copy's two match them", #BF.Merge(two, { ent("A-R", 5, NOW + 600), ent("A-R", 5, NOW + 600) }), 0)
check("a third is new", #BF.Merge(two, { ent("A-R", 5, NOW), ent("A-R", 5, NOW), ent("A-R", 5, NOW) }), 1)

-- the first read with 3.6.5 is not counted twice: the totals already hold it
guild.bankFame = { tally = { ["Big Main-R"] = { [202612] = { g = 50000, i = 0 } } } }
local log = { money("deposit", "Big Main", 50000, DEC), money("withdraw", "Big Main", 99999, DEC), money("deposit", "Big Alt", 20000, JAN), money("repair", "No Addon", 1000, JAN) }
check("the first read keeps every entry", BF:Ingest("money", log, NOW, true), 4)
local t = BF:Totals(202701)
check("old entries are not added to what the totals hold", t["Big Main-R"][1], 50000)
check("the old totals still show last month", t["Big Main-R"][3], 50000)
check("an old entry is not counted again", t["Big Alt-R"], nil)
guild.bankFame = nil

-- the tally, by month
check("the money log keeps every kind", BF:Ingest("money", log), 4)
t = BF:Totals(202701)
check("Big Main: 5 gold in all time", t["Big Main-R"][1], 50000)
check("not this month", t["Big Main-R"][2], 0)
check("but last month", t["Big Main-R"][3], 50000)
check("Big Alt this month", t["Big Alt-R"][2], 20000)
check("repairs and withdrawals aren't donations", t["No Addon-R"] == nil, true)
check("reading the same log again adds nothing", BF:Ingest("money", log), 0)
check("an hour later the same entries are the same", BF:Ingest("money", (function() local l = {} for i, e in ipairs(log) do l[i] = { kind = e.kind, who = e.who, tab = e.tab, what = e.what, n = e.n, age = e.age + 1 } end return l end)(), NOW + 3600), 0)
local log2 = { log[1], log[2], log[3], log[4], money("deposit", "Big Main", 10000, 1) }
check("a new deposit is added once", BF:Ingest("money", log2), 1)
check("and again, nothing", BF:Ingest("money", log2), 0)
check("all time grew", BF:Totals(202701)["Big Main-R"][1], 60000)

-- items: any tab, deposits only, raw count
BF:Ingest("t1", { item("deposit", "Big Main", 2589, 20, JAN), item("withdraw", "Big Alt", 2589, 5, JAN), item("move", "Big Alt", 2589, 7, JAN) })
BF:Ingest("t2", { item("deposit", "Big Main", 4306, 3, JAN, 2), item("deposit", "Big Alt", 4306, 2, DEC, 2) })
t = BF:Totals(202701)
check("items from two tabs add up", t["Big Main-R"][4], 23)
check("this month", t["Big Main-R"][5], 23)
check("alt's December deposit is last month", t["Big Alt-R"][6], 2)

-- sharing the entries: another copy's record fills in what this one never saw
local mineLog = BF.EncodeLog(guild.bankFame.entries)
check("the log record passes the record check", ns.Sync.ValidValue("BL", mineLog), true)
check("and round-trips", #BF.DecodeLog(mineLog), #guild.bankFame.entries)
local theirs = { { t = NOW - 3 * 3600, kind = "d", tab = 0, who = "No Addon-R", what = 0, n = 7000 }, { t = NOW - 2 * 3600, kind = "w", tab = 1, who = "No Addon-R", what = 2589, n = 4 } }
ns.Sync:Set("BL:Big Main-R", BF.EncodeLog(theirs), { force = true, author = "Big Main-R" })
BF.dirty = false
check("receiving adds only what is new", BF:Receive(), 2)
check("a copy that hasn't read the bank passes nothing on", BF.dirty, false)
BF.session.reads = 1
BF.taken = {}
ns.Sync:Set("BL:Big Main-R", BF.EncodeLog({ theirs[1], theirs[2], { t = NOW - 3600, kind = "d", tab = 0, who = "No Addon-R", what = 0, n = 1 } }), { force = true, author = "Big Main-R" })
check("a copy that has read it takes in the next one", BF:Receive(), 1)
check("and passes it on", BF.dirty, true)
BF.session.reads = 0
check("receiving again adds nothing", BF:Receive(), 0)
check("their deposit counts toward the totals", BF:Totals(202701)["No Addon-R"][1], 7001)
check("a withdrawal does not", BF:Totals(202701)["No Addon-R"][4], 0)
check("the Audit lists every kept entry", #BF:Entries(), #guild.bankFame.entries)
check("a line says what happened", BF.Describe(theirs[2]):find("withdrew 4x", 1, true) ~= nil, true)

-- aging out folds deposits into the totals for good
local before = BF:Totals(202701)["Big Main-R"][1]
check("entries older than the Audit keeps are dropped", BF:Prune(NOW + 400 * 86400) > 0, true)
check("their entries are gone", #BF:Entries(), 0)
check("and the totals are the same", BF:Totals(202701)["Big Main-R"][1], before)
guild.sync.guild["BL:Big Main-R"] = nil
guild.bankFame.entries = {}
-- put the entries of the later checks back: the rest of the file reads the totals only

-- the shared record
t = BF:Totals(202701)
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
check("a hidden person is left off the bank cards too", #ob.boards.bankgold == 1 and ob.boards.bankgold[1].key == "No Addon-R", true)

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


-- /ngm bankdebug (3.6.6): a read from fake game functions, then the report
do
  guild.bankFame = nil
  local money = { { "deposit", "Secret Donor-R", 100, 0, 0, 0, 1 }, { "depositSummary", nil, 5, 0, 0, 0, 2 }, { "repair", "Other Guy-R", 50, 0, 0, 0, 3 } }
  local tabs = { [1] = { { "deposit", "Secret Donor-R", "|cff|Hitem:19019::::|h[Sword]|h|r", 3, 0, 0, 0, 0, 0, 1 } } }
  GetNumGuildBankMoneyTransactions = function() return #money end
  GetGuildBankMoneyTransaction = function(i) return unpack(money[i]) end
  GetNumGuildBankTransactions = function(t) return #(tabs[t] or {}) end
  GetGuildBankTransaction = function(t, i) return unpack(tabs[t][i]) end
  GetNumGuildBankTabs = function() return 1 end
  GetGuildBankTabInfo = function() return "Tab", "icon", true end
  QueryGuildBankLog = function() end
  C_CurrencyInfo = { GetCoinTextureString = function(c) return c .. "c" end }
  BF:ReadAll()
  BF:Publish()
  local r = BF:Report(true)
  check("the report says it is live", r:find("live read just now", 1, true) ~= nil, true)
  check("it counts the money log's kinds", r:find("Money log: game says 3 entries, countable 2, unknown kind 1", 1, true) ~= nil, true)
  check("it counts the tab's log", r:find("Tab 1 log: game says 1 entries, countable 1", 1, true) ~= nil, true)
  check("the first read's entries are not counted again", r:find("counted 0, from the first read 2", 1, true) ~= nil, true)
  check("so nothing is shared yet, and it says so", r:find("no donation record: no deposit counted yet", 1, true) ~= nil, true)
  -- a deposit after that is counted and shared
  table.insert(money, 1, { "deposit", "Secret Donor-R", 100, 0, 0, 0, 0 })
  BF:ReadAll()
  BF:Publish()
  r = BF:Report(true)
  check("it says what was sent", r:find("donation record written", 1, true) ~= nil, true)
  check("it holds no names", r:find("Secret Donor", 1, true) == nil and r:find("Other Guy", 1, true) == nil, true)
  check("no functions missing", r:find("Game functions missing: none", 1, true) ~= nil, true)
  check("coin text uses the C_CurrencyInfo function", ns.CoinText(12345), "12345c")
  -- 3.6.9: a client without the global or the namespaced function must not break the Stock view (#137)
  C_CurrencyInfo, GetCoinTextureString = nil, nil
  check("coin text falls back to plain text", ns.CoinText(123456), "12g 34s 56c")
  check("the report says the coin function is missing", BF:Report(true):find("GetCoinTextureString (shown as plain text)", 1, true) ~= nil, true)
  -- without the bank open and without a read
  guild.bankFame = nil
  local r2 = BF:Report(false)
  check("it says nothing was read", r2:find("Nothing read yet", 1, true) ~= nil, true)
  check("it says how to get a live read", r2:find("open it and type this again", 1, true) ~= nil, true)
  -- missing game functions are named
  GetNumGuildBankMoneyTransactions = nil
  check("a missing function is named", BF:Report(false):find("GetNumGuildBankMoneyTransactions", 1, true) ~= nil, true)
end
-- the bank opening without GUILDBANKFRAME_OPENED (3.6.6 report): the window and the interaction event are enough
do
  BF.open = false
  BF.session.via = nil
  GuildBankFrame = { IsShown = function() return true end }
  check("a shown bank window counts as open", BF:IsOpen(), true)
  check("and the report says which signal told it", BF:Report(false):find("window 1", 1, true) ~= nil, true)
  BF:Closed("window")
  check("closing from the window closes it", BF.open, false)
  BF:Opened("interaction")
  BF:Opened("event")
  check("the first signal wins, the second is only counted", BF.session.opened >= 1 and BF.open, true)
  BF:Closed("interaction")
  GuildBankFrame = nil
end
print("OK")
