--[[
    Nootropic Guild Manager - Rank tools (3.5, docs/RANKS.md)

    WoW: Forever forbids addons to change ranks or kick themselves
    (C_GuildInfo.SetGuildRankOrder was refused as forbidden in 3.5.0-test4).
    Promote, demote and remove are the game's secure slash commands
    (/gpromote, /gdemote, /gremove), which a secure button runs as a macro
    when the player clicks it (UI/RankToolsView.lua), as GRM's "macros" do.
    Each /gpromote or /gdemote moves someone one rank. One click runs at most
    255 characters (3.5.0-test6), so a click sends PER_CLICK lines, fewer
    when long names would pass that.

    Auto-rank rules, shared with NGM Peon (the same records both ways):
      AR:<id>       "m;<from>;<to>;<days>;<level>;<hours>;<link 0/1>": someone
                    on <from> meeting the conditions goes to <to> (empty: no
                    condition); "a;<hi>;<lo>;<to>": alts whose main is on a
                    rank from <hi> to <lo> go to <to>; "" = deleted
      AR:settings   "<promote 0/1>;<quiet days>"
      AN:<member>   NGM Peon's notice: "r;<to>" (a rule it can judge and the
                    game can't: Social Butterfly hours, linked), "a;<to>",
                    "q;<days>" (quiet in game and on Discord)
      KP:<member>   "1": keep as is, the rules skip them
    Rules, settings and marks: whoever the "Use the rank tools" row allows.
]]
local _, ns = ...
local RT = {}
ns.RankTools = RT

RT.PER_CLICK = 10   -- lines per click (the user's choice)
RT.MAX_BYTES = 255  -- what one click runs (3.5.0-test6)
RT.QUIET_MIN, RT.QUIET_MAX = 7, 365

-- The game's own slash words (localized), with the English ones as a fallback.
function RT.Slash(key, fallback)
    local s = rawget(_G, "SLASH_" .. key .. "1")
    return (type(s) == "string" and s ~= "") and s or fallback
end

-- The guildmate for a typed name, or nil. WoW: Forever names have two
-- parts: "Brindle Oak" (any case, extra spaces ignored) always works; the
-- first part alone ("Brindle") only when one guildmate has it.
function RT:Find(name)
    name = (name or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if name == "" then return nil end
    local first
    for _, e in ipairs(ns.Roster.members or {}) do
        local short = (e.short or ""):lower()
        if short == name or (e.full or ""):lower() == name then return e end
        if short:match("^(%S+)") == name then first = first and "many" or e end
    end
    return first ~= "many" and first or nil
end

-- The macro lines that move `name` from rank index `from` to `to` (0 = the
-- Guild Master; one /gdemote per step down, one /gpromote per step up).
function RT.Lines(name, from, to)
    local lines = {}
    local word = to > from and RT.Slash("GUILD_DEMOTE", "/gdemote") or RT.Slash("GUILD_PROMOTE", "/gpromote")
    for _ = 1, math.abs(to - from) do lines[#lines + 1] = word .. " " .. name end
    return lines
end

function RT.KickLine(name) return RT.Slash("GUILD_UNINVITE", "/gremove") .. " " .. name end

-- Who a line is about ("/gpromote Brindle Oak" -> "Brindle Oak")
local function Whom(line) return line:match("^%S+%s+(.+)$") or line end

-- The next click's lines (a look, the queue is left as it is): up to
-- PER_CLICK, never past MAX_BYTES together, and at most ONE line per
-- member: several /gpromote for one person in one click reach the server
-- together and two of them land on the same old rank, so a step is lost
-- (3.5.0-test10: Trial, Member, Member). Their next step goes next click.
-- Returns the lines and their places in the queue.
function RT.PeekBatch(queue)
    local out, at, bytes, who = {}, {}, 0, {}
    for i = 1, #queue do
        if #out >= RT.PER_CLICK then break end
        local name = Whom(queue[i])
        if not who[name] then
            local add = #queue[i] + (#out > 0 and 1 or 0)
            if #out > 0 and bytes + add > RT.MAX_BYTES then break end
            who[name] = true
            out[#out + 1], at[#at + 1] = queue[i], i
            bytes = bytes + add
        end
    end
    return out, at
end

-- The same lines, taken off the queue (after the click that ran them).
function RT.TakeBatch(queue)
    local out, at = RT.PeekBatch(queue)
    for k = #at, 1, -1 do table.remove(queue, at[k]) end
    return out
end

------------------------------------------------------------------------
-- Rules and settings
------------------------------------------------------------------------
local function Num(s, max)
    if s == "" then return nil end
    local n = tonumber(s)
    if not n or n < 0 or n > max then return false end
    return n
end

function RT.DecodeRule(id, v)
    local f = ns.Split(v or "", ";")
    if f[1] == "a" and #f == 4 then
        local hi, lo, to = tonumber(f[2]), tonumber(f[3]), tonumber(f[4])
        if not (hi and lo and to) or hi > lo or to == 0 then return nil end
        return { id = id, kind = "alts", hi = hi, lo = lo, to = to }
    end
    if f[1] == "m" and #f == 7 then
        local from, to = tonumber(f[2]), tonumber(f[3])
        local days, level, hours = Num(f[4], 365), Num(f[5], 80), Num(f[6], 200)
        if not (from and to) or to >= from or days == false or level == false or hours == false or (f[7] ~= "0" and f[7] ~= "1") then return nil end
        return { id = id, kind = "members", from = from, to = to, days = days, level = level, hours = hours, link = f[7] == "1" }
    end
    return nil
end

function RT.EncodeRule(r)
    if r.kind == "alts" then return ("a;%d;%d;%d"):format(r.hi, r.lo, r.to) end
    local function o(n) return n and tostring(n) or "" end
    return ("m;%d;%d;%s;%s;%s;%s"):format(r.from, r.to, o(r.days), o(r.level), o(r.hours), r.link and "1" or "0")
end

-- Every record of a type: the guild's, or NGM Peon's copy this character
-- keeps (S:Plan picks the newest), { key = rec }.
local function All(prefix)
    local out = {}
    for _, src in ipairs({ ns.Sync:Store("guild") or {}, ns.Sync.PeonOwn and ns.Sync:PeonOwn() or {} }) do
        for key in pairs(src) do
            if key:sub(1, #prefix) == prefix and not out[key] then out[key] = ns.Sync:Plan(key) end
        end
    end
    return out
end

function RT:Rules()
    local list = {}
    for key, rec in pairs(All("AR:")) do
        local id = key:sub(4)
        if id ~= "settings" and rec and (rec.v or "") ~= "" then
            local r = self.DecodeRule(id, rec.v)
            if r then list[#list + 1] = r end
        end
    end
    table.sort(list, function(a, b)
        if a.kind ~= b.kind then return a.kind == "members" end
        if a.kind == "members" and a.from ~= b.from then return a.from > b.from end
        if a.kind == "alts" and a.hi ~= b.hi then return a.hi < b.hi end
        return a.id < b.id
    end)
    return list
end

function RT:Settings()
    local rec = ns.Sync:Plan("AR:settings")
    local on, days = (rec and rec.v or ""):match("^([01]);(%d*)$")
    days = tonumber(days)
    if days and (days < self.QUIET_MIN or days > self.QUIET_MAX) then days = nil end
    return { enabled = on == "1", quietDays = days }
end

function RT:MayUse() return ns.DB:HasPerm("ranktools") end

-- The settings and the rules are the Guild Master's (3.6.8); the marks and the window stay with the rank tools row.
function RT:MayEdit() return ns.DB:IsGuildMaster() end

function RT:SaveSettings(enabled, quietDays)
    if not self:MayEdit() then return nil, "Only the Guild Master changes the auto-ranks." end
    if quietDays and (quietDays < self.QUIET_MIN or quietDays > self.QUIET_MAX) then return nil, "Quiet days: 7 to 365, or empty for off." end
    return ns.Sync:Set("AR:settings", (enabled and "1" or "0") .. ";" .. (quietDays and tostring(quietDays) or ""))
end

-- A new rule (a members rule replaces any for the same starting rank, as on NGM Peon).
function RT:AddRule(r)
    if not self:MayEdit() then return nil, "Only the Guild Master changes the auto-ranks." end
    local v = self.EncodeRule(r)
    if not self.DecodeRule("x", v) then return nil, "That rule doesn't work." end
    local id
    if r.kind ~= "alts" then
        for _, x in ipairs(self:Rules()) do if x.kind == "members" and x.from == r.from then id = x.id end end
    end
    id = id or (ns.Sync.Base36(ns.DB:Now()) .. ns.Sync.Base36(math.random(0, 1295))):sub(1, 12)
    if id == "settings" then id = id .. "1" end
    return ns.Sync:Set("AR:" .. id, v)
end

function RT:DeleteRule(id)
    if not self:MayEdit() then return nil, "Only the Guild Master changes the auto-ranks." end
    return ns.Sync:Set("AR:" .. id, "")
end

function RT:Kept(full)
    local rec = ns.Sync:Plan("KP:" .. (full or ""))
    return rec ~= nil and rec.v == "1"
end

function RT:SetKept(full, on)
    if not self:MayUse() then return nil, "Only those who may use the rank tools (Permissions)." end
    return ns.Sync:Set("KP:" .. full, on and "1" or "")
end

------------------------------------------------------------------------
-- Who the rules move, and who's gone quiet
------------------------------------------------------------------------
-- My rank index (0 = Guild Master): the game's own answer first
-- (GetGuildInfo's third value), else my roster entry; 99 when unknown.
function RT:MyRank()
    if GetGuildInfo then
        local ok, _, _, idx = pcall(GetGuildInfo, "player")
        if ok and type(idx) == "number" then return idx end
    end
    local me = ns.Roster.byName[ns.PlayerFullName()]
    return me and me.rankIndex or 99
end

-- May I move this member to rank `to`? (both below my own rank)
function RT:CanMove(e, to)
    local mine = self:MyRank()
    return e ~= nil and e.rankIndex > mine and to > mine and to ~= e.rankIndex
end

local function JoinedDays(full, now)
    local rec = ns.Sync:Get("JN:" .. full)
    local t = rec and tonumber((rec.v or ""):match("^(%d+)"))
    return t and math.floor((now - t) / 86400) or nil
end

local function PeonNotice(full)
    local rec = ns.Sync:Plan("AN:" .. full)
    local v = rec and rec.v or ""
    local kind, n = v:match("^([raq]);(%d+)$")
    return kind, tonumber(n)
end

-- { suggestions = { { e, to, why } }, notices = { { e, days } } }: what the
-- rules say now, from the game's own knowledge, plus NGM Peon's notices for
-- what only it knows. Never the Guild Master; never anyone kept as is.
function RT:Evaluate(now)
    now = now or ns.DB:Now()
    local settings, rules = self:Settings(), self:Rules()
    local ranks = ns.DB.GuildRanks and ns.DB:GuildRanks() or {}
    local lowest = 0
    for _, r in ipairs(ranks) do if r.index > lowest then lowest = r.index end end
    local peonGuild = ns.Sync.PeonGuild and ns.Sync:PeonGuild()
    local out = { suggestions = {}, notices = {} }
    local seen = {}
    local function suggest(e, to, why)
        if seen[e.full] or to == e.rankIndex or to == 0 then return end
        seen[e.full] = true
        out.suggestions[#out.suggestions + 1] = { e = e, to = to, why = why }
    end
    for _, e in ipairs(ns.Roster.members or {}) do
        if e.rankIndex ~= 0 and not self:Kept(e.full) and settings.enabled then
            -- 3.6.20: an alt follows the alt rules only. A member rule ("Initiate
            -- up to Member") also matched alts, so they were sent up past Alt to
            -- Member and the next run sent them back down.
            local root = ns.DB:RootOf(e.full)
            local main = root ~= e.full and ns.Roster.byName[root]
            local altRule
            if main then
                for _, r in ipairs(rules) do
                    if r.kind == "alts" and main.rankIndex >= r.hi and main.rankIndex <= r.lo then altRule = r break end
                end
            end
            if altRule then
                suggest(e, altRule.to, ("alt of %s"):format(main.short))
            else
                for _, r in ipairs(rules) do
                    if r.kind == "members" and r.from == e.rankIndex then
                        if r.hours or r.link then
                            -- only NGM Peon can judge these
                            local kind, to = PeonNotice(e.full)
                            if kind == "r" and to == r.to then suggest(e, r.to, "auto-rank rule (NGM Peon)") end
                        else
                            local days = r.days and JoinedDays(e.full, now)
                            local ok = (not r.days or (days and days >= r.days)) and (not r.level or e.level >= r.level)
                            if ok then suggest(e, r.to, "auto-rank rule") end
                        end
                    end
                end
            end
        end
    end
    -- quiet: NGM Peon's (game and Discord) once it has sent its notices (a
    -- 3.5 NGM Peon); before that, or without NGM Peon, the game's last online
    local peonNotices = false
    if peonGuild then
        for _ in pairs(All("AN:")) do peonNotices = true break end
    end
    if peonNotices then
        for _, e in ipairs(ns.Roster.members or {}) do
            local kind, days = PeonNotice(e.full)
            if kind == "q" then out.notices[#out.notices + 1] = { e = e, days = days } end
        end
    elseif settings.quietDays then
        local people = {}
        for _, e in ipairs(ns.Roster.members or {}) do
            local root = ns.DB:RootOf(e.full)
            local p = people[root] or { best = e, hours = e.online and 0 or (e.lastOnline or 0) }
            if e.rankIndex < p.best.rankIndex then p.best = e end
            local h = e.online and 0 or (e.lastOnline or 0)
            if h < p.hours then p.hours = h end
            people[root] = p
        end
        for _, p in pairs(people) do
            local days = math.floor(p.hours / 24)
            if days >= settings.quietDays and p.best.rankIndex ~= 0 and p.best.rankIndex < lowest then
                out.notices[#out.notices + 1] = { e = p.best, days = days }
            end
        end
    end
    table.sort(out.suggestions, function(a, b) return a.e.short < b.e.short end)
    table.sort(out.notices, function(a, b) if a.days ~= b.days then return a.days > b.days end return a.e.short < b.e.short end)
    return out
end

-- The notice line, as NGM Peon words it in the officer channel (without its
-- ▼: the game's fonts have no such character, it shows as a box).
function RT.NoticeLine(n)
    return ("%s (%s) hasn't been active in game or on Discord for %d days."):format(n.e.short, n.e.rank or "?", n.days)
end

------------------------------------------------------------------------
-- Turning changes into macro lines
------------------------------------------------------------------------
-- changes: { { e =, to = } } -> the lines, skipping what I may not do.
function RT:LinesFor(changes)
    local lines, skipped = {}, 0
    for _, c in ipairs(changes) do
        if self:CanMove(c.e, c.to) then
            for _, l in ipairs(self.Lines(ns.ChatName and ns.ChatName(c.e.full) or c.e.short, c.e.rankIndex, c.to)) do lines[#lines + 1] = l end
        else
            skipped = skipped + 1
        end
    end
    return lines, skipped
end

-- Kicks: those below my rank, when the game lets my rank remove members.
function RT:KickLines(members)
    local lines, skipped = {}, 0
    local can = not CanGuildRemove or CanGuildRemove()
    local mine = self:MyRank()
    for _, e in ipairs(members) do
        if can and e.rankIndex > mine then lines[#lines + 1] = self.KickLine(ns.ChatName and ns.ChatName(e.full) or e.short)
        else skipped = skipped + 1 end
    end
    return lines, skipped
end

------------------------------------------------------------------------
-- The in-game notice (3.6.8): with Suggest promotions on, every copy whose
-- rank may use the rank tools is told who the rules would move, as NGM
-- Peon tells the officer channel. Once per change, at most every 10 minutes.
------------------------------------------------------------------------
local lastTold, lastSig = 0, ""
local function Tell()
    if not (RT:Settings().enabled and RT:MayUse()) then return end
    local ev = RT:Evaluate()
    if #ev.suggestions == 0 then lastSig = "" return end
    local parts = {}
    for _, s in ipairs(ev.suggestions) do parts[#parts + 1] = s.e.full .. ">" .. s.to end
    table.sort(parts)
    local sig = table.concat(parts, ",")
    local now = ns.DB:Now()
    if sig == lastSig or now - lastTold < 600 then return end
    lastSig, lastTold = sig, now
    ns:Print(("Rank Tools: %d %s the auto-rank rules would move. Open Rank Tools (/ngm ranktools) to apply %s."):format(
        #ev.suggestions, #ev.suggestions == 1 and "member" or "members", #ev.suggestions == 1 and "it" or "them"))
end
function RT:Init()
    ns:On("ROSTER_UPDATED", function() ns.Debounce("ranktoolstell", 8, Tell) end)
    ns:On("RANKS_CHANGED", function() ns.Debounce("ranktoolstell", 8, Tell) end)
end
