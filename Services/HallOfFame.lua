--[[
    Nootropic Guild Manager - Hall of Fame
    Guild leaderboards from the game's own character statistics (the
    Statistics page of the achievement window). The game only lets addons
    read your own, so each member's copy reads theirs and shares them as

      HF:<member> = "1;<month>;<all time>;<this month>;<last month id>;<last month>"

    <month> is the month the record was written in (202611; HF.Month: the
    guild's time zone from GS:months, else UTC); each list
    is "key=n,key=n" (keys in HF.STATS). "This month" and "last month" are
    worked out by the member's own copy from a snapshot taken the first time
    it reads the statistics in a new month, so the first month counts from
    when the addon was installed. Gold is left out on purpose.

    Also: Social Butterfly (guild chat time, counted by your own copy),
    last month's champions (HF:Champions; titles written down by officers as
    HW:<month>), plausibility limits on everyone's numbers (HF.Plausible),
    and officers leaving someone out (HX:<member>). A person's main and alts
    always count as one. Champion titles (HF:TitleText) and announcing them
    in guild chat (HF:Announce, HA:<month>). Checks against the game's
    statistics comparison live in Services/HofCheck.lua.

    Statistic IDs were read from the Forever client's own catalogue
    (build 1.60.1, Interface 16001), the Wrath-era set plus Forever additions.
    GetStatistic returns text: "1,234", "--" for never, or a money string.
]]
local _, ns = ...
local HF = {}
ns.HallOfFame = HF

HF.VERSION = "1"
HF.PUBLISH_EVERY = 600 -- shared again at most every 10 minutes (and at login)

-- key, statistic id(s), label, icon. A list of ids is added up.
HF.STATS = {
    { key = "champs",   label = "Most Champion Wins", icon = "Interface\\Icons\\INV_Crown_01", computed = true, noChampion = true,
      tip = "Champion titles: each card's leader for a month (all of them, on a tie) wins its title. Crowned on the 2nd of the next month (the guild's time zone) by NGM Peon, or without it by an officer's NGM Addon, so nobody can award themselves one." },
    { key = "social",   label = "Social Butterfly", icon = "Interface\\Icons\\Spell_Holy_MindVision", rate = 8, since = 1793491200,
      format = function(n) return ("%.1f h"):format(n / 4) end,
      tip = "Hours spent in guild chat conversations: 15-minute blocks where you and at least one guildmate both spoke (8 blocks a day at most). Only the count is shared, never what was said." },
    { key = "quests",   id = 98,   rate = 150, label = "Quests completed",  icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { key = "kills",    id = 1197, rate = 4000, label = "Kills",             icon = "Interface\\Icons\\Ability_DualWield" },
    { key = "bosses",   rate = 60, label = "Dungeon & raid bosses",         icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      tip = "Final bosses killed: every dungeon and raid, Forever's own included." },
    { key = "dungeons", id = 932,  rate = 60, label = "Dungeons entered",  icon = "Interface\\Icons\\INV_Misc_Key_14" },
    { key = "hk",       id = 588,  rate = 3000, label = "Honorable kills",   icon = "Interface\\Icons\\INV_BannerPVP_02" },
    { key = "bgs",      id = 840,  rate = 40, label = "Battlegrounds won", icon = "Interface\\Icons\\INV_Sword_27" },
    { key = "duels",    id = 319,  rate = 300, label = "Duels won",         icon = "Interface\\Icons\\Ability_Parry" },
    { key = "epics",    id = 341,  rate = 40, label = "Epics looted",      icon = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02" },
    { key = "deaths",   id = 60,   rate = 300, label = "Deaths",            icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" },
    { key = "falls",    id = 114,  rate = 200, label = "Deaths from falling", icon = "Interface\\Icons\\Spell_Magic_FeatherFall" },
    { key = "flights",  id = 349,  rate = 150, label = "Flights taken",     icon = "Interface\\Icons\\Ability_Mount_Wyvern_01" },
    { key = "hearths",  id = 353,  rate = 100, label = "Hearthstones used", icon = "Interface\\Icons\\INV_Misc_Rune_01" },
    { key = "fish",     id = 1518, rate = 1500, label = "Fish caught",       icon = "Interface\\Icons\\INV_Misc_Fish_02" },
    { key = "hugs",     id = 1042, rate = 3000, label = "Hugs given",        icon = "Interface\\Icons\\Spell_Holy_GreaterHeal" },
    -- worked out from the guild bank's logs (Services/BankFame.lua), not from statistics
    { key = "bankgold",  label = "Gold donated",  icon = "Interface\\Icons\\INV_Misc_Coin_01", computed = true, needsBank = true,
      format = function(copper) return HF.Commas(math.floor((copper or 0) / 10000)) .. " g" end,
      tip = "Gold deposited into the guild bank, counted from the bank's own log whenever someone opens the guild bank. Only deposits count; withdrawals are never subtracted. A deposit that left the log before anyone opened the bank isn't counted." },
    { key = "bankitems", label = "Items donated", icon = "Interface\\Icons\\INV_Box_01", computed = true, needsBank = true,
      tip = "Items deposited into the guild bank (any tab), counted from the bank's own log whenever someone opens the guild bank: a stack of 20 is 20. Only deposits count; withdrawals are never subtracted." },
}

-- 1234567 -> "1,234,567"
function HF.Commas(n)
    local out = tostring(math.floor(n or 0)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end
HF.BY_KEY = {}
for _, s in ipairs(HF.STATS) do HF.BY_KEY[s.key] = s end

-- Is a card on? (the Guild Master's switch, 3.5.4) Off: not shown, no
-- champion title, not posted, not in Most Champion Wins. Its numbers are
-- still read and shared, so turning it back on loses nothing.
-- The two guild bank cards also need the Guild Bank setting (3.6.2): with
-- the bank off they are hidden even if their switch is on, and come back
-- when it is turned on.
function HF.Switch(key) return not (ns.DB and ns.DB.CardOn) or ns.DB:CardOn(key) end

function HF.On(key)
    if not HF.Switch(key) then return false end
    local s = HF.BY_KEY[key]
    if s and s.needsBank and ns.Bank and ns.Bank.On then return ns.Bank:On() end
    return true
end

-- The cards that are on, in order.
function HF:Cards()
    local out = {}
    for _, s in ipairs(self.STATS) do if HF.On(s.key) then out[#out + 1] = s end end
    return out
end

-- Formats a statistic's value for display.
function HF.Format(stat, n)
    if stat and stat.format then return stat.format(n or 0) end
    local s = tostring(math.floor(n or 0))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

-- Final-boss kill statistics, one per dungeon or raid.
HF.BOSS_IDS = {
    15027, 15028, 63570, 1092, 15029, 6137, 63573, 63571, 63572, 63589, 6140, 6139, 1093, 6786,
    6141, 6142, 1094, 6143, 6144, 1095, 6145, 1096, 6146, 15030, 15031, 1098, 63574, 63575, 63581, 63580,
}

local function Me() return ns.PlayerFullName() end

function HF.PrevMonth(m)
    local y, mo = math.floor(m / 100), m % 100
    if mo == 1 then return (y - 1) * 100 + 12 end
    return y * 100 + mo - 1
end

function HF.NextMonth(m)
    local y, mo = math.floor(m / 100), m % 100
    if mo == 12 then return (y + 1) * 100 + 1 end
    return y * 100 + mo + 1
end

-- Months follow the guild's time zone (3.4): GS:months holds when each
-- month starts, "<first month>;<start>,<start>,..." (seconds, base 36, one
-- per month in a row). NGM Peon writes it from its time zone (Event
-- Settings); without NGM Peon, the Guild Master's copy writes it from their
-- computer's clock. Every copy then turns the month at the same moment.
-- Without it (or outside its range), months are UTC, as before 3.4.
HF.MONTHS_BACK, HF.MONTHS_AHEAD = 2, 12

function HF.DecodeMonths(v)
    local first, list = (v or ""):match("^(%d%d%d%d%d%d);([%w,]+)$")
    first = tonumber(first)
    if not first or first % 100 < 1 or first % 100 > 12 then return nil end
    local starts, prev = {}, nil
    for x in list:gmatch("[^,]+") do
        local t = tonumber(x, 36)
        if not t or (prev and t <= prev) or #starts >= 40 then return nil end
        starts[#starts + 1], prev = t, t
    end
    if #starts < 2 then return nil end
    return { first = first, starts = starts }
end

function HF.EncodeMonths(first, starts)
    local parts = {}
    for i, t in ipairs(starts) do parts[i] = ns.Sync.Base36(math.floor(t)) end
    return first .. ";" .. table.concat(parts, ",")
end

local monthsCache = {}
local function Months()
    local rec = ns.Sync and ns.Sync.Plan and ns.Sync:Plan("GS:months")
    local v = rec and rec.v or ""
    if monthsCache.v ~= v then monthsCache.v, monthsCache.d = v, HF.DecodeMonths(v) end
    return monthsCache.d
end

-- The month (202611) a moment falls in.
function HF.Month(t)
    t = t or time()
    local d = Months()
    -- the last start only ends the month before it
    if d and t >= d.starts[1] and t < d.starts[#d.starts] then
        local m = d.first
        for i = 2, #d.starts do
            if t < d.starts[i] then return m end
            m = HF.NextMonth(m)
        end
    end
    return tonumber(date("!%Y%m", t))
end

-- When a month starts, or nil when GS:months doesn't say (then UTC).
function HF.MonthStart(month)
    local d = Months()
    if not d then return nil end
    local m = d.first
    for i = 1, #d.starts do
        if m == month then return d.starts[i] end
        m = HF.NextMonth(m)
    end
    return nil
end

-- The Guild Master's copy, without NGM Peon: their clock's month starts
-- (local midnight on the 1st). Returns true when it wrote them.
function HF:WriteMonths(now)
    now = now or ns.DB:Now()
    if not (ns.DB.IsGuildMaster and ns.DB:IsGuildMaster() and ns.Sync.readyFor) then return false end
    if ns.Sync.PeonGuild and ns.Sync:PeonGuild() then return false end -- NGM Peon's time zone
    local first = tonumber(date("%Y%m", now))
    for _ = 1, HF.MONTHS_BACK do first = HF.PrevMonth(first) end
    local starts, m = {}, first
    for i = 1, HF.MONTHS_BACK + HF.MONTHS_AHEAD + 1 do
        starts[i] = time({ year = math.floor(m / 100), month = m % 100, day = 1, hour = 0, min = 0, sec = 0 })
        m = HF.NextMonth(m)
    end
    local v = HF.EncodeMonths(first, starts)
    if ns.Sync:Value("GS:months") == v then return false end
    return ns.Sync:Set("GS:months", v) and true or false
end

------------------------------------------------------------------------
-- Reading your own statistics
------------------------------------------------------------------------
function HF:Available()
    return type(GetStatistic) == "function"
end

-- "1,234" -> 1234; "--", money strings and anything unreadable -> nil
function HF.Parse(raw)
    if type(raw) == "number" then return raw end
    if type(raw) ~= "string" or raw == "" or raw == "--" then return nil end
    if raw:find("|", 1, true) then return nil end -- money (coin textures)
    local digits = raw:match("^%s*([%d,%.%s]+)")
    if not digits then return nil end
    return tonumber((digits:gsub("[^%d]", "")))
end

local function Read(id)
    local ok, raw = pcall(GetStatistic, id)
    if not ok then return nil end
    if issecretvalue and issecretvalue(raw) then return nil end
    return HF.Parse(raw)
end

-- { key = n } for every statistic the game answered (nil when it can't).
function HF:ReadMine()
    local out, any = {}, false
    local social = self:SocialTotal()
    if social > 0 then out.social, any = social, true end
    if not self:Available() then return any and out or nil end
    for _, s in ipairs(self.STATS) do
        local n
        if s.id then
            n = Read(s.id)
        elseif s.key == "bosses" then
            for _, id in ipairs(self.BOSS_IDS) do
                local v = Read(id)
                if v then n = (n or 0) + v end
            end
        end
        if n then
            out[s.key] = n
            any = true
        end
    end
    return any and out or nil
end

------------------------------------------------------------------------
-- Monthly snapshots (this computer, per character)
------------------------------------------------------------------------
local function Minus(a, b)
    local out = {}
    for k, v in pairs(a) do
        local d = v - ((b and b[k]) or 0)
        if d > 0 then out[k] = d end
    end
    return out
end

-- WoW: Forever opened on 4 November 2026: everyone started that month at
-- zero, so it counts from zero, not from the NGM Addon's first read.
HF.LAUNCH_MONTH = 202611

-- Updates the snapshots in `state` for statistics `cur` read in `month`;
-- returns this month's and last month's numbers.
function HF.Advance(state, cur, month)
    if not state.month then
        state.month, state.base = month, cur
    elseif state.month ~= month then
        if state.month == HF.PrevMonth(month) then
            state.last, state.lastMonth = Minus(cur, state.base), state.month
        else
            state.last, state.lastMonth = nil, nil -- not played last month
        end
        state.month, state.base = month, cur
    end
    if month <= HF.LAUNCH_MONTH then state.base = {} end
    -- a statistic that went down (reset by the game): start it over
    for k, v in pairs(cur) do
        if state.base[k] and v < state.base[k] then state.base[k] = v end
    end
    return Minus(cur, state.base), state.last or {}
end

local function MyState()
    local s = ns.DB:Settings()
    s.hof = s.hof or {}
    local me = Me()
    s.hof[me] = s.hof[me] or {}
    return s.hof[me]
end

------------------------------------------------------------------------
-- The shared record
------------------------------------------------------------------------
local function EncodeList(t)
    local parts = {}
    for _, s in ipairs(HF.STATS) do
        if t[s.key] then parts[#parts + 1] = s.key .. "=" .. math.floor(t[s.key]) end
    end
    return table.concat(parts, ",")
end

local function DecodeList(v)
    local t = {}
    for k, n in (v or ""):gmatch("(%w+)=(%d+)") do
        if HF.BY_KEY[k] and not HF.BY_KEY[k].computed then t[k] = tonumber(n) end
    end
    return t
end

function HF.Encode(month, all, this, lastMonth, last)
    return table.concat({ HF.VERSION, tostring(month), EncodeList(all), EncodeList(this),
                          tostring(lastMonth or 0), EncodeList(last or {}) }, ";")
end

-- A shared value -> { month, all, this, lastMonth, last }, or nil.
-- The boards read every member's value several times over, so each one is
-- decoded once (don't change what this returns).
local decoded, decodedN = {}, 0
function HF.Decode(v)
    if not v or v == "" then return nil end
    local hit = decoded[v]
    if hit then return hit end
    local parts = ns.Split(v, ";")
    if parts[1] ~= HF.VERSION then return nil end
    hit = { month = tonumber(parts[2]) or 0, all = DecodeList(parts[3]), this = DecodeList(parts[4]),
            lastMonth = tonumber(parts[5]) or 0, last = DecodeList(parts[6]) }
    if decodedN >= 4000 then decoded, decodedN = {}, 0 end -- old values of changed records
    decoded[v], decodedN = hit, decodedN + 1
    return hit
end

------------------------------------------------------------------------
-- Plausibility. The game only lets an addon read its own player's
-- statistics, so guildmates' numbers can't be checked against the game. The
-- sync already stops anyone sending numbers for someone else (a record must
-- come from its own member); these limits stop a modified copy from lying
-- big about its own. Each statistic has a generous ceiling per day of play
-- (`rate`): all-time numbers can't beat it since WoW: Forever opened
-- (HF.LAUNCH; Social Butterfly since it began counting), a month's can't beat
-- 31 days of it, and no month can beat all time. A record that breaks any of
-- them is left out of the Hall of Fame altogether.
------------------------------------------------------------------------
HF.LAUNCH = 1788220800 -- 1 Sep 2026, before WoW: Forever opened
HF.MONTH_DAYS = 31

function HF.Plausible(r, now)
    now = now or (ns.DB and ns.DB.Now and ns.DB:Now()) or time()
    if not r then return false end
    if r.month < 202609 or r.month > HF.Month(now + 86400) then return false end
    for _, s in ipairs(HF.STATS) do
        if s.rate then
            local days = math.max(1, (now - (s.since or HF.LAUNCH)) / 86400 + 1)
            local all, this, last = r.all[s.key], r.this[s.key], r.last[s.key]
            if all and all > s.rate * days then return false end
            -- (no list built here: this runs for every member and card)
            local cap, total = s.rate * HF.MONTH_DAYS, all or 0
            if this and (this > cap or (this > 0 and this > total)) then return false end
            if last and (last > cap or (last > 0 and last > total)) then return false end
        end
    end
    return true
end

-- Members whose shared numbers break the limits (for the tab's note).
function HF:Implausible(full)
    local r = HF.Decode(ns.Sync:Value("HF:" .. full))
    return r ~= nil and not HF.Plausible(r)
end

------------------------------------------------------------------------
-- Officers can leave a member out (HX:<member> = "1"), e.g. numbers that
-- look wrong but stay inside the limits. Shared and audited.
------------------------------------------------------------------------
function HF:Hidden(full)
    return (ns.Sync:Value("HX:" .. full) or "") ~= ""
end

function HF:CanHide()
    return ns.Sync:CanWrite("HX:" .. (Me() or "x"))
end

function HF:SetHidden(full, hidden)
    return ns.Sync:Set("HX:" .. full, hidden and "1" or "")
end

function HF:Publish()
    if not (IsInGuild() and ns.DB:Guild() and ns.Sync.readyFor) then return end
    local cur = self:ReadMine()
    if not cur then return end
    self.dirty = false
    local month = HF.Month()
    local state = MyState()
    local this, last = HF.Advance(state, cur, month)
    local value = HF.Encode(month, cur, this, state.lastMonth, last)
    local key = "HF:" .. Me()
    if (ns.Sync:Value(key) or "") ~= value then ns.Sync:Set(key, value) end
end

-- A character's numbers for a period ("all", "month" or "last"), as of
-- now: { key = n }, or nil when they don't share any.
function HF:For(full, period, nowMonth)
    local r = HF.Decode(ns.Sync:Value("HF:" .. full))
    if not r then return nil end
    if not HF.Plausible(r) then return nil end
    if period == "all" then return r.all end
    nowMonth = nowMonth or HF.Month()
    -- The launch month is worked out here from all time, whatever the
    -- member's copy said: copies before 3.0.8 counted it from when they were
    -- installed, so it came out different for each member.
    local launch = HF.LAUNCH_MONTH
    if period == "month" then
        if r.month ~= nowMonth then return {} end
        return r.month == launch and r.all or r.this
    end
    -- last month: what they had then, from a record written then or since
    local want = HF.PrevMonth(nowMonth)
    if r.month == nowMonth then
        if r.lastMonth ~= want then return {} end
        -- all time less this month: what they had when the launch month ended
        if want == launch then return Minus(r.all, r.this) end
        return r.last
    end
    if r.month == want then return want == launch and r.all or r.this end
    return {}
end

------------------------------------------------------------------------
-- Leaderboards (shared by the Hall of Fame tab and the champions)
------------------------------------------------------------------------
-- Every guildmate's numbers for a period, one entry per person: their main
-- and alts are added up (a person counts once on every card, their time and
-- kills add together). Members left out by officers or whose numbers break
-- the limits aren't listed.
-- { people, sharing, noAddon, hidden, flagged, totals, boards = { key = { { e, n, key }... } } }
-- plus peon = { at } (NGM Peon's) or shared = { at, by } (an officer's copy's).
function HF:Boards(period, month)
    month = month or HF.Month()
    -- a guild using NGM Peon shows NGM Peon's boards (Blizzard's numbers for
    -- everyone), so the game, the dashboard and Discord agree
    if self:PeonCrowns() then
        local peon = self:PeonBoards(period, month)
        if peon then return peon end
    else
        -- without NGM Peon: the board officers' copies share, the same for everyone
        local shared = self:SharedBoards(period, month)
        if shared then return shared end
    end
    return self:OwnBoards(period, month)
end

-- The boards worked out from this copy's own records (what each member's
-- addon shared), plus left = { [person] = true } for those left out.
function HF:OwnBoards(period, month, pause)
    month = month or HF.Month()
    local groups, order = {}, {}
    for _, e in ipairs(ns.Roster.members) do
        local key = e.main or e.full
        local g = groups[key]
        if not g then
            g = { chars = {} }
            groups[key] = g
            order[#order + 1] = key
        end
        g.chars[#g.chars + 1] = e
        if e.full == key then g.e = e end
    end
    local wins = self:Wins(period, month)
    local bank = ns.BankFame and ns.BankFame:Boards(period, month)
    local boards, totals, sharing, noAddon, hidden, flagged, left = {}, {}, 0, 0, 0, 0, {}
    for _, s in ipairs(self.STATS) do boards[s.key] = {} end
    -- without NGM Peon nobody can link, and these boards only ever had
    -- people sharing from the NGM Addon: nothing to leave out
    local req, fixed = "none", true
    if ns.DB.FameRequirement then req, fixed = ns.DB:FameRequirement() end
    if fixed then req = "none" end
    for _, key in ipairs(order) do
        if pause then pause() end
        local g = groups[key]
        g.e = g.e or g.chars[1] -- main not in the guild: their first alt
        local sum, any, hasAddon, isHidden, isFlagged, isLinked = {}, false, false, false, false, false
        for _, c in ipairs(g.chars) do
            if c.hasAddon then hasAddon = true end
            if self:Hidden(c.full) then isHidden = true end
            if self:Implausible(c.full) then isFlagged = true end
            if ns.Sync.Linked and ns.Sync:Linked(c.full) then isLinked = true end
        end
        -- the Guild Master's requirement (3.5.4): linked to NGM Peon, with
        -- the NGM Addon, or both (a person counts if any of their characters does)
        local unmet = ((req == "link" or req == "both") and not isLinked) or ((req == "addon" or req == "both") and not hasAddon)
        if unmet then
            left[key] = true
        elseif isHidden then
            hidden, left[key] = hidden + 1, true
        elseif isFlagged then
            flagged, left[key] = flagged + 1, true
        else
            for _, c in ipairs(g.chars) do
                local t = self:For(c.full, period, month)
                if t then
                    any = true
                    for k, n in pairs(t) do sum[k] = (sum[k] or 0) + n end
                end
                -- what the guild bank's logs say they donated (3.6.2)
                local b = ns.BankFame and ns.BankFame:For(c.full, period, month, bank)
                if b then
                    any = true
                    for k, n in pairs(b) do sum[k] = (sum[k] or 0) + n end
                end
            end
            sum.champs = wins[key]
            if sum.champs then any = true end
        end
        if not hasAddon then noAddon = noAddon + 1 end
        if any then
            sharing = sharing + 1
            for k, n in pairs(sum) do
                if n > 0 and boards[k] then
                    table.insert(boards[k], { e = g.e, n = n, key = key })
                    totals[k] = (totals[k] or 0) + n
                end
            end
        end
    end
    for _, list in pairs(boards) do
        table.sort(list, function(a, b)
            if a.n ~= b.n then return a.n > b.n end
            return a.e.short < b.e.short
        end)
    end
    return { people = #order, sharing = sharing, noAddon = noAddon, hidden = hidden, flagged = flagged,
             totals = totals, boards = boards, left = left }
end

-- NGM Peon's boards for a period (HB:<period>, shared by the officer who
-- brought in NGM Peon's code; else your own copy of it), in HF:Boards' shape
-- plus peon = { at }. nil when there's none, or "this month" and "last
-- month" were worked out in an earlier month (then the addon's own show).
function HF.DecodePeon(v)
    local m, rest = (v or ""):match("^(%d%d%d%d%d%d);(.*)$")
    if not m then return nil end
    local out = { month = tonumber(m), boards = {}, totals = {} }
    for card in (rest .. "/"):gmatch("([^/]*)/") do
        local key, list = card:match("^([%w_]+):(.*)$")
        if key then
            local entries = {}
            for name, n in list:gmatch("([^,~]+)~(%w+)") do
                entries[#entries + 1] = { name = name, n = tonumber(n, 36) or 0 }
            end
            if key == "_t" then
                for _, x in ipairs(entries) do out.totals[x.name] = x.n end
            elseif key == "_s" then
                -- who worked it out: "_s:addon~1,sharing~<n>" (an officer's copy)
                out.source = {}
                for _, x in ipairs(entries) do out.source[x.name] = x.n end
            else
                out.boards[key] = entries
            end
        end
    end
    return out
end

function HF:PeonBoards(period, month)
    local rec = ns.Sync:Get("HB:" .. period)
    local g = ns.DB:Guild()
    local mine = g and g.peon and g.peon.fame
    local v, at = rec and rec.v, rec and rec.t
    if (not v or v == "") and mine and mine[period] then v, at = mine[period], mine.at end
    local d = HF.DecodePeon(v)
    if not d or d.source then return nil end
    if period ~= "all" and d.month ~= month then return nil end
    local out = self:FromDecoded(d)
    out.peon = { at = at }
    return out
end

-- A decoded board (DecodePeon's shape) in HF:Boards' shape.
function HF:FromDecoded(d)
    local boards = {}
    local people = {}
    for _, s in ipairs(self.STATS) do
        boards[s.key] = {}
        for _, x in ipairs(d.boards[s.key] or {}) do
            local e = ns.Roster.byName[x.name] or (ns.NormalizeName and ns.Roster.byName[ns.NormalizeName(x.name) or ""])
            if not (e and self:Hidden(e.full)) then
                local key = e and (e.main or e.full) or x.name
                people[key] = true
                table.insert(boards[s.key], { e = e or { short = ns.ShortName and ns.ShortName(x.name) or x.name, full = x.name }, n = x.n, key = key })
            end
        end
    end
    local groups = {}
    for _, e in ipairs(ns.Roster.members) do groups[e.main or e.full] = true end
    local n = 0
    for _ in pairs(groups) do n = n + 1 end
    local shown = 0
    for _ in pairs(people) do shown = shown + 1 end
    return { people = n, sharing = shown, noAddon = 0, hidden = 0, flagged = 0, totals = d.totals, boards = boards }
end

------------------------------------------------------------------------
-- One board for everyone, without NGM Peon. Each copy used to work out the
-- boards from its own copy of guildmates' records, so members missing some
-- records (offline when they came, or on a copy too old to sync) saw other
-- winners. Now officers' copies share the board, in NGM Peon's HB format
-- plus a "_s" card, and every copy shows that. Numbers in a period only
-- ever go up, so a copy merges what's shared with its own (the higher
-- number for each person wins): officers missing different records end up
-- with the same board, and one with fewer records can't lower it.
------------------------------------------------------------------------
HF.SHARE_TOP = 5            -- people per card
HF.SHARE_EVERY = 600        -- an officer's copy checks every 10 minutes
HF.SHARE_PERIODS = { "all", "month", "last" }

function HF:SharedBoards(period, month)
    local rec = ns.Sync:Get("HB:" .. period)
    local d = rec and HF.DecodePeon(rec.v)
    if not (d and d.source and d.source.addon) or d.month ~= month then return nil end
    local out = self:FromDecoded(d)
    out.sharing = d.source.sharing or out.sharing
    -- who has no addon is the game's roster: the same for everyone
    local own = self:OwnBoards(period, month)
    out.noAddon, out.hidden, out.flagged = own.noAddon, own.hidden, own.flagged
    out.shared = { at = rec.t, by = rec.a }
    return out
end

local function Sorted(map, top)
    local list = {}
    for name, n in pairs(map) do list[#list + 1] = { name = name, n = n } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    for i = #list, top + 1, -1 do list[i] = nil end
    return list
end

-- This copy's boards for a period in DecodePeon's shape, merged with
-- `old` (the shared one, same month): the higher number per person.
function HF:MergedBoards(period, month, old, pause)
    local own = self:OwnBoards(period, month, pause)
    local d = { month = month, boards = {}, totals = {}, source = { addon = 1, sharing = own.sharing } }
    for _, s in ipairs(self.STATS) do
        local best, mine = {}, {}
        for _, x in ipairs(old and old.boards[s.key] or {}) do
            if not own.left[x.name] then best[x.name] = x.n end
        end
        for _, p in ipairs(own.boards[s.key] or {}) do
            mine[p.key] = p.n
            if p.n > (best[p.key] or 0) then best[p.key] = p.n end
        end
        d.boards[s.key] = Sorted(best, self.SHARE_TOP)
        -- the guild total: this copy's, raised by what the shared board knows
        -- higher for its people (a copy missing their records counts them
        -- low), and never below the shared total (people past the top 5)
        local total = own.totals[s.key] or 0
        for name, n in pairs(best) do total = total + math.max(0, n - (mine[name] or 0)) end
        total = math.max(total, old and old.totals[s.key] or 0)
        if total > 0 then d.totals[s.key] = total end
    end
    if old and old.source and (old.source.sharing or 0) > d.source.sharing then
        d.source.sharing = old.source.sharing
    end
    return d
end

-- DecodePeon's shape -> the HB value. Names can't hold the separators
-- (character names never do); anything that does is left out.
function HF.EncodeShared(d)
    local B36 = ns.Sync.Base36
    local cards = {}
    local function Card(key, list)
        local parts = {}
        for _, x in ipairs(list) do
            if not x.name:find("[,~/:;|\t\n]") then parts[#parts + 1] = x.name .. "~" .. B36(math.floor(x.n)) end
        end
        cards[#cards + 1] = key .. ":" .. table.concat(parts, ",")
    end
    for _, s in ipairs(HF.STATS) do Card(s.key, d.boards[s.key] or {}) end
    local totals = {}
    for _, s in ipairs(HF.STATS) do
        if d.totals[s.key] then totals[#totals + 1] = { name = s.key, n = d.totals[s.key] } end
    end
    Card("_t", totals)
    Card("_s", { { name = "addon", n = 1 }, { name = "sharing", n = d.source.sharing or 0 } })
    return tostring(d.month) .. ";" .. table.concat(cards, "/")
end

-- Officers' copies, in a guild without NGM Peon: shares each period's board
-- when it changed. Returns how many were written.
function HF:ShareBoards(month, only, pause)
    if not (ns.IsOfficer() and ns.Sync.readyFor and IsInGuild()) or self:PeonCrowns() then return 0 end
    month = month or HF.Month()
    local wrote = 0
    for _, period in ipairs(only and { only } or self.SHARE_PERIODS) do
        local key = "HB:" .. period
        local rec = ns.Sync:Get(key)
        local old = rec and HF.DecodePeon(rec.v)
        if not (old and old.source and old.source.addon and old.month == month) then old = nil end
        local d = self:MergedBoards(period, month, old, pause)
        local any = false
        for _, list in pairs(d.boards) do if #list > 0 then any = true break end end
        local v = HF.EncodeShared(d)
        if (any or old) and ns.Sync:Get(key) == rec and v ~= (rec and rec.v) and ns.Sync:CanWrite(key) and ns.Sync:Set(key, v) then
            wrote = wrote + 1
        end
    end
    return wrote
end

-- Last month's champion of each card: winner takes all, and a tie makes
-- everyone at the top a champion. { key = { n = best, winners = { { e, n, key }... } } }
function HF:Champions(month)
    month = month or HF.Month()
    local data = self:Boards("last", month)
    local out = {}
    for _, s in ipairs(self.STATS) do
        if not s.noChampion and HF.On(s.key) then
            local list = data.boards[s.key]
            local top = list[1] and list[1].n or 0
            if top > 0 then
                local winners = {}
                for _, p in ipairs(list) do
                    if p.n == top then winners[#winners + 1] = p else break end
                end
                out[s.key] = { n = top, winners = winners }
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Champion titles, recorded by officers (HW:<month> = "quests=Name,Name;kills=Name")
-- On the 2nd of a month (a day for everyone's numbers for the month before
-- to arrive) the first officer's copy online writes down that
-- month's champions. Only officers may write it, so a modified copy can't
-- give itself titles; Most Champion Wins counts these records.
------------------------------------------------------------------------
HF.RECORD_ON_DAY = 2 -- UTC day of the month: a day's lag so last month's numbers are all in

-- A guild using NGM Peon (GS:peon = "1", brought in with /ngm peon): NGM
-- Peon crowns the champions from Blizzard's numbers for everyone, and the
-- addon shows those (HW records in its code) instead of crowning its own,
-- so the game and Discord never name different winners.
function HF:PeonCrowns()
    return ns.Sync:Value("GS:peon") == "1"
end

function HF.EncodeChampions(champs)
    local parts = {}
    for _, s in ipairs(HF.STATS) do
        local c = champs[s.key]
        if c then
            local names = {}
            for i, p in ipairs(c.winners) do names[i] = p.key end
            parts[#parts + 1] = s.key .. "=" .. table.concat(names, ",")
        end
    end
    return table.concat(parts, ";")
end

-- "quests=A,B;kills=C" -> { quests = { "A", "B" }, kills = { "C" } }
function HF.DecodeChampions(v)
    local out = {}
    for k, names in (v or ""):gmatch("(%w+)=([^;]*)") do
        if HF.BY_KEY[k] and not HF.BY_KEY[k].noChampion then
            out[k] = {}
            for n in names:gmatch("[^,]+") do out[k][#out[k] + 1] = n end
        end
    end
    return out
end

function HF:RecordChampions(now, pause)
    now = now or ns.DB:Now()
    if not (ns.IsOfficer() and ns.Sync.readyFor) or self:PeonCrowns() then return false end
    if now < HF.CrownTime(HF.Month(now)) then return false end
    -- crown from the board everyone sees, brought up to date first (only the
    -- one crowned from: all three in one frame is a hitch in a big guild)
    self:ShareBoards(HF.Month(now), "last", pause)
    local last = HF.PrevMonth(HF.Month(now))
    local key = "HW:" .. last
    if ns.Sync:Get(key) then return self:Recount(now) end -- already crowned: maybe a recount
    local champs = self:Champions(HF.Month(now))
    if not next(champs) then return false end
    local ok = ns.Sync:Set(key, HF.EncodeChampions(champs))
    if ok then
        -- your copy crowned them: tell you they're ready to announce
        ns:Print(((ns.GOLD .. "%s's Hall of Fame champions have been crowned!|r You can now announce the winners: ")
            .. ("|cffffffff/ngm hof|r, then " .. ns.GOLD .. "Announce Champions|r.")):format(HF.MonthName(last)))
    end
    return ok
end

-- Recount: for a day after crowning (until 00:00 UTC on the 3rd), late
-- numbers can still change a winner. A category only changes when someone
-- not crowned has caught up with or passed the crowned number, so an officer
-- whose copy is missing numbers (which only ever makes them lower) can never
-- undo another officer's correction. The officer whose copy corrects it is
-- told, so they can announce the correction.
HF.RECOUNT = 86400

function HF:InRecount(now)
    now = now or ns.DB:Now()
    local at = HF.CrownTime(HF.Month(now))
    return now >= at and now < at + self.RECOUNT
end

function HF:Recount(now)
    now = now or ns.DB:Now()
    if not (ns.IsOfficer() and ns.Sync.readyFor and self:InRecount(now)) or self:PeonCrowns() then return false end
    local month = HF.Month(now)
    local last = HF.PrevMonth(month)
    local key = "HW:" .. last
    local rec = ns.Sync:Get(key)
    if not rec then return false end
    local recorded = HF.DecodeChampions(rec.v)
    local live = self:Champions(month)
    local data = self:Boards("last", month)
    local changed, notes = false, {}
    local final = {}
    for _, s in ipairs(self.STATS) do
        if not s.noChampion and HF.On(s.key) then
            local names = recorded[s.key] or {}
            local crownedN = -1
            local isWinner = {}
            for _, n in ipairs(names) do
                isWinner[n] = true
                for _, p in ipairs(data.boards[s.key] or {}) do
                    if p.key == n and p.n > crownedN then crownedN = p.n end
                end
            end
            -- crowned, but this copy has no numbers for any of the winners:
            -- it can't judge, so it leaves the category alone
            local caught = false
            if #names == 0 or crownedN >= 0 then
                for _, p in ipairs(data.boards[s.key] or {}) do
                    if not isWinner[p.key] and p.n > 0 and p.n >= crownedN then caught = true break end
                end
            end
            if caught and live[s.key] then
                final[s.key] = live[s.key]
                local was, now_ = {}, {}
                for i, n in ipairs(names) do was[i] = ns.ShortName(n) end
                for i, p in ipairs(live[s.key].winners) do now_[i] = ns.ShortName(p.key) end
                local w, nw = table.concat(was, " & "), table.concat(now_, " & ")
                if w ~= nw then
                    changed = true
                    notes[#notes + 1] = ("%s: %s (was %s)"):format(s.label, nw, w ~= "" and w or "nobody")
                end
            elseif #names > 0 then
                local winners = {}
                for i, n in ipairs(names) do winners[i] = { key = n } end
                final[s.key] = { winners = winners }
            end
        end
    end
    if not changed then return false end
    local ok = ns.Sync:Set(key, HF.EncodeChampions(final))
    if ok then
        ns:Print(((ns.GOLD .. "Recount:|r late numbers changed %s's Hall of Fame champions. %s. You may want to announce the correction (|cffffffff/ngm hof|r, " .. ns.GOLD .. "Announce Champions|r).")):format(
            HF.MonthName(last), table.concat(notes, "; ")))
    end
    return ok
end

-- Titles per person for a period: "all" (every recorded month), "month"
-- (titles handed out this month, i.e. last month's champions) or "last".
-- { [person] = count }
function HF:Wins(period, month)
    month = month or HF.Month()
    local want
    if period == "month" then want = HF.PrevMonth(month)
    elseif period == "last" then want = HF.PrevMonth(HF.PrevMonth(month)) end
    local out = {}
    for key, rec in pairs(ns.Sync:Store("guild") or {}) do
        local m = key:match("^HW:(%d+)$")
        if m and (not want or tonumber(m) == want) then
            for card, names in pairs(HF.DecodeChampions(rec.v)) do
                if HF.On(card) then -- cards turned off don't count
                    for _, n in ipairs(names) do out[n] = (out[n] or 0) + 1 end
                end
            end
        end
    end
    return out
end

------------------------------------------------------------------------
-- Social Butterfly: time in guild chat conversations
-- The day is cut into 15-minute blocks. A block counts when you said
-- something in guild chat AND another guildmate did too (talking to
-- yourself doesn't count), at most 8 blocks per (UTC) day. Ten messages in a
-- row count once, so spamming gets nothing. Kept per character on this
-- computer: Settings().hof[character].social = { total, day, today, block, me, them, counted }.
------------------------------------------------------------------------
HF.SOCIAL_BLOCK = 900
HF.SOCIAL_DAY_CAP = 8

local function SocialState()
    local st = MyState()
    st.social = st.social or { total = 0 }
    return st.social
end

-- `fromMe`: you said it; otherwise a guildmate did. `now` for tests.
function HF:SocialNote(fromMe, now)
    now = now or time()
    local s = SocialState()
    local block = math.floor(now / self.SOCIAL_BLOCK)
    if s.block ~= block then
        s.block, s.me, s.them, s.counted = block, false, false, false
    end
    local day = tonumber(date("!%Y%m%d", now))
    if s.day ~= day then s.day, s.today = day, 0 end
    if fromMe then s.me = true else s.them = true end
    if s.me and s.them and not s.counted and (s.today or 0) < self.SOCIAL_DAY_CAP then
        s.counted = true
        s.today = (s.today or 0) + 1
        s.total = (s.total or 0) + 1
        self.dirty = true
    end
end

function HF:SocialTotal()
    local me = Me()
    local st = me and (ns.DB:Settings().hof or {})[me]
    return st and st.social and st.social.total or 0
end

function HF:OnGuildChat(_, _, sender)
    if issecretvalue and issecretvalue(sender) then return end
    local who = ns.NormalizeName(sender)
    if not who then return end
    self:SocialNote(who == Me())
end

------------------------------------------------------------------------
-- When champions are crowned: 00:00 UTC on the 2nd of each month.
------------------------------------------------------------------------
-- Seconds since 1970 for a UTC date (no time zone involved).
local function UTCDay(y, m, d)
    y = (m <= 2) and (y - 1) or y
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local mp = (m + 9) % 12
    local doy = math.floor((153 * mp + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return (era * 146097 + doe - 719468) * 86400
end
HF.UTCDay = UTCDay

-- When `month`'s champions-of-the-month-before are crowned: the start of
-- the 2nd (the guild's time zone, or UTC).
function HF.CrownTime(month)
    local start = HF.MonthStart(month)
    if start then return start + (HF.RECORD_ON_DAY - 1) * 86400 end
    return UTCDay(math.floor(month / 100), month % 100, HF.RECORD_ON_DAY)
end

-- Where the crowning stands now:
-- { state = "waiting" | "tallying" | "due" | "crowned", won = month being
--   judged, at = crowning time (this month's), nextAt = the next one }
-- tallying: the month is over, champions are crowned at `at`;
-- due: crowning time has passed but no officer's addon has recorded them yet.
function HF:CrownStatus(now)
    now = now or ns.DB:Now()
    local month = HF.Month(now)
    local won = HF.PrevMonth(month)
    local at = HF.CrownTime(month)
    local y, m = math.floor(month / 100), month % 100
    local nextMonth = (m == 12) and ((y + 1) * 100 + 1) or (month + 1)
    local nextAt = HF.CrownTime(nextMonth)
    local recorded = ns.Sync:Get("HW:" .. won) ~= nil
    if recorded then
        return { state = "crowned", won = won, at = at, nextAt = nextAt, nextWon = month }
    end
    if now < at then
        return { state = "tallying", won = won, at = at, nextAt = at, nextWon = won }
    end
    -- a month with nobody's numbers never gets a record: treat it as crowned
    if not next(self:Champions(month)) then
        return { state = "waiting", won = won, at = at, nextAt = nextAt, nextWon = month }
    end
    return { state = "due", won = won, at = at, nextAt = nextAt, nextWon = month }
end

-- The champions officers recorded for last month, in HF:Champions' shape
-- (each winner with their number for that month), or nil before they're
-- recorded. Cards show these, so they always match the titles.
function HF:RecordedChampions(month)
    month = month or HF.Month()
    local rec = ns.Sync:Get("HW:" .. HF.PrevMonth(month))
    if not rec then return nil end
    local data = self:Boards("last", month)
    local out = {}
    for key, names in pairs(HF.DecodeChampions(rec.v)) do
        local winners, best = {}, 0
        for _, name in ipairs(names) do
            local p
            for _, q in ipairs(data.boards[key] or {}) do
                if q.key == name then p = q break end
            end
            local e = ns.Roster.byName[name]
            if not p and e then p = { e = e, n = 0, key = name } end
            if p then
                winners[#winners + 1] = p
                if p.n > best then best = p.n end
            end
        end
        if #winners > 0 then out[key] = { n = best, winners = winners } end
    end
    return out
end

------------------------------------------------------------------------
-- Champion titles: last month's recorded champions hold them all month.
------------------------------------------------------------------------
HF.MONTH_NAMES = { "January", "February", "March", "April", "May", "June", "July",
                   "August", "September", "October", "November", "December" }

function HF.MonthName(m)
    return HF.MONTH_NAMES[m % 100] or tostring(m)
end

-- The titles `full`'s person holds this month: list of stat labels, and the
-- month they were won in. Empty until officers have recorded them (the 2nd).
function HF:TitlesFor(full, month)
    month = month or HF.Month()
    local e = full and ns.Roster.byName[full]
    local person = e and (e.main or e.full) or full
    local won = HF.PrevMonth(month)
    local out = {}
    local rec = person and ns.Sync:Get("HW:" .. won)
    if not rec then return out, won end
    local champs = HF.DecodeChampions(rec.v)
    for _, s in ipairs(self:Cards()) do
        for _, n in ipairs(champs[s.key] or {}) do
            if n == person then out[#out + 1] = s.label break end
        end
    end
    return out, won
end

-- "November's Champion: Quests completed, Kills" (gold), or nil.
function HF:TitleText(full)
    local titles, won = self:TitlesFor(full)
    if #titles == 0 then return nil end
    return ((ns.GOLD .. "%s's Champion:|r %s")):format(HF.MonthName(won), table.concat(titles, ", "))
end

------------------------------------------------------------------------
-- Announcing the champions in guild chat (officers, by click)
-- HA:<month> = "<time>" remembers who last announced that month's champions
-- (the record's author), shared so every officer can see it.
------------------------------------------------------------------------
HF.CHAT_MAX = 255

-- Guild chat lines for `won`'s champions (people's short names): a heading,
-- then one line per category, each under 255.
--   Congrats to November's Hall of Fame champions!
--   Quests completed: Marc & Shawn
function HF:AnnounceLines(won)
    local rec = ns.Sync:Get("HW:" .. won)
    if not rec then return nil end
    local champs = HF.DecodeChampions(rec.v)
    local lines = { ("Congrats to %s's Hall of Fame champions!"):format(HF.MonthName(won)) }
    for _, s in ipairs(self:Cards()) do
        -- only current guildmates' names go into guild chat
        local short = {}
        for _, n in ipairs(champs[s.key] or {}) do
            local e = ns.Roster.byName[n]
            if e then short[#short + 1] = e.short end
        end
        if #short > 0 then lines[#lines + 1] = (s.label .. ": " .. table.concat(short, " & ")):sub(1, self.CHAT_MAX) end
    end
    if #lines == 1 then return nil end
    return lines
end

function HF:LastAnnounced(won)
    local rec = ns.Sync:Get("HA:" .. won)
    if not rec or (rec.v or "") == "" then return nil end
    return rec.t, rec.a
end

-- The announcement's state for the Announce tooltip, the same on every
-- officer's copy (both records are shared): { text, r, g, b } or nil.
--   "Last announced 2 Dec, 7 pm by Shawn."
--   "Corrected 2 Dec, 9 pm by Marc, AFTER Shawn last announced on 2 Dec, 7 pm. Announce again to post the correction."
function HF:AnnounceStatus(won)
    local t, by = self:LastAnnounced(won)
    if not t then return nil end
    local when = (ns.HallOfFameView and ns.HallOfFameView.When) or ns.FormatAgo
    local crowned = ns.Sync:Get("HW:" .. won)
    if crowned and crowned.t > t then
        return { text = ("Corrected %s by %s, AFTER %s last announced on %s. Announce again to post the correction."):format(
            when(crowned.t), ns.ShortName(crowned.a or "?"), ns.ShortName(by or "?"), when(t)), r = 1, g = 0.5, b = 0.3 }
    end
    return { text = ("Last announced %s by %s."):format(when(t), ns.ShortName(by or "?")), r = 0.6, g = 0.6, b = 0.6 }
end

function HF:CanAnnounce()
    return ns.IsOfficer() and ns.Sync:CanWrite("HA:" .. HF.PrevMonth(HF.Month()))
end

------------------------------------------------------------------------
-- Posting lines to guild chat (3.5): ONE LINE PER CLICK. On WoW: Forever an
-- addon may post guild chat only from a click: lines sent from a timer
-- (3.5.0-test11, test13) or from the chat event that shows our last line
-- (test14) were blocked, and one click's several lines arrive out of order
-- (test12). So the button is a secure macro button ("/g <line>", as if the
-- player typed it) holding one line at a time: the first click posts the
-- first line, and the button turns into "Next 2/5" (lit up) for the rest.
------------------------------------------------------------------------
HF.MACRO_MAX = 255     -- what one click runs
HF.POST_ABANDON = 300  -- a post nobody finishes is dropped after this long

local function GuildWord()
    local s = rawget(_G, "SLASH_GUILD1")
    return (type(s) == "string" and s ~= "") and s or "/g"
end

-- A line as the button's macro (never past MACRO_MAX)
function HF.MacroLine(text)
    local word = GuildWord() .. " "
    return word .. (text or ""):gsub("[\r\n]+", " "):sub(1, HF.MACRO_MAX - #word)
end

-- The post under way for this button, or nil
function HF:Posting(tag)
    local p = self.post
    if not p or p.tag ~= tag then return nil end
    if GetTime() - (p.at or 0) > self.POST_ABANDON then self.post = nil return nil end
    return p
end

-- The macro the button should hold now: the post's next line, or the first
-- line of a new post ("" for nothing).
function HF:PostMacro(tag, build)
    local p = self:Posting(tag)
    if p then return HF.MacroLine(p.lines[p.i]) end
    local lines = build()
    if not (lines and lines[1]) then return "" end
    return HF.MacroLine(lines[1])
end

-- { next = line number, total = lines } for a post under way, or nil
function HF:PostProgress(tag)
    local p = self:Posting(tag)
    return p and { next = p.i, total = #p.lines, lines = p.lines } or nil
end

-- Lines still to post (the next one included), or nil
function HF:PostingLeft(tag)
    local p = self:Posting(tag)
    return p and (#p.lines - p.i + 1) or nil
end

-- After the button's click ran its line: on to the next (true when this
-- click started a post).
function HF:PostRan(tag, build)
    local p = self:Posting(tag)
    if p then
        p.i, p.at = p.i + 1, GetTime()
        if p.i > #p.lines then
            self.post = nil
            ns:Print("Hall of Fame: posted, every line.")
        end
        return false
    end
    local lines = build() or {}
    self.lastPost = GetTime()
    if #lines > 1 then
        self.post = { tag = tag, lines = lines, i = 2, at = GetTime() }
        ns:Print(("Hall of Fame: line 1 of %d posted. Click |cffffd100Next|r on the same button for each next line (the game allows addons one chat line per click)."):format(#lines))
    end
    return true
end

-- Announce Champions: the button's macro now ("" when there's nothing to
-- post), and what to do after its click ran (the champions are marked
-- announced when a post starts).
function HF:AnnounceMacro()
    if not self:CanAnnounce() then return "" end
    local won = HF.PrevMonth(HF.Month())
    return self:PostMacro("announce", function() return self:AnnounceLines(won) end)
end

function HF:AnnounceRan()
    local won = HF.PrevMonth(HF.Month())
    if not self:AnnounceLines(won) then return end
    if self:PostRan("announce", function() return self:AnnounceLines(won) end) then
        ns.Sync:Set("HA:" .. won, tostring(ns.DB:Now()))
    end
end

------------------------------------------------------------------------
-- Posting one card in guild chat (whoever may announce champions, by
-- click, never automatic): a heading, its top 3 a line each, and where it
-- comes from, so guildmates without the NGM Addon see it. Sent by a secure
-- macro button (HF:PostMacro below): the game blocks addon guild chat
-- outside a click.
------------------------------------------------------------------------
HF.POST_TOP = 3
HF.POST_GAP = 30 -- seconds between posts from one copy: no chat floods


-- "November", "October" or "all time", for the period a card shows.
function HF.PeriodName(period, month)
    month = month or HF.Month()
    if period == "month" then return HF.MonthName(month) end
    if period == "last" then return HF.MonthName(HF.PrevMonth(month)) end
    return "all time"
end

-- The guild chat lines for one card (stat key) in a period: a heading, a
-- line per place, and where it's from (each under 255); nil when nobody is
-- on it. Only current guildmates' names go out.
--   HALL OF FAME: Fish caught (all time)
--   1. Marc 1,204
--   ...
--   Our guild leaderboards, kept by Nootropic Guild Manager (NGM Addon): get it on CurseForge or Wago to be on them!
function HF:PostLines(key, period, month)
    local stat = self.BY_KEY[key]
    if not stat then return nil end
    month = month or HF.Month()
    local list = self:Boards(period, month).boards[key] or {}
    local lines = { ("HALL OF FAME: %s (%s)"):format(stat.label, HF.PeriodName(period, month)) }
    for _, p in ipairs(list) do
        local e = p.e and ns.Roster.byName[p.e.full or ""]
        if e then lines[#lines + 1] = ("%d. %s %s"):format(#lines, e.short, HF.Format(stat, p.n)):sub(1, self.CHAT_MAX) end
        if #lines > self.POST_TOP then break end
    end
    if #lines == 1 then return nil end
    lines[#lines + 1] = "Our guild leaderboards, kept by Nootropic Guild Manager (NGM Addon): get it on CurseForge or Wago to be on them!"
    return lines
end

function HF:CanPost()
    return self:CanAnnounce()
end

-- Seconds until this copy may post again (0: now).
function HF:PostWait()
    return math.max(0, math.ceil((self.lastPost or -math.huge) + self.POST_GAP - GetTime()))
end

-- Sends one card to guild chat (call from a click). true, or false and why.
-- A card's Post button: its macro now ("" while it may not post), and
-- what to do after its click ran.
local function CardTag(key, period) return "card:" .. key .. ":" .. tostring(period) end

function HF:CardMacro(key, period)
    if not self:CanPost() then return "" end
    local tag = CardTag(key, period)
    if not self:PostingLeft(tag) and self:PostWait() > 0 then return "" end
    return self:PostMacro(tag, function() return self:PostLines(key, period) end)
end

function HF:CardRan(key, period)
    self:PostRan(CardTag(key, period), function() return self:PostLines(key, period) end)
end

function HF:CardPostingLeft(key, period) return self:PostingLeft(CardTag(key, period)) end
function HF:CardProgress(key, period) return self:PostProgress(CardTag(key, period)) end

function HF:Init()
    -- the statistics change with nearly every kill: note it, and share at
    -- most every 10 minutes
    ns:RegisterEvent("CRITERIA_UPDATE", function() HF.dirty = true end)
    ns:RegisterEvent("CHAT_MSG_GUILD", function(...) HF:OnGuildChat(...) end)
    local publish = ns.Safe(function() HF:Publish() end, "HallOfFame")
    C_Timer.After(30, publish)
    -- officers: last month's champions, once guildmates' numbers have synced
    local function record() ns.Spread(function(pause) HF:RecordChampions(nil, pause) end, "HallOfFame") end
    -- 2 to 3 minutes after login (staggered, so two officers logging in
    -- together don't both crown: the first one's record reaches the other)
    C_Timer.After(120 + math.random() * 60, record)
    C_Timer.NewTicker(3600, record)
    -- the Guild Master, without NGM Peon: when months start (their clock)
    local months = ns.Safe(function() HF:WriteMonths() end, "HallOfFame")
    C_Timer.After(60, months)
    C_Timer.NewTicker(3600, months)
    -- officers, without NGM Peon: the one board everyone sees
    -- one period at a time, half a second apart: all three in one frame is a
    -- visible hitch in a big guild
    local function share()
        for i, period in ipairs(HF.SHARE_PERIODS) do
            C_Timer.After((i - 1) * 0.5, function()
                ns.Spread(function(pause) HF:ShareBoards(nil, period, pause) end, "HallOfFame")
            end)
        end
    end
    C_Timer.After(90 + math.random() * 20, share)
    C_Timer.NewTicker(self.SHARE_EVERY, share)
    -- recount day: re-check soon after guildmates' late numbers arrive
    ns:On("HALL_OF_FAME_CHANGED", function()
        if ns.IsOfficer() and HF:InRecount() then ns.Debounce("hofrecount", 60, record) end
    end)
    C_Timer.NewTicker(self.PUBLISH_EVERY, function() if HF.dirty then publish() end end)
end
