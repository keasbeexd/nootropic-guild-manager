-- Test: Hall of Fame: reading statistics, monthly snapshots across month
-- changes, the shared record, periods as of a later month, turning sharing
-- off, and the leaderboards (alts always added up under their main).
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
assert(loadfile(ROOT .. "/UI/HallOfFameView.lua"))("NGM", ns)
local HF, HV = ns.HallOfFame, ns.HallOfFameView

-- parsing what GetStatistic returns
assert(HF.Parse("1,234") == 1234 and HF.Parse("--") == nil and HF.Parse("7") == 7)
assert(HF.Parse("12|TInterface\\MoneyFrame\\UI-GoldIcon:0|t") == nil, "money is ignored")
assert(HF.Parse("282 (Humanoid)") == 282)
assert(HF.PrevMonth(202601) == 202512 and HF.PrevMonth(202611) == 202610)

-- WoW: Forever's launch month counts from zero, not from the first read
do
  local st = {}
  local this = HF.Advance(st, { quests = 300 }, 202611)
  assert(this.quests == 300, "November: everything so far")
  this = HF.Advance(st, { quests = 340 }, 202611)
  assert(this.quests == 340)
  local dec, nov = HF.Advance(st, { quests = 360 }, 202612)
  assert(next(dec) == nil and nov.quests == 360 and st.lastMonth == 202611, "December: November is all of it")
  dec = HF.Advance(st, { quests = 375 }, 202612)
  assert(dec.quests == 15, "December counts from its own first read")
  local old = { month = 202611, base = { quests = 280 } } -- a base saved before this fix
  assert(HF.Advance(old, { quests = 300 }, 202611).quests == 300, "an older November base is dropped")
end
-- the rest: any month after the launch
HF.LAUNCH_MONTH = 0

-- your own statistics
local stats = { [98] = "100", [60] = "10", [1197] = "1,000", [15031] = "2", [1098] = "3" }
GetStatistic = function(id) return stats[id] or "--" end
local month = 202611
local realMonth = HF.Month
HF.Month = function() return month end
HF:Publish()
local r = HF.Decode(ns.Sync:Value("HF:Me Self-R"))
print("all", r.all.quests, r.all.kills, r.all.bosses, "this month", r.this.quests)
assert(r.all.quests == 100 and r.all.kills == 1000 and r.all.bosses == 5 and r.all.deaths == 10)
assert(next(r.this) == nil, "first read: nothing this month yet")

-- more play the same month
stats[98], stats[60] = "130", "12"
HF:Publish()
r = HF.Decode(ns.Sync:Value("HF:Me Self-R"))
assert(r.this.quests == 30 and r.this.deaths == 2)

-- next month: last month kept, this month starts over
month = 202612
stats[98] = "150"
HF:Publish()
r = HF.Decode(ns.Sync:Value("HF:Me Self-R"))
print("december", r.this.quests, "november", r.last.quests, r.lastMonth)
assert(r.last.quests == 50 and r.lastMonth == 202611 and next(r.this) == nil)
stats[98] = "160"
HF:Publish()
assert(HF:For("Me Self-R", "month").quests == 10)
assert(HF:For("Me Self-R", "last").quests == 50)

-- read in January from that December record: December becomes "last month"
assert(HF:For("Me Self-R", "last", 202701).quests == 10)
assert(next(HF:For("Me Self-R", "month", 202701)) == nil)
assert(next(HF:For("Me Self-R", "last", 202702)) == nil)

-- skipping a month: no "last month"
month = 202702
HF:Publish()
r = HF.Decode(ns.Sync:Value("HF:Me Self-R"))
assert(r.lastMonth == 0 and next(r.last) == nil)

-- a statistic the game reset doesn't go negative
stats[98] = "5"
HF:Publish()
assert((HF:For("Me Self-R", "month").quests or 0) == 0)

-- guildmates' records
month = 202702
local function put(full, all, this)
  guild.sync.guild["HF:" .. full] = { v = HF.Encode(202702, all, this, 0, {}), t = 1, a = full }
end
put("Big Main-R", { quests = 300, deaths = 5 }, { quests = 20 })
put("Big Alt-R", { quests = 50, deaths = 40, hugs = 3 }, {})

local b = HV:Boards()
print("sharing", b.sharing, "of", b.people, "top quests", b.boards.quests[1].e.short, b.boards.quests[1].n)
assert(b.people == 3 and b.sharing == 2, "No Addon counted, not sharing")
assert(b.boards.quests[1].e.short == "Big Main" and b.boards.quests[1].n == 350, "alt added to main")
assert(b.boards.deaths[1].n == 45 and b.boards.hugs[1].n == 3)
assert(b.mine == "Me Self-R" and b.totals.quests == 355)


settings.hofPeriod = "month"
b = HV:Boards()
assert(#b.boards.quests == 1 and b.boards.quests[1].n == 20)
settings.hofPeriod = nil

-- statistics are public (Blizzard): always shared, no switch
ns.Sharing:Set("stats", false)
assert(ns.Sharing:Get("stats") == true, "no switch for statistics")

assert(HV.Number(1234567) == "1,234,567" and HV.Number(12) == "12" and HV.Number(123) == "123")

-- A guild using NGM Peon shows NGM Peon's boards (Blizzard's numbers for
-- everyone), shared by an officer as HB:<period>
local hb = "202611;quests:No Addon-R~2s,Big Main-R~1c/kills:Gone Player~a/_t:quests~5s,kills~a,bosses~0,deaths~0"
local d = HF.DecodePeon(hb)
assert(d.month == 202611 and #d.boards.quests == 2 and d.boards.quests[1].n == 100 and d.totals.quests == 208)
assert(HF.DecodePeon("nope") == nil)
assert(ns.Sync.ValidValue("HB", hb) and not ns.Sync.ValidValue("HB", "x;y") and not ns.Sync.ValidValue("HB", "202611;a\tb"))
local realValue, realGet = ns.Sync.Value, ns.Sync.Get
ns.Sync.Value = function(self, k) if k == "GS:peon" then return "1" end return realValue(self, k) end
ns.Sync.Get = function(self, k) if k == "HB:all" or k == "HB:month" then return { v = hb, t = NOW - 3600 } end return realGet(self, k) end
local pb = HF:Boards("all", 202611)
assert(pb.peon and pb.peon.at == NOW - 3600 and pb.noAddon == 0)
assert(pb.boards.quests[1].e.full == "No Addon-R" and pb.boards.quests[1].n == 100, "people without the addon are on NGM Peon's boards")
assert(pb.boards.quests[2].key == "Big Main-R" and pb.boards.kills[1].e.short == "Gone Player", "someone not in the roster still shows by name")
assert(pb.totals.quests == 208)
-- "this month" worked out in an earlier month: the addon's own boards show instead
assert(HF:Boards("month", 202612).peon == nil)
assert(HF:Boards("last", 202611).peon == nil, "no last-month board brought in: the addon's own")
-- without NGM Peon crowning: the addon's own, always
ns.Sync.Value = realValue
assert(HF:Boards("all", 202611).peon == nil)
ns.Sync.Get = realGet

-- The launch month comes from all time, whatever the member's copy said
-- (copies before 3.0.8 counted it from when they were installed)
do
  HF.LAUNCH_MONTH = 202611
  local saved = guild.sync.guild["HF:Big Main-R"]
  guild.sync.guild["HF:Big Main-R"] = { v = HF.Encode(202611, { quests = 300 }, { quests = 40 }, 0, {}), t = 1, a = "Big Main-R" }
  assert(HF:For("Big Main-R", "month", 202611).quests == 300, "November is all of it")
  assert(HF:For("Big Main-R", "last", 202612).quests == 300, "a November record read in December")
  guild.sync.guild["HF:Big Main-R"].v = HF.Encode(202612, { quests = 500 }, { quests = 40 }, 202611, { quests = 100 })
  assert(HF:For("Big Main-R", "last", 202612).quests == 460, "November: all time less December")
  assert(HF:For("Big Main-R", "month", 202612).quests == 40)
  guild.sync.guild["HF:Big Main-R"] = saved
  HF.LAUNCH_MONTH = 0
end

-- One board for everyone, without NGM Peon: officers' copies share it
local officer = false
ns.IsOfficer = function() return officer end
assert(HF:ShareBoards() == 0, "members don't share boards")
assert(HF:Boards("all", month).shared == nil, "nothing shared yet: your own")
officer = true
assert(HF:ShareBoards() == 2, "all time and this month (nobody has numbers for last month)")
local sb = HF:Boards("all", month)
assert(sb.shared and sb.shared.by == "Me Self-R" and sb.shared.at == NOW)
assert(sb.boards.quests[1].key == "Big Main-R" and sb.boards.quests[1].n == 350, "alt still added to main")
assert(sb.sharing == 2 and sb.people == 3 and sb.noAddon == HF:OwnBoards("all", month).noAddon)
assert(HF:Boards("month", month).boards.quests[1].n == 20)
assert(HF:ShareBoards() == 0, "nothing changed: nothing sent")
-- an officer's copy missing a record can't lower the board: the higher number wins
local savedAlt = guild.sync.guild["HF:Big Alt-R"]
guild.sync.guild["HF:Big Alt-R"] = nil
assert(HF:OwnBoards("all", month).boards.quests[1].n == 300)
assert(HF:ShareBoards() == 0 and HF:Boards("all", month).boards.quests[1].n == 350)
-- the guild totals too: two officers missing different records add up to
-- the full total (this copy lacks Big Alt's 50, the shared one lacks the rest)
local ownTotal = HF:OwnBoards("all", month).totals.quests
local merged = HF:MergedBoards("all", month, { boards = { quests = { { name = "Big Main-R", n = 350 } } }, totals = { quests = 350 } })
assert(merged.totals.quests == ownTotal + 50, merged.totals.quests)
assert(merged.totals.fish == nil, "nobody fished: no total")
guild.sync.guild["HF:Big Alt-R"] = savedAlt
-- new numbers: everyone keeps seeing the shared board until it's shared again
put("Big Main-R", { quests = 400, deaths = 5 }, { quests = 20 })
assert(HF:Boards("all", month).boards.quests[1].n == 350)
assert(HF:ShareBoards() == 1 and HF:Boards("all", month).boards.quests[1].n == 450)
-- left out by officers: off the shared board as well
guild.sync.guild["HX:Big Main-R"] = { v = "1", t = 1, a = "Me Self-R" }
HF:ShareBoards()
for _, p in ipairs(HF:Boards("all", month).boards.quests) do assert(p.key ~= "Big Main-R", "hidden but shared") end
guild.sync.guild["HX:Big Main-R"] = nil
-- a board from an earlier month isn't shown
assert(HF:Boards("month", 202703).shared == nil)
-- the value fits the sync's limits
assert(ns.Sync.ValidValue("HB", ns.Sync:Value("HB:all")) and #ns.Sync:Value("HB:all") < ns.Sync.MAX_VALUE)
-- a guild using NGM Peon: officers' copies don't share, and an addon board isn't taken for NGM Peon's
ns.Sync.Value = function(self, k) if k == "GS:peon" then return "1" end return realValue(self, k) end
assert(HF:ShareBoards() == 0)
local pb2 = HF:Boards("all", month)
assert(not pb2.peon and not pb2.shared, "the addon's own boards")
ns.Sync.Value = realValue
officer = false

-- 3.4: months follow the guild's time zone (GS:months)
date, time = date or os.date, time or os.time -- the game's globals
HF.Month = realMonth
do
  local realPlan = ns.Sync.Plan
  local months
  ns.Sync.Plan = function(self, k) if k == "GS:months" then return months and { v = months } end return realPlan(self, k) end
  -- New York: November starts 04:00 UTC (summer time), December 05:00 UTC
  local octStart, novStart, decStart, janStart = 1790827200, 1793505600, 1796101200, 1798779600
  local B = ns.Sync.Base36
  months = "202610;" .. table.concat({ B(octStart), B(novStart), B(decStart), B(janStart) }, ",")
  -- 30 November 9 PM in New York is 1 December 02:00 UTC: still November
  local evening = decStart - 3 * 3600
  assert(tonumber(date("!%Y%m", evening)) == 202612)
  assert(HF.Month(evening) == 202611, "still November in the guild's zone")
  assert(HF.Month(decStart) == 202612 and HF.Month(octStart) == 202610)
  -- outside what it covers: UTC, as before
  assert(HF.Month(janStart + 86400) == tonumber(date("!%Y%m", janStart + 86400)))
  assert(HF.Month(octStart - 86400) == 202609)
  -- champions on the 2nd, midnight in the zone
  assert(HF.MonthStart(202612) == decStart and HF.CrownTime(202612) == decStart + 86400)
  assert(HF.MonthStart(202703) == nil and HF.CrownTime(202703) == HF.UTCDay(2027, 3, 2))
  -- nonsense is ignored
  months = "202613;abc"
  assert(HF.DecodeMonths(months) == nil and HF.Month(evening) == 202612)
  assert(HF.DecodeMonths("202610;" .. B(novStart) .. "," .. B(octStart)) == nil, "starts must go up")
  -- the Guild Master's copy writes their clock's months, without NGM Peon
  months = nil
  ns.Sync.Plan = realPlan
  local wrote
  local realSet, realValue2 = ns.Sync.Set, ns.Sync.Value
  ns.Sync.Set = function(_, k, v) wrote = { k, v } return true end
  ns.Sync.Value = function(self, k) if k == "GS:peon" then return nil end return realValue2(self, k) end
  ns.DB.IsGuildMaster = function() return false end
  assert(HF:WriteMonths(NOW) == false and not wrote, "not the Guild Master")
  ns.DB.IsGuildMaster = function() return true end
  assert(HF:WriteMonths(NOW) == true and wrote[1] == "GS:months")
  local d = HF.DecodeMonths(wrote[2])
  assert(d and #d.starts == HF.MONTHS_BACK + HF.MONTHS_AHEAD + 1)
  local here = tonumber(date("%Y%m", NOW))
  assert(d.first == HF.PrevMonth(HF.PrevMonth(here)))
  assert(d.starts[3] == time({ year = math.floor(here / 100), month = here % 100, day = 1, hour = 0, min = 0, sec = 0 }), "this month: midnight on the 1st, their clock")
  -- a guild using NGM Peon: NGM Peon's time zone, the Guild Master's copy stays out
  wrote = nil
  ns.Sync.PeonGuild = function() return true end
  assert(HF:WriteMonths(NOW) == false and not wrote)
  ns.Sync.PeonGuild = nil
  ns.Sync.Set, ns.Sync.Value, ns.DB.IsGuildMaster = realSet, realValue2, nil
end
-- the Guild Master's Hall of Fame rules (3.5.4)
do
  -- a card turned off: not among the cards shown, no title, not counted in Most Champion Wins
  ns.DB.CardOn = function(_, k) return k ~= "deaths" end
  assert(not HF.On("deaths") and HF.On("quests"))
  for _, c in ipairs(HF:Cards()) do assert(c.key ~= "deaths") end
  assert(#HF:Cards() == #HF.STATS - 1)
  guild.sync.guild["HW:202612"] = { v = "deaths=Big Main-R;quests=Big Main-R", t = 1, a = "Ngm Peon" }
  assert(HF:Wins("all", 202702)["Big Main-R"] == 1, "only the quests title counts")
  guild.sync.guild["HW:202612"] = nil
  ns.DB.CardOn = nil

  -- who's on the boards (with NGM Peon; NGM Peon's own boards come filtered,
  -- this is the NGM Addon's fallback)
  local linked = { ["Big Alt-R"] = true }
  ns.Sync.Linked = function(_, f) return linked[f] == true end
  local now = HF.Month()
  local saved = {}
  for _, f in ipairs({ "Big Main-R", "Big Alt-R", "Me Self-R" }) do
    saved[f] = guild.sync.guild["HF:" .. f]
    guild.sync.guild["HF:" .. f] = { v = HF.Encode(now, { quests = 10 }, {}, 0, {}), t = 1, a = f }
  end
  local function names(req, fixed)
    ns.DB.FameRequirement = function() return req, fixed end
    local out = {}
    for _, p in ipairs(HF:OwnBoards("all", now).boards.quests) do out[#out + 1] = p.key end
    table.sort(out)
    return table.concat(out, ",")
  end
  for _, e in ipairs(ns.Roster.members) do e.hasAddon = true end
  local everyone = names("none", false)
  assert(everyone == "Big Main-R,Me Self-R", everyone)
  assert(names("link", false) == "Big Main-R", "linked through the alt: the person counts")
  ns.Roster.byName["Big Main-R"].hasAddon, ns.Roster.byName["Big Alt-R"].hasAddon = false, false
  assert(names("both", false) == "", "linked, but no NGM Addon")
  assert(names("addon", false) == "Me Self-R", "NGM Addon only: linked or not")
  assert(names("addon", true) == everyone, "without NGM Peon: nothing is left out")
  assert(HF:OwnBoards("all", now).left["Big Main-R"] == nil)
  ns.DB.FameRequirement = function() return "both", false end
  assert(HF:OwnBoards("all", now).left["Big Main-R"], "left out: dropped from the shared board too")
  -- the line on top of the page says which (3.5.5)
  ns.DB.FAME_REQUIREMENTS = { { key = "none", label = "No requirements" }, { key = "addon", label = "NGM Addon required" },
    { key = "both", label = "Linking and NGM Addon required" } }
  local line = HV.RequirementText()
  assert(line:find("To be on the boards:", 1, true) and line:find("Linking and NGM Addon required", 1, true) and not line:find("Guild Master", 1, true), line)
  ns.DB.FameRequirement = function() return "addon", true end
  line = HV.RequirementText()
  assert(line:find("NGM Addon required", 1, true) and not line:find("Guild Master", 1, true), "without NGM Peon: fixed, nobody's choice")
  ns.DB.FAME_REQUIREMENTS = nil
  ns.DB.FameRequirement, ns.Sync.Linked = nil, nil
  for f, rec in pairs(saved) do guild.sync.guild["HF:" .. f] = rec end
  for _, e in ipairs(ns.Roster.members) do e.hasAddon = nil end
end
print("OK")
