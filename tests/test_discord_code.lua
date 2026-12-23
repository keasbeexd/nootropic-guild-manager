-- Test: NGM Peon setup code: the addon makes exactly the code NGM Peon expects (reference codes from ngm-hub's formatSetupCode), and only for the Guild Master.
-- Run with tests/run.sh (it passes the repo root as arg[1]).
local ROOT = arg[1]
local ns = {}
ns.GOLD, ns.ORANGE, ns.BLUE = "|cfffabd2f", "|cfffe8019", "|cff83a598" -- Core.lua sets these
assert(loadfile(ROOT .. "/Services/DiscordCode.lua"))("NGM", ns)
local DC = ns.DiscordCode

-- the same inputs ngm-hub's src/setupcode.ts was given
local a = DC:Make("us", "Nootropic", {
    { name = "Guild Master", officer = true, invite = true },
    { name = "Officer", officer = true, invite = true },
    { name = "Recruiter", officer = false, invite = true },
    { name = "Raider", officer = false, invite = false },
    { name = "Offizi\195\168re \226\156\166", officer = false, invite = false },
})
assert(a == "NGM1.dXMKTm9vdHJvcGljCk9JOkd1aWxkIE1hc3RlcgpPSTpPZmZpY2VyCi1JOlJlY3J1aXRlcgotLTpSYWlkZXIKLS06T2ZmaXppw6hyZSDinKY.53821c96", a)
local b = DC:Make("eu", "Dragon's Fury", { { name = "GM", officer = true, invite = true }, { name = "M" } })
assert(b == "NGM1.ZXUKRHJhZ29uJ3MgRnVyeQpPSTpHTQotLTpN.7a0407fb", b)
assert(DC.Adler32("Wikipedia") == "11e60398")
assert(DC.Base64Url("f") == "Zg" and DC.Base64Url("fo") == "Zm8" and DC.Base64Url("foo") == "Zm9v" and DC.Base64Url("\255\254") == "__4")

-- the player's own guild
local gm, region, flags = true, 1, { [1] = { officer = true, invite = true }, [2] = { officer = false, invite = false } }
GetGuildInfo = function() return "Nootropic" end
GetCurrentRegion = function() return region end
ns.DB = { IsGuildMaster = function() return gm end,
  GuildRanks = function() return { { index = 0, name = "Guild Master" }, { index = 1, name = "Officer" }, { index = 2, name = "Member" } } end }
ns.Sync = { RankFlags = function(_, i) return flags[i] end }
local code = DC:ForMyGuild("setup")
assert(code and code:find("^NGM1%."), tostring(code))
gm = false
local none, why = DC:ForMyGuild()
assert(none == nil and why:find("make codes for NGM Peon", 1, true), why)
-- an officer: never the setup code
ns.IsOfficer = function() return true end
none, why = DC:ForMyGuild("setup")
assert(none == nil and why:find("Only the Guild Master"), why)
ns.IsOfficer = nil
gm, flags[2] = true, nil
none, why = DC:ForMyGuild()
assert(none == nil and why:find("settings"))
flags[2], region = { officer = false, invite = false }, 2
none, why = DC:ForMyGuild()
assert(none == nil and why:find("US and EU"))

-- NGM2, the update code: the same example as ngm-hub's test/gameupdate.test.ts
local counts = {}
for i = 0, 83 do counts[i + 1] = (i % 12 >= 9) and 3 or ((i % 5 == 0) and 1 or 0) end
local u = DC:MakeUpdate("us", "Nootropic", {
    { name = "Guild Master", officer = true, invite = true },
    { name = "Officer", officer = true, invite = true },
    { name = "Member", officer = false, invite = false },
}, { since = 1794000000, upto = 1794540000, hours = { sharing = 12, counts = counts }, records = {
    { key = "M:Zo\195\171 Ash", v = "Marc Priest", t = 1794500000, a = "Marc Priest" },
    { key = "M:Marc Priest", v = "", t = 1794500000, a = "Marc Priest" },
    { key = "RL:Zo\195\171 Ash", v = "tank,damage", t = 1794510000, a = "Zo\195\171 Ash" },
} })
assert(u == "NGM2.dXMKTm9vdHJvcGljCk9JOkd1aWxkIE1hc3RlcgpPSTpPZmZpY2VyCi0tOk1lbWJlcgoKc2luY2UJdG8zbjljCnVwdG8JdG9mN3hjCmhvdXJzCWMJMSwwLDAsMCwwLDEsMCwwLDAsMywzLDMsMCwwLDAsMSwwLDAsMCwwLDEsMywzLDMsMCwxLDAsMCwwLDAsMSwwLDAsMywzLDMsMCwwLDAsMCwxLDAsMCwwLDAsMywzLDMsMCwwLDEsMCwwLDAsMCwxLDAsMywzLDMsMSwwLDAsMCwwLDEsMCwwLDAsMywzLDMsMCwwLDAsMSwwLDAsMCwwLDEsMywzLDMKUglNOlpvw6sgQXNoCXRvZWQyOAlNYXJjIFByaWVzdAlNYXJjIFByaWVzdApSCU06TWFyYyBQcmllc3QJdG9lZDI4CU1hcmMgUHJpZXN0CQpSCVJMOlpvw6sgQXNoCXRvZWtzMAlab8OrIEFzaAl0YW5rLGRhbWFnZQ.13f06304", u)
assert(DC.B36(0) == "0" and DC.B36(35) == "z" and DC.B36(36) == "10")

-- the tabard's colours, for NGM Peon's accent (ngm-hub test/accent.test.ts reads the same line)
local withTabard = DC:MakeUpdate("us", "G", { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } },
    { since = 0, upto = 1, records = {}, tabard = { bg = "5b2a86", border = "d4a017" } })
local payload = DC.Base64UrlDecode(withTabard:match("^NGM2%.([^.]+)%."))
assert(payload:find("\naccent\t5b2a86,d4a017", 1, true), payload)
local without = DC:MakeUpdate("us", "G", { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } },
    { since = 0, upto = 1, records = {} })
assert(not DC.Base64UrlDecode(without:match("^NGM2%.([^.]+)%.")):find("accent", 1, true), "tabard unknown: no line")

-- events made in game and sign-ups, with the version line (3.1): the same example as ngm-hub's test/gameevents.test.ts
assert(DC:MakeUpdate("us", "G", { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } },
    { since = 0, upto = 1, version = "3.1.0", records = {
        { key = "EG:a1", v = "dungeon;tpb7s0;3c;Rae;;Strat;Bring potions", t = 1795000000, a = "Rae" },
        { key = "ES:ga1:Ann", v = "healer;Annalt", t = 1795000100, a = "Annalt" },
    } }) == "NGM2.dXMKRwpPSTpHTQotLTpNCgpzaW5jZQkwCnVwdG8JMQp2ZXIJMy4xLjAKUglFRzphMQl0b3AydjQJUmFlCWR1bmdlb247dHBiN3MwOzNjO1JhZTs7U3RyYXQ7QnJpbmcgcG90aW9ucwpSCUVTOmdhMTpBbm4JdG9wMnh3CUFubmFsdAloZWFsZXI7QW5uYWx0.97692c39")

-- the game's resets and holidays (3.1): the same example as ngm-hub's test/gamecal.test.ts
local withCal = DC:MakeUpdate("us", "G", { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } },
    { since = 0, upto = 1, records = {}, calendar = { daily = 1795600800, weekly = 1796032800, holidays = {
        { starts = 1795500000, ends = 1795850000, title = "Call to Arms: Arathi Basin", description = "Bonus honor.\tTwo lines\nhere |cffff0000red|r" },
        { starts = 1796100000, ends = 1796700000, title = "Darkmoon Faire", description = "" },
    } } })
local calBody = DC.Base64UrlDecode(withCal:match("^NGM2%.([^.]+)%."))
assert(calBody:find("\nreset\ttp1yg0\ttpb7s0\n", 1, true), calBody)
assert(calBody:find("\nH\ttozso0\ttp7aq8\tCall to Arms: Arathi Basin\tBonus honor. Two lines here /cffff0000red/r\n", 1, true), calBody)
assert(calBody:sub(-1) == "\t" and calBody:find("\nH\t[%w]+\t[%w]+\tDarkmoon Faire\t$"), calBody)
assert(withCal == "NGM2.dXMKRwpPSTpHTQotLTpNCgpzaW5jZQkwCnVwdG8JMQpyZXNldAl0cDF5ZzAJdHBiN3MwCkgJdG96c28wCXRwN2FxOAlDYWxsIHRvIEFybXM6IEFyYXRoaSBCYXNpbglCb251cyBob25vci4gVHdvIGxpbmVzIGhlcmUgL2NmZmZmMDAwMHJlZC9yCkgJdHBjbm1vCXRwcGlsYwlEYXJrbW9vbiBGYWlyZQk.4293360f", withCal)

-- only changes: since NGM Peon's word, else the last code less two weeks; "all" sends everything
local now = 3000000
local store = {
    ["M:Old"] = { v = "", t = 1000, a = "Old" },
    ["M:New"] = { v = "Main", t = now - 10, a = "Off" },
    ["RL:New"] = { v = "tank", t = now - 5, a = "New" },
    ["CN:New"] = { v = "x", t = now - 5, a = "New" }, -- not sent: only M and RL
    ["RL:Odd"] = { v = "admin", t = now - 5, a = "Odd" }, -- not sent: not a role
}
ns.Sync.ValidValue = function(typ, v)
    if typ == "RL" then return v == "" or not (v .. ","):gsub("tank,", ""):gsub("healer,", ""):gsub("damage,", ""):find("%S") end
    return true
end
local guildData = {}
gm, region, flags[2] = true, 1, { officer = false, invite = false }
ns.DB.Guild = function() return guildData end
ns.DB.Now = function() return now end
ns.Sync.Store = function() return store end
local first, _, everything = DC:ForMyGuild()
assert(first:find("^NGM2%.") and everything == true, "first code: everything")
assert(guildData.peon.made == now)
assert(#DC:Changes(0) == 3 and #DC:Changes(now - 8) == 1)
-- join dates (officer records) for NGM Peon's auto-ranks: officers only;
-- all of them while NGM Peon has fewer, then only new ones
do
    local officerStore = {
        ["JN:New"] = { v = (now - 9 * 86400) .. ";Off", t = now - 9 * 86400, a = "Off" },
        ["JN:Old"] = { v = (now - 20 * 86400) .. ";Off", t = now - 20 * 86400, a = "Off" },
        ["JN:Gone"] = { v = (now - 5 * 86400) .. ";Off", t = now - 5 * 86400, a = "Off" }, -- left the guild: not sent
    }
    local realStore = ns.Sync.Store
    ns.Sync.Store = function(_, scope) return scope == "officer" and officerStore or store end
    ns.Roster = { byName = { New = {}, Old = {} } }
    assert(#DC:Joins(now - 8) == 0, "not an officer: none")
    ns.IsOfficer = function() return true end
    local function joins(since) local n = 0 for _, r in ipairs(DC:Changes(since)) do if r.key:find("^JN:") then n = n + 1 end end return n end
    assert(joins(now - 8) == 2, "NGM Peon hasn't said how many it has: all of them")
    guildData.peon = guildData.peon or {}
    guildData.peon.joins = 1
    assert(joins(now - 8) == 2, "NGM Peon has fewer: all again")
    guildData.peon.joins = 2
    assert(joins(now - 10 * 86400) == 1 and joins(now - 8) == 0, "it has them: only new ones")
    assert(joins(0) == 2, "everything again (/ngm discord all)")
    ns.IsOfficer, ns.Roster, ns.Sync.Store = nil, nil, realStore
    guildData.peon.joins = nil
end
now = now + 30 * 86400
local _, _, all2 = DC:ForMyGuild()
assert(all2 == false, "later codes: changes only")
guildData.peon.has = now - 100
local _, _, all3 = DC:ForMyGuild("all")
assert(all3 == true, "/ngm discord all: everything")
assert(DC:ForMyGuild("setup"):find("^NGM1%."), "/ngm discord setup: the short code")
-- an officer: the update code (ranks their game can't see go as "--"), and the
-- Guild Master's rank signature is left alone
gm, ns.IsOfficer, flags[2] = false, function() return true end, nil
local sig = guildData.peon.ranks
local offCode = assert(DC:ForMyGuild("all"))
local offBody = DC.Base64UrlDecode(offCode:match("^NGM2%.([^.]+)%."))
assert(offBody:find("\nOI:Officer\n", 1, true) and offBody:find("\n--:Member\n", 1, true), "an unknown rank's settings: --")
assert(guildData.peon.ranks == sig, "an officer's code doesn't change the rank signature")
gm, ns.IsOfficer, flags[2] = true, nil, { officer = false, invite = false }
-- the tabard's colours go in the update code (both of them: test 15 lost the border)
ns.Accent = { Tabard = function() return "111111", "6a2c91", "3fae4a" end }
local withColours = DC.Base64UrlDecode(DC:ForMyGuild("all"):match("^NGM2%.([^.]+)%."))
assert(withColours:find("\naccent\t111111,6a2c91,3fae4a", 1, true), withColours)
ns.Accent = { Tabard = function() return nil end }
assert(not DC.Base64UrlDecode(DC:ForMyGuild("all"):match("^NGM2%.([^.]+)%.")):find("accent", 1, true))
ns.Accent = nil


-- NGMP1, the code from NGM Peon: the same example as ngm-hub's test/gameupdate.test.ts
local function hash(str) -- Core/Records.lua's Hash
    local h = 5381
    for i = 1, #str do h = (h * 33 + str:byte(i)) % 4294967291 end
    return h
end
ns.Sync.Hash = hash
assert(DC.Base64UrlDecode(DC.Base64Url("Zo\195\171 Ash, foo")) == "Zo\195\171 Ash, foo")
assert(DC.Base64UrlDecode("Zg") == "f" and DC.Base64UrlDecode("Zm8") == "fo" and DC.Base64UrlDecode("Zm9v") == "foo")
ns.Split = function(s, sep)
    local out, start = {}, 1
    while true do
        local i = s:find(sep, start, true)
        if not i then out[#out + 1] = s:sub(start) break end
        out[#out + 1] = s:sub(start, i - 1)
        start = i + #sep
    end
    return out
end
local pc = assert(DC:ParsePeon("NGMP1.dXMKTm9vdHJvcGljCmhhcwl0b2Y3eGMKaG91cnMJMW8xbnQxMwpSCU06Wm_DqyBBc2gJdG9naTgwCU1hcmMgUHJpZXN0CU1hcmMgUHJpZXN0ClIJUkw6TWFyYyBQcmllc3QJdG9naTgxCU1hcmMgUHJpZXN0CWhlYWxlcg.2a542997"))
assert(pc.region == "us" and pc.guild == "Nootropic" and pc.has == 1794540000, "header")
assert(pc.hoursHash == hash(DC.HoursValue({ sharing = 12, counts = counts })), "the grid's hash matches NGM Peon's")
assert(#pc.records == 2 and pc.records[1].key == "M:Zo\195\171 Ash" and pc.records[1].v == "Marc Priest" and pc.records[2].v == "healer")
assert(DC:ParsePeon("NGMP1.abc.00000000") == nil)
-- 3.1: "mine", how far NGM Peon has this computer's own changes
do
    local payload = "us\nNootropic\nhas\t10\nmine\t" .. DC.B36(1800000000)
    local mc = assert(DC:ParsePeon("NGMP1." .. DC.Base64Url(payload) .. "." .. DC.Adler32(payload)))
    assert(mc.mine == 1800000000 and mc.has == 36, tostring(mc.mine))
    -- 3.1: "at", when NGM Peon made it; the next update sends the newest back as "got"
    local p2 = "us\nNootropic\nhas\t10\nat\tz"
    assert(assert(DC:ParsePeon("NGMP1." .. DC.Base64Url(p2) .. "." .. DC.Adler32(p2))).at == 35)
    local withGot = DC:MakeUpdate("us", "Nootropic", { { name = "GM", officer = true, invite = true } }, { since = 0, upto = 36, records = {}, got = 35 })
    local body = withGot:match("^NGM2%.([^.]+)%.")
    local b64 = DC.Base64UrlDecode(body)
    assert(b64:find("\ngot\tz\n", 1, true) or b64:find("\ngot\tz$"), b64)
end

-- bringing it in: records through the usual rules, NGM Peon's word remembered
GetGuildInfo = function() return "Nootropic" end
region = 1
local held, sent = { ["RL:Marc Priest"] = { v = "healer", t = 1794600001, a = "Marc Priest" } }, {}
ns.PlayerFullName = function() return "Marc Priest" end
ns.Sync.Get = function(_, k) return held[k] end
ns.Sync.Intake = function(_, key, t, a, b, v, ctx) held[key] = { v = v, t = t, a = a }; return true, key end
ns.Sync.Broadcast = function(_, key) sent[#sent + 1] = key end
guildData = {}
ns.DB.Guild = function() return guildData end
local got = assert(DC:ApplyPeon("NGMP1.dXMKTm9vdHJvcGljCmhhcwl0b2Y3eGMKaG91cnMJMW8xbnQxMwpSCU06Wm_DqyBBc2gJdG9naTgwCU1hcmMgUHJpZXN0CU1hcmMgUHJpZXN0ClIJUkw6TWFyYyBQcmllc3QJdG9naTgxCU1hcmMgUHJpZXN0CWhlYWxlcg.2a542997"))
assert(got.taken == 1 and got.had == 1 and got.refused == 0, ("%d %d %d"):format(got.taken, got.had, got.refused))
assert(got.players == 1 and got.characters == 0 and got.names == 0, "counted by kind")
assert(sent[1] == "M:Zo\195\171 Ash" and guildData.peon.has == 1794540000)
-- a Discord name (CN) is taken too; other kinds aren't
do
    local payload = "us\nNootropic\nhas\t" .. DC.B36(1794540000) .. "\nhours\t" .. DC.B36(pc.hoursHash) .. "\nR\tCN:Marc Priest\t" .. DC.B36(1794600005) .. "\tMarc Priest\tkeasbeexd;\nR\tGS:officers\t" .. DC.B36(1794600005) .. "\tMarc Priest\t0"
    local code = "NGMP1." .. DC.Base64Url(payload) .. "." .. DC.Adler32(payload)
    local got2 = assert(DC:ApplyPeon(code))
    assert(got2.taken == 1 and got2.refused == 1, ("%d %d"):format(got2.taken, got2.refused))
    assert(got2.names == 1, "a Discord name counted")
    -- champions and the setting that NGM Peon crowns them; nothing else under GS
    local p3 = "us\nNootropic\nhas\t" .. DC.B36(1794540000) .. "\nhours\t" .. DC.B36(pc.hoursHash)
        .. "\nR\tHW:202610\t" .. DC.B36(1794600009) .. "\tNGM Peon\tquests=Pip Moss;kills=Marc Priest"
        .. "\nR\tGS:peon\t" .. DC.B36(1794600009) .. "\tNGM Peon\t1"
        .. "\nR\tGS:officers\t" .. DC.B36(1794600009) .. "\tNGM Peon\t0"
        .. "\nR\tHW:2026\t" .. DC.B36(1794600009) .. "\tNGM Peon\tx=y"
    local got3 = assert(DC:ApplyPeon("NGMP1." .. DC.Base64Url(p3) .. "." .. DC.Adler32(p3)))
    assert(got3.months == 1 and got3.taken == 2 and got3.refused == 2, ("%d %d %d"):format(got3.months, got3.taken, got3.refused))
    assert(held["GS:peon"].v == "1" and held["HW:202610"].v == "quests=Pip Moss;kills=Marc Priest")
    assert(held["CN:Marc Priest"].v == "keasbeexd;")
    -- NGM Peon carries the newest release on the has line; without it, nothing changes
    local p4 = "us\nNootropic\nhas\t" .. DC.B36(1794540000) .. "\t3.0.9\nhours\t" .. DC.B36(pc.hoursHash)
    assert(DC:ParsePeon("NGMP1." .. DC.Base64Url(p4) .. "." .. DC.Adler32(p4)).release == "3.0.9")
    assert(DC:ParsePeon(code).release == nil)
    -- NGM Peon's code says how many join dates it has (5th field of "has")
    local pj = "us\nG\nhas\t1\t\t\t2a\n"
    assert(DC:ParsePeon("NGMP1." .. DC.Base64Url(pj) .. "." .. DC.Adler32(pj)).joins == tonumber("2a", 36))
    assert(DC:ParsePeon(code).joins == nil, "older NGM Peon: not said")
    local checked = 0
    ns.Roster = { IsRelease = function(v) return v:match("^%d+%.%d+[%.%d]*$") ~= nil end, CheckVersion = function() checked = checked + 1 end }
    assert(DC:ApplyPeon("NGMP1." .. DC.Base64Url(p4) .. "." .. DC.Adler32(p4)))
    assert(guildData.peon.release == "3.0.9" and checked == 1)
    -- NGM Peon's Hall of Fame rides on the has line too (after the release)
    local fame = "all=202611;quests:Pip Moss~2s/_t:quests~2s|month=202611;quests:/_t:quests~0|bogus=1"
    local p6 = "us\nNootropic\nhas\t" .. DC.B36(1794540000) .. "\t\t" .. fame .. "\nhours\t" .. DC.B36(pc.hoursHash)
    local parsed = DC:ParsePeon("NGMP1." .. DC.Base64Url(p6) .. "." .. DC.Adler32(p6))
    assert(parsed.release == nil and parsed.fame.all:find("Pip Moss~2s", 1, true) and parsed.fame.month and not parsed.fame.bogus, "fame parsed")
    local p5 = "us\nNootropic\nhas\t" .. DC.B36(1794540000) .. "\t3.1.0-beta1\nhours\t" .. DC.B36(pc.hoursHash)
    assert(DC:ApplyPeon("NGMP1." .. DC.Base64Url(p5) .. "." .. DC.Adler32(p5)))
    assert(guildData.peon.release == "3.0.9" and checked == 1, "a test build isn't a release")
    ns.Roster = nil
end

-- the next update code: changes since NGM Peon's word (less a week), and no grid when NGM Peon has the same
store = {}
ns.Sync.Store = function() return store end
now = 1794540000 + 86400
ns.DB.Now = function() return now end
ns.OverviewView = { Census = function() local h = {} for i = 0, 83 do h[i] = counts[i + 1] end return { heat = h, sharing = 12 } end }
local upd = DC:ForMyGuild()
local text = DC.Base64UrlDecode(upd:match("^NGM2%.([^.]+)%."))
assert(text:find("\nsince\t" .. DC.B36(1794540000 - DC.ARRIVAL) .. "\n", 1, true), "since NGM Peon's word, less a week")
assert(not text:find("\nhours\t", 1, true), "same grid as NGM Peon: not sent")
local all = DC.Base64UrlDecode(DC:ForMyGuild("all"):match("^NGM2%.([^.]+)%."))
assert(all:find("\nhours\t", 1, true), "everything: the grid too")


-- the reminder: the Guild Master of a guild using NGM Peon, once a day after 3 days; ranks changed: once per change
date = date or os.date
local peonat
ns.Sync.Value = function(_, k) return nil end
ns.Sync.Get = function(_, k) if k == "GS:peonat" and peonat then return { v = tostring(peonat), t = peonat } end return held[k] end
local told = {}
ns.Print = function(_, m) told[#told + 1] = m end
InCombatLockdown = function() return false end
gm = true
guildData = { peon = { made = 1000000, ranks = DC.RankSignature(assert(DC:MyRanks())) } }
ns.DB.Guild = function() return guildData end
peonat = 1000000
assert(DC:ReminderText(1000000 + 2 * 86400) == nil, "2 days: nothing yet")
assert(DC:Remind(1000000 + 4 * 86400), "4 days: told")
assert(told[#told]:find("best done daily", 1, true) and told[#told]:find("Game to Discord|r: last done 4 days ago", 1, true)
  and told[#told]:find("Discord to the game|r: last done 4 days ago", 1, true), told[#told])
assert(not DC:Remind(1000000 + 4 * 86400 + 3600), "once a day")
peonat = 1000000 + 4 * 86400 + 7200 -- an officer brought NGM Peon's code in
local only = DC:ReminderText(1000000 + 5 * 86400)
assert(only:find("Game to Discord", 1, true) and not only:find("Discord to the game", 1, true), "only what's overdue")
flags[2] = { officer = true, invite = false } -- a rank's permissions changed in game
assert(DC:Remind(1000000 + 5 * 86400 + 120) and told[#told]:find("ranks changed", 1, true), "ranks changed: told at once")
assert(not DC:Remind(1000000 + 5 * 86400 + 180), "the same change: once")
gm = false
assert(DC:ReminderText(1000000 + 30 * 86400) == nil, "not an officer: nothing")
-- an officer: only NGM Peon to the game (step 3), and only once NGM Peon's code has come in
ns.IsOfficer = function() return true end
local gmMade = guildData.peon.made
guildData.peon.made = nil -- this officer never made a code
assert(DC:ReminderText(1000000 + 30 * 86400) == nil, "an officer before NGM Peon's code: nothing")
ns.Sync.Value = function(_, k) return k == "GS:peon" and "1" or nil end
local off = assert(DC:ReminderText(1000000 + 30 * 86400))
assert(off:find("Discord to the game", 1, true) and off:find("Game to Discord", 1, true) and not off:find("ranks", 1, true), off)
-- game to Discord counts from the newest NGM Peon has, whoever sent it
guildData.peon.has = 1000000 + 29 * 86400
off = assert(DC:ReminderText(1000000 + 30 * 86400))
assert(not off:find("Game to Discord", 1, true), off)
guildData.peon.has, guildData.peon.made = nil, gmMade
ns.Sync.Value = function() return nil end
ns.IsOfficer = nil
gm = true
guildData = {}
assert(DC:ReminderText(1000000 + 30 * 86400) == nil, "a guild not using NGM Peon: nothing")

-- NGM Desktop: the code left at logout for the app
store = {
    ["M:Ann Alt"] = { v = "Ann Main", t = now - 10, a = "Ann Main" },  -- hers, by her
    ["RL:Ann Main"] = { v = "healer", t = now - 9, a = "Ann Main" },   -- hers, by her
    ["RL:Zed"] = { v = "tank", t = now - 8, a = "Zed" },               -- someone else's
    ["RL:Ann Alt"] = { v = "tank", t = now - 7, a = "Off" },           -- hers, by someone else
    ["EG:a1"] = { v = "raid;tozso0;3c;Ann Alt;;Onyxia;", t = now - 6, a = "Ann Alt" },  -- 3.1: her event
    ["EG:b1"] = { v = "raid;tozso0;3c;Zed;;Zed's raid;", t = now - 6, a = "Zed" },      -- someone else's
    ["ES:gb1:Ann Main"] = { v = "tank;Ann Alt", t = now - 5, a = "Ann Alt" },          -- her sign-up
    ["ES:p5:Ann Main"] = { v = "going;", t = now - 5, a = "NGM Peon" },                -- NGM Peon's own copy: never sent back
}
local body = function(code) return DC.Base64UrlDecode(code:match("^NGM2%.([^.]+)%.")) end
_G.NGMPeonDesktop = { app = "0.1.0" }
gm = true
guildData = { desktopCode = "old" }
DC:SaveForDesktop()
assert(guildData.desktopCode == nil, "a guild not using NGM Peon: no code (NGM Peon would refuse it every time)")
guildData = { peon = { got = 7 } }
DC:SaveForDesktop()
assert(guildData.desktopCode, "NGM Peon's news came in: it uses NGM Peon")
gm = false
guildData = { peon = { made = 5 } }
_G.NGMPeonDesktop = nil
DC:SaveForDesktop()
assert(guildData.desktopCode == nil, "no app: nothing left in the saved data")
_G.NGMPeonDesktop = { app = "0.1.0" }
gm, flags[2] = true, { officer = false, invite = false }
DC:SaveForDesktop()
local gmBody = body(assert(guildData.desktopCode, "the Guild Master's code"))
assert(gmBody:find("RL:Zed", 1, true) and gmBody:find("RL:Ann Alt", 1, true), "the Guild Master's carries everyone's")
assert(guildData.peon.made == 5 and guildData.peon.ranks == nil, "leaving it changes nothing else (the reminder, /ngm discord's window)")
gm = false
ns.IsOfficer = function() return false end
ns.PlayerFullName = function() return "Ann Alt" end
ns.DB.RootOf = function(_, n) return n == "Ann Alt" and "Ann Main" or n end
ns.DB.GetAltsOf = function(_, n) return n == "Ann Main" and { "Ann Alt" } or {} end
DC:SaveForDesktop()
local memberBody = body(assert(guildData.desktopCode, "a member's code"))
assert(memberBody:find("M:Ann Alt", 1, true) and memberBody:find("RL:Ann Main", 1, true), memberBody)
assert(not memberBody:find("RL:Zed", 1, true) and not memberBody:find("RL:Ann Alt", 1, true), "a member's carries only their own, by them")
assert(not memberBody:find("\nhours\t") and not memberBody:find("\naccent\t"), "and no When we play or tabard")
assert(memberBody:find("R\tEG:a1\t", 1, true) and memberBody:find("R\tES:gb1:Ann Main\t", 1, true), "her event and her sign-up go up")
assert(not memberBody:find("EG:b1", 1, true) and not memberBody:find("ES:p5", 1, true), "not someone else's event, not NGM Peon's own copies")
assert(gmBody:find("R\tEG:b1\t", 1, true) and not gmBody:find("ES:p5", 1, true), "the Guild Master's carries every event, still not NGM Peon's copies")
-- donation records: only those holding someone's highest number go, and
-- NGM Peon's boards (the highest per donor over all of them) come out the same
do
    math.randomseed(7)
    local realStore, realRoster = store, ns.Roster
    local function boards(recs)
        local top = {}
        for _, r in pairs(recs) do
            local month, rest = r.v:match("^1;(%d+);(.*)$")
            for donor, nums in rest:gmatch("([^~/]+)~([^/]*)") do
                local i = 0
                for x in nums:gmatch("[^,]+") do
                    i = i + 1
                    local k = month .. donor .. i
                    top[k] = math.max(top[k] or 0, tonumber(x, 36))
                end
            end
        end
        return top
    end
    local function same(x, y)
        for k, v in pairs(x) do if (y[k] or 0) ~= v then return false end end
        for k, v in pairs(y) do if (x[k] or 0) ~= v then return false end end
        return true
    end
    for round = 1, 200 do
        store = {}
        ns.Roster = { byName = {} }
        local copies = math.random(1, 12)
        for c = 1, copies do
            local who, rows = "Copy" .. c, {}
            ns.Roster.byName[who] = {}
            for d = 1, 6 do
                if math.random() < 0.8 then
                    local n = {}
                    for i = 1, 6 do n[i] = DC.B36(math.random(0, round % 5 + 1)) end
                    rows[#rows + 1] = "Donor" .. d .. "~" .. table.concat(n, ",")
                end
            end
            store["BH:" .. who] = { v = "1;" .. (math.random() < 0.5 and "202612" or "202611") .. ";" .. table.concat(rows, "/"), t = math.random(1, 9), a = who }
        end
        local all = {}
        for k, r in pairs(store) do all[k] = r end
        -- someone who left, with the highest of all: covers for nobody
        store["BH:Gone"] = { v = "1;202612;Donor1~zz,zz,zz,zz,zz,zz", t = 5, a = "Gone" }
        local out = DC:Tallies({ { key = "RL:Ann", v = "tank", t = 1, a = "Ann" } })
        assert(out[1].key == "RL:Ann", "other records stay")
        table.remove(out, 1)
        assert(same(boards(all), boards(out)), "round " .. round .. ": the boards changed")
        for _, r in ipairs(out) do assert(r.a ~= "Gone") end
    end
    -- copies that agree: one record is enough
    store, ns.Roster = {}, { byName = {} }
    for c = 1, 50 do store["BH:C" .. c] = { v = "1;202612;Ann~a,a,0,1,1,0", t = c, a = "C" .. c } ns.Roster.byName["C" .. c] = {} end
    assert(#DC:Tallies({}) == 1)
    -- no roster yet: whatever changed goes, as before
    ns.Roster = nil
    assert(#DC:Tallies({ { key = "BH:C1", v = "", t = 1, a = "C1" } }) == 1)
    store, ns.Roster = realStore, realRoster
end
-- a guild of 1000, every one with a full donation record: in parts NGM Peon takes
do
    local small, keep = store, guildData
    store = {}
    for i = 1, 1000 do
        local who = ("Member%04d"):format(i)
        store["BH:" .. who] = { v = "1;202612;" .. ("x"):rep(3490), t = now - 20, a = who }
        store["RL:" .. who] = { v = "tank", t = now - 5, a = who }
    end
    store["EG:z1"] = { v = "raid;tozso0;3c;Zed;;Late;", t = now, a = "Zed" }
    gm, guildData = true, { desktopCode = "old", peon = { got = 7 } }
    local started = os.clock()
    DC:SaveForDesktop()
    print(("  1000 members: %.2fs"):format(os.clock() - started))
    assert(guildData.desktopCode == nil and #guildData.desktopParts > 10, "in parts")
    local seen, count, uptos = {}, 0, {}
    for i, p in ipairs(guildData.desktopParts) do
        assert(#p.desktopCode < 400000, "each part within NGM Peon's limit")
        local text = body(p.desktopCode)
        assert(DC.Adler32(text) == p.desktopCode:match("%x+$"))
        uptos[i] = text:match("\nupto\t(%w+)")
        for key in text:gmatch("\nR\t([^\t]+)") do
            assert(not seen[key], "sent once: " .. key)
            seen[key], count = i, count + 1
        end
    end
    assert(count == 2001, "nothing left out: " .. count)
    assert(seen["EG:z1"] == 1 and seen["RL:Member0001"] == 1, "events and roles before the donation records")
    for i = 1, #uptos - 1 do assert(uptos[i] == "0", "only the last part says how far it reaches") end
    assert(uptos[#uptos] == DC.B36(now))
    -- copied by hand: one code, the roles and events all there
    local one = body(assert(DC:ForMyGuild("all")))
    assert(#one < 650000 and one:find("EG:z1", 1, true) and select(2, one:gsub("\nR\tRL:", "")) == 1000)
    -- small again: one code, no old parts
    store = small
    DC:SaveForDesktop()
    assert(guildData.desktopCode and guildData.desktopParts == nil)
    guildData, gm = keep, false
end
GetGuildInfo = function() return nil end
DC:SaveForDesktop()
assert(guildData.desktopCode == nil, "no guild: an old code goes")
_G.NGMPeonDesktop, ns.IsOfficer, ns.DB.RootOf, ns.DB.GetAltsOf = nil, nil, nil, nil

-- NGM Desktop's news, at login: brought in like a pasted code, once
do
    GetGuildInfo = function() return "Nootropic" end
    region = 1
    local held2 = {}
    ns.Sync.Get = function(_, k) return held2[k] end
    ns.Sync.Intake = function(_, key, t, a, b, v) held2[key] = { v = v, t = t, a = a }; return true, key end
    ns.Sync.Broadcast = function() end
    ns.Sync.Hash = ns.Sync.Hash or function(x) return #x .. x:sub(-8) end
    guildData = {}
    local code = "NGMP1.dXMKTm9vdHJvcGljCmhhcwl0b2Y3eGMKaG91cnMJMW8xbnQxMwpSCU06Wm_DqyBBc2gJdG9naTgwCU1hcmMgUHJpZXN0CU1hcmMgUHJpZXN0ClIJUkw6TWFyYyBQcmllc3QJdG9naTgxCU1hcmMgUHJpZXN0CWhlYWxlcg.2a542997"
    _G.NGMPeonDesktop = nil
    assert(DC:FromDesktop() == nil and not DC:DesktopInstalled(), "no app: nothing")
    local printed = {}
    ns.Print = function(_, m) printed[#printed + 1] = m end
    DC:DesktopAtLogin()
    assert(#printed == 0, "no app: no line")
    local other = "NGMP1." .. DC.Base64Url("us\nElsewhere\nhas\t1") .. "." .. DC.Adler32("us\nElsewhere\nhas\t1")
    _G.NGMPeonDesktop = { app = "0.1.0", codes = { other } }
    DC:DesktopAtLogin()
    assert(#printed == 0, "nothing for this guild: no line")
    _G.NGMPeonDesktop.codes = { other, 5, code }
    assert(DC:DesktopInstalled())
    DC:DesktopAtLogin()
    assert(printed[#printed] == "|cffffd100NGM Desktop sync complete:|r 2 changes." or printed[#printed]:find("sync complete:|r 2 changes.", 1, true), tostring(printed[#printed]))
    assert(held2["M:Zo\195\171 Ash"], "through the usual rules")
    assert(DC:FromDesktop() == false, "the same code isn't brought in twice")
    DC:DesktopAtLogin()
    assert(printed[#printed]:find("sync complete:|r nothing new.", 1, true), "every login says so")
    ReloadUI = function() end
    InCombatLockdown = function() return true end
    DC:ReloadAndSync()
    assert(printed[#printed]:find("combat", 1, true), "not in combat")
    _G.NGMPeonDesktop = nil
end

-- in sync or not: one rule for what the game sends NGM Peon
do
    local store = {
        ["M:Ann"] = { v = "Bob", t = 100, a = "Ann" },
        ["RL:Ann"] = { v = "tank", t = 300, a = "Ann" },
        ["CN:Ann"] = { v = "ann;", t = 300, a = "Ann" },            -- NGM Peon doesn't take it from the game
        ["M:Bob"] = { v = "", t = 400, a = "NGM Peon" },             -- NGM Peon's own
        ["GS:peonhas"] = { v = DC.B36(200), t = 1, a = "Gm" },
    }
    local peonGuild, guild = true, { peon = {} }
    ns.Sync = { Get = function(_, k) return store[k] end, Value = function(_, k) return store[k] and store[k].v end,
        PeonGuild = function() return peonGuild end, Same = function(x, y) return x == y end, PEON = "NGM Peon" }
    ns.DB = { Guild = function() return guild end }
    ns.PlayerFullName = function() return "Ann" end
    assert(DC:PeonHas() == 200, "an officer's GS:peonhas")
    assert(not DC:NotOnDiscord("M:Ann"), "older than what NGM Peon has: on Discord")
    assert(DC:NotOnDiscord("RL:Ann"), "newer: not yet")
    assert(not DC:NotOnDiscord("CN:Ann"), "only what the game sends NGM Peon")
    assert(not DC:NotOnDiscord("M:Bob"), "NGM Peon's own never")
    guild.peon.mine = 350
    assert(not DC:NotOnDiscord("RL:Ann"), "this computer's own changes are in (NGM Desktop: mine)")
    peonGuild = false
    guild.peon.mine = nil
    assert(not DC:NotOnDiscord("RL:Ann"), "without NGM Peon: nothing to say")
    assert(DC:Reach():find("next log in", 1, true) and not DC:Reach():find("Discord", 1, true))
    peonGuild = true
    assert(DC:Reach():find("Discord gets it when an officer", 1, true), DC:Reach())
    -- sent already: handed to NGM Desktop at the last /reload or logout, not confirmed yet
    ns.DB.RootOf = function(_, n) return n end
    guild.desktopAt = 300
    assert(not DC:Handed(300, "Ann"), "no NGM Desktop: nothing was sent")
    _G.NGMPeonDesktop = {}
    assert(DC:Handed(300, "Ann") and not DC:Handed(301, "Ann"), "up to the save")
    assert(not DC:Handed(200, "Bob"), "a member's NGM Desktop sends only their own")
    assert(DC:PendingText("Not on Discord yet", { t = 300, a = "Ann" }):find("Sent to Discord", 1, true))
    assert(DC:PendingText("Not on Discord yet", { t = 301, a = "Ann" }):find("Not on Discord yet", 1, true))
    _G.NGMPeonDesktop = nil
end

-- who has the NGM Addon (3.5.4): officers' codes only, names that can't break the line
do
  local R2 = { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } }
  local code = DC:MakeUpdate("us", "G", R2, { since = 0, upto = 1, records = {}, addon = { "Marc Priest", "Pip Tink" } })
  local body = DC.Base64UrlDecode(code:match("^NGM2%.([^.]+)%."))
  assert(body:find("\naddon\tMarc Priest,Pip Tink", 1, true), body)
  local realRoster, realOfficer = ns.Roster, ns.IsOfficer
  ns.Roster = { members = { { full = "Pip Tink", hasAddon = true }, { full = "Zed, Odd", hasAddon = true }, { full = "Ann Ash", hasAddon = false }, { full = "Marc Priest", hasAddon = true } } }
  ns.IsOfficer = function() return true end
  local list = DC:AddonUsers()
  assert(table.concat(list, "|") == "Marc Priest|Pip Tink|Zed Odd", table.concat(list, "|"))
  ns.IsOfficer = function() return false end
  assert(DC:AddonUsers() == nil, "members don't send it")
  ns.Roster, ns.IsOfficer = realRoster, realOfficer
  -- without it (an older NGM Addon's code): no line
  local plain = DC.Base64UrlDecode(DC:MakeUpdate("us", "G", R2, { since = 0, upto = 1, records = {} }):match("^NGM2%.([^.]+)%."))
  assert(not plain:find("\naddon\t", 1, true))
end

-- the message of the day (3.5): a line in the update code, read only when the game allows
do
  local R2 = { { name = "GM", officer = true, invite = true }, { name = "M", officer = false, invite = false } }
  local code = DC:MakeUpdate("us", "G", R2, { since = 0, upto = 1, records = {}, motd = { text = "Raid Thursday!\tBring\nflasks", at = 36 } })
  local body = DC.Base64UrlDecode(code:match("^NGM2%.([^.]+)%."))
  assert(body:find("\nmotd\t10\tRaid Thursday! Bring flasks", 1, true), body)
  local g = {}
  ns.DB.Guild = function() return g end
  local realNow = ns.DB.Now
  ns.DB.Now = ns.DB.Now or function() return 1000 end
  local restricted = false
  ns.GuildRules = ns.GuildRules or {}
  local realR = ns.GuildRules.Restricted
  ns.GuildRules.Restricted = function() return restricted end
  C_GuildInfo = C_GuildInfo or {}
  local motdNow = "Welcome!"
  C_GuildInfo.GetMOTD = function() return motdNow end
  assert(DC:ReadMotd().text == "Welcome!")
  local at = g.motd.at
  motdNow = "Changed"
  restricted = true
  assert(DC:ReadMotd().text == "Welcome!", "restricted: not read, the last one kept")
  restricted = false
  assert(DC:ReadMotd().text == "Changed")
  issecretvalue = function(v) return v == "SECRET" end
  assert(DC:ReadMotd("SECRET").text == "Changed", "a secret value is skipped")
  issecretvalue = nil
  ns.GuildRules.Restricted = realR
  ns.DB.Guild = function() return guildData end
  ns.DB.Now = realNow
  assert(at)
end
print(a); print("OK")
