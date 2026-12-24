-- Test: rank tools (3.5): finding a guildmate by a typed name. WoW: Forever
-- names have two parts: both always work, the first alone only when unique.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
local function m(full) return { full = full, short = full:gsub("%-.*", ""), guid = "Player-1-" .. full } end
ns.Roster = { members = { m("Brindle Oak"), m("Marc Priest"), m("Marc Stone"), m("Grud Sama-Realm") }, byName = {} }
assert(loadfile(ROOT .. "/Services/RankTools.lua"))("NGM", ns)
local RT = ns.RankTools
assert(RT:Find("Brindle Oak").full == "Brindle Oak", "both names")
assert(RT:Find("  brindle   OAK ").full == "Brindle Oak", "any case, extra spaces")
assert(RT:Find("Brindle").full == "Brindle Oak", "first name alone when unique")
assert(RT:Find("Marc") == nil, "two Marcs: both names needed")
assert(RT:Find("Marc Stone").full == "Marc Stone")
assert(RT:Find("Grud Sama").full == "Grud Sama-Realm", "a realm tag doesn't matter")
assert(RT:Find("Oak") == nil and RT:Find("") == nil, "a second name alone isn't enough")
-- macro lines: one /gdemote per step down, one /gpromote per step up, two-part names whole
local L = RT.Lines("Brindle Oak", 3, 5)
assert(#L == 2 and L[1] == "/gdemote Brindle Oak", L[1])
L = RT.Lines("Brindle Oak", 5, 4)
assert(#L == 1 and L[1] == "/gpromote Brindle Oak")
assert(#RT.Lines("X Y", 4, 4) == 0)
SLASH_GUILD_PROMOTE1 = "/gbefoerdern"
assert(RT.Lines("X Y", 5, 4)[1] == "/gbefoerdern X Y", "the game's own (localized) word")

-- 3.5 engine: rules, batches, what the rules say
function ns.Split(str, sep) local t = {} for x in (str .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = x end return t end
-- records, as the guild's store holds them
local store, peonOwn, NOW = {}, {}, 1800000000
local mayUse, peonGuild, isGM = true, false, true
ns.Sync = {
  Store = function() return store end, PeonOwn = function() return peonOwn end,
  Plan = function(_, k) return store[k] or peonOwn[k] end, Get = function(_, k) return store[k] end,
  Set = function(_, k, v) store[k] = { v = v, t = NOW } return true end,
  Base36 = function(n) return tostring(n) end, PeonGuild = function() return peonGuild end,
}
local mains = {}
ns.DB = { IsGuildMaster = function() return isGM end, Now = function() return NOW end, HasPerm = function(_, k) return k == "ranktools" and mayUse end,
  RootOf = function(_, full) return mains[full] or full end,
  GuildRanks = function() local r = {} for i = 0, 7 do r[#r + 1] = { index = i, name = "R" .. i } end return r end }
ns.PlayerFullName = function() return "Gm Boss" end
ns.ChatName = function(full) return full end
local function mem(full, rank, level, lastOnline)
  return { full = full, short = full, rankIndex = rank, rank = "R" .. rank, level = level or 60, online = false, lastOnline = lastOnline or 0 }
end
ns.Roster.members = { mem("Gm Boss", 0), mem("Mira Officer", 1), mem("Vic Raider", 3), mem("Ann Member", 5, 30), mem("Pip Alt", 4, 20),
  mem("Olly Alt", 4, 20), mem("Newbie Trial", 6, 12), mem("Quiet Guy", 5, 60, 24 * 40), mem("Twin Alt", 6, 60) }
ns.Roster.byName = {}
for _, e in ipairs(ns.Roster.members) do ns.Roster.byName[e.full] = e end
mains["Pip Alt"] = "Vic Raider"   -- a raider's alt
mains["Twin Alt"] = "Vic Raider"  -- an alt that the member rule 6 -> 4 also matches
mains["Olly Alt"] = "Mira Officer" -- an officer's alt

-- encode/decode both kinds, as NGM Peon writes them
assert(RT.EncodeRule({ kind = "members", from = 6, to = 5, days = 14, level = nil, hours = nil, link = false }) == "m;6;5;14;;;0")
assert(RT.DecodeRule("x", "a;1;1;7").kind == "alts" and RT.DecodeRule("x", "a;2;1;7") == nil, "ranks highest first")
assert(RT.DecodeRule("x", "m;5;6;;;;0") == nil, "members rules only promote")
assert(RT.DecodeRule("x", "a;1;1;0") == nil, "never to the Guild Master's rank")

-- writing rules and settings is the Guild Master's (3.6.8), even for a rank with the rank tools row
mayUse, isGM = true, false
assert(RT:AddRule({ kind = "alts", hi = 2, lo = 4, to = 7 }) == nil and next(store) == nil)
mayUse, isGM = true, true
assert(RT:AddRule({ kind = "members", from = 6, to = 5, level = 10, link = false }))
assert(RT:AddRule({ kind = "alts", hi = 2, lo = 4, to = 7 }))      -- alts of raiders etc. -> 7
assert(RT:AddRule({ kind = "alts", hi = 1, lo = 1, to = 2 }))      -- officers' alts -> 2
assert(RT:AddRule({ kind = "members", from = 6, to = 4, level = 10, link = false }), "replaces the rank-6 rule")
local n6 = 0
for _, r in ipairs(RT:Rules()) do if r.kind == "members" and r.from == 6 then n6 = n6 + 1; assert(r.to == 4) end end
assert(n6 == 1, "one rule per starting rank")
-- off: no suggestions
local ev = RT:Evaluate(NOW)
assert(#ev.suggestions == 0)
assert(RT:SaveSettings(true, 30))
ev = RT:Evaluate(NOW)
local by = {}
for _, s in ipairs(ev.suggestions) do by[s.e.full] = s end
assert(by["Newbie Trial"] and by["Newbie Trial"].to == 4, "level rule")
assert(by["Pip Alt"] and by["Pip Alt"].to == 7, "raider's alt")
assert(by["Olly Alt"] and by["Olly Alt"].to == 2, "officer's alt")
assert(not by["Gm Boss"] and not by["Vic Raider"], "mains stay")
assert(by["Twin Alt"] and by["Twin Alt"].to == 7, "an alt goes by the alt rule, not the member rule (3.6.20)")
-- quiet without NGM Peon: the game's last online
assert(#ev.notices == 1 and ev.notices[1].e.full == "Quiet Guy" and ev.notices[1].days == 40)
assert(RT.NoticeLine(ev.notices[1]) == "Quiet Guy (R5) hasn't been active in game or on Discord for 40 days.")
-- keep as is: skipped
assert(RT:SetKept("Pip Alt", true))
by = {}
for _, s in ipairs(RT:Evaluate(NOW).suggestions) do by[s.e.full] = s end
assert(not by["Pip Alt"], "kept as is")
-- with NGM Peon: quiet comes from NGM Peon (game and Discord), and rules only it can judge
peonGuild = true
-- before NGM Peon sends any notices (its 3.5 not deployed): the game's own last online
ev = RT:Evaluate(NOW)
assert(#ev.notices == 1 and ev.notices[1].e.full == "Quiet Guy", "falls back to the game")
peonOwn["AN:Ann Member"] = { v = "r;4" }
peonOwn["AN:Vic Raider"] = { v = "q;20" }
assert(RT:AddRule({ kind = "members", from = 5, to = 4, hours = 5, link = true }))
ev = RT:Evaluate(NOW)
by = {}
for _, s in ipairs(ev.suggestions) do by[s.e.full] = s end
assert(by["Ann Member"] and by["Ann Member"].to == 4, "NGM Peon's judgment for hours/linked rules")
assert(not by["Quiet Guy"], "Quiet Guy has no notice from NGM Peon: not suggested")
assert(#ev.notices == 1 and ev.notices[1].e.full == "Vic Raider", "quiet from NGM Peon")

-- lines: one step each, only members below my rank, batches of 10 and 255 bytes
local lines, skipped = RT:LinesFor({ { e = ns.Roster.byName["Pip Alt"], to = 7 }, { e = ns.Roster.byName["Gm Boss"], to = 1 } })
assert(#lines == 3 and lines[1] == "/gdemote Pip Alt" and skipped == 1)
local q = {}
for i = 1, 23 do q[i] = "/gpromote Somebody Name" .. i end
local b1 = RT.TakeBatch(q)
assert(#b1 == 10 and #q == 13, "10 a click")
-- one line per member a click (several promotes for one person at once lose steps)
local same = { "/gpromote Marc Druid", "/gpromote Marc Druid", "/gpromote Brindle Oak", "/gpromote Marc Druid" }
local c1 = RT.TakeBatch(same)
assert(#c1 == 2 and c1[1] == "/gpromote Marc Druid" and c1[2] == "/gpromote Brindle Oak", table.concat(c1, "|"))
assert(#same == 2 and same[1] == "/gpromote Marc Druid", "the rest wait for the next clicks")
assert(#RT.TakeBatch(same) == 1 and #RT.TakeBatch(same) == 1 and #same == 0)
local long = {}
for i = 1, 10 do long[i] = "/gpromote " .. string.rep("x", 40) .. i end
local b2 = RT.TakeBatch(long)
assert(#table.concat(b2, "\n") <= 255 and #b2 < 10, "fewer when long names would pass 255")
print("OK")
