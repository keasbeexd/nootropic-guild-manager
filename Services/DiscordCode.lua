--[[
    Nootropic Guild Manager - NGM Peon setup code (3.0)
    The Guild Master's copy makes a short code for NGM Peon's /ngm setup in
    Discord. It carries what Blizzard's web API can't: the guild's rank
    names, and which ranks the game marks Officer and Invite Member.

        NGM1.<payload, base64url>.<adler-32 of the payload, 8 hex digits>

    The payload is lines: region (us/eu), guild name, then one line per rank
    (rank 0 first): two flags ("O" Officer or "-", "I" Invite or "-"), a
    colon, the rank name. NGM Peon reads it in ngm-hub's src/setupcode.ts;
    tests/test_discord_code.lua checks both sides make the same code.

    The code proves nothing by itself: NGM Peon still has the Guild Master
    sign in with Battle.net (the update code: the Guild Master or an officer;
    an officer's ranks are left out).

    NGM2, the update code (pasted on the dashboard's Sync tab, step 2), is NGM1's
    lines, an empty line, then what changed in game:
        since<TAB>t                 changes after this time (0 = everything)
        upto<TAB>t                  when the code was made
        hours<TAB>n<TAB>c,c,...     people sharing hours, then the 84 When we
                                    play counts (7 days x 12 two-hour blocks,
                                    server time, Monday first), as the Overview
        R<TAB>key<TAB>t<TAB>author<TAB>value   main/alt (M) and roles (RL)
        reset<TAB>daily<TAB>weekly  the game's next resets (3.1; 0 = unknown)
        motd<TAB>t<TAB>text         the guild's message of the day as this game
                                    last read it (3.5, for NGM Peon's {motd}
                                    tag; the Guild Master's and officers' codes)
        addon<TAB>name,name,...     guildmates seen with the NGM Addon (3.5.4,
                                    the Hall of Fame's "Linking and NGM Addon
                                    required" and NGM Peon's Get connected;
                                    the Guild Master's and officers' codes)
        H<TAB>starts<TAB>ends<TAB>title<TAB>description
                                    the game's holidays, next 30 days (3.1;
                                    Services/GameCalendar.lua); reset and H
                                    from the Guild Master's and officers'
                                    codes only, and only from a fresh read
    Times are server time in seconds, in base 36. Only changes are sent:
    since = what NGM Peon last said it has, else the last code made, less two
    weeks (a code made but never pasted is covered). Newest wins on both
    sides, so sending something twice is harmless. /ngm discord all sends
    everything; /ngm discord setup makes the short NGM1 code.

    ns.DiscordCode:Make(region, guild, ranks) -> code
    ns.DiscordCode:MakeUpdate(region, guild, ranks, update) -> code
    ns.DiscordCode:ForMyGuild(mode)           -> code, or nil and why
                                                 (mode: nil, "all" or "setup");
                                                 update codes also: everything?,
                                                 how many records, since when
]]
local _, ns = ...
local DC = {}
ns.DiscordCode = DC

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

-- Two characters for every 12 bits: a big guild's update is megabytes, and
-- the game stops a script that runs too long.
local PAIR = {}
for i = 0, 4095 do
    local hi, lo = math.floor(i / 64), i % 64
    PAIR[i] = B64:sub(hi + 1, hi + 1) .. B64:sub(lo + 1, lo + 1)
end

-- base64url, no padding. Arithmetic only (no bit library needed).
function DC.Base64Url(s)
    local out, n, k = {}, #s, 0
    local whole = n - n % 3
    local byte = string.byte
    for i = 1, whole, 3 do
        local a, b, c = byte(s, i, i + 2)
        local low = b % 16
        out[k + 1] = PAIR[a * 16 + (b - low) / 16]
        out[k + 2] = PAIR[low * 256 + c]
        k = k + 2
    end
    if n - whole == 1 then
        out[k + 1] = PAIR[byte(s, n) * 16]
    elseif n - whole == 2 then
        local a, b = byte(s, n - 1, n)
        out[k + 1] = PAIR[a * 16 + math.floor(b / 16)]
        out[k + 2] = PAIR[b % 16 * 256]:sub(1, 1)
    end
    return table.concat(out)
end

-- Adler-32 as 8 hex digits, written as two halves (the game's string.format
-- can't print numbers past 2^31 in hex).
function DC.Adler32(s)
    local a, b, n = 1, 0, #s
    local byte = string.byte
    local i = 1
    while i + 7 <= n do
        local c1, c2, c3, c4, c5, c6, c7, c8 = byte(s, i, i + 7)
        b = (b + 8 * a + 8 * c1 + 7 * c2 + 6 * c3 + 5 * c4 + 4 * c5 + 3 * c6 + 2 * c7 + c8) % 65521
        a = (a + c1 + c2 + c3 + c4 + c5 + c6 + c7 + c8) % 65521
        i = i + 8
    end
    for j = i, n do
        a = (a + byte(s, j)) % 65521
        b = (b + a) % 65521
    end
    return ("%04x%04x"):format(b, a)
end


local function B36(n)
    n = math.floor(n)
    if n <= 0 then return "0" end
    local d, out = "0123456789abcdefghijklmnopqrstuvwxyz", {}
    while n > 0 do
        local r = n % 36
        table.insert(out, 1, d:sub(r + 1, r + 1))
        n = math.floor(n / 36)
    end
    return table.concat(out)
end
DC.B36 = B36

local function RankLines(region, guild, ranks)
    local lines = { region, guild }
    for _, r in ipairs(ranks) do
        lines[#lines + 1] = (r.officer and "O" or "-") .. (r.invite and "I" or "-") .. ":" .. r.name
    end
    return lines
end

-- ranks: { { name =, officer =, invite = }, ... } in rank order, 0 first
function DC:Make(region, guild, ranks)
    local payload = table.concat(RankLines(region, guild, ranks), "\n")
    return "NGM1." .. DC.Base64Url(payload) .. "." .. DC.Adler32(payload)
end

-- The hours line's value ("<sharing>\t<count>,<count>,..."), as NGM Peon
-- hashes it to say which grid it has.
function DC.HoursValue(hours)
    local c = {}
    for i = 1, 84 do c[i] = B36(hours.counts[i] or 0) end
    return B36(hours.sharing) .. "\t" .. table.concat(c, ",")
end

-- update: { since =, upto =, hours = { sharing =, counts = {84} } or nil,
--           records = { { key =, v =, t =, a = }, ... },
--           tabard = { bg =, border = } (hex) or nil,
--           calendar = { daily =, weekly =, holidays = { { starts =, ends =, title =, description = } } } or nil }
local function Flat(s, max) return (((s or ""):gsub("[\t\r\n]+", " "):gsub("|", "/")):sub(1, max)) end
DC.MAX_HOLIDAYS = 30
function DC:MakeUpdate(region, guild, ranks, update)
    local lines = RankLines(region, guild, ranks)
    lines[#lines + 1] = ""
    lines[#lines + 1] = "since\t" .. B36(update.since)
    lines[#lines + 1] = "upto\t" .. B36(update.upto)
    -- 3.1: which NGM Addon made it, so NGM Peon only sends 3.1's records to copies that take them
    if update.version then lines[#lines + 1] = "ver\t" .. update.version end
    -- 3.1: how far this game has NGM Peon's news, so its dashboard can say what isn't in game yet
    if update.got and update.got > 0 then lines[#lines + 1] = "got\t" .. B36(update.got) end
    if update.hours then lines[#lines + 1] = "hours\t" .. DC.HoursValue(update.hours) end
    -- the tabard's colours, for NGM Peon's accent (left out while unknown)
    if update.tabard and update.tabard.bg and update.tabard.border then
        lines[#lines + 1] = "accent\t" .. update.tabard.bg .. "," .. update.tabard.border
            .. (update.tabard.emblem and ("," .. update.tabard.emblem) or "")
    end
    for _, r in ipairs(update.records) do
        lines[#lines + 1] = "R\t" .. r.key .. "\t" .. B36(r.t) .. "\t" .. r.a .. "\t" .. r.v
    end
    if update.motd then lines[#lines + 1] = "motd\t" .. B36(update.motd.at) .. "\t" .. Flat(update.motd.text, 255) end
    if update.addon then lines[#lines + 1] = "addon\t" .. table.concat(update.addon, ",") end
    local cal = update.calendar
    if cal then
        lines[#lines + 1] = "reset\t" .. B36(cal.daily or 0) .. "\t" .. B36(cal.weekly or 0)
        for i, h in ipairs(cal.holidays or {}) do
            if i > DC.MAX_HOLIDAYS then break end
            lines[#lines + 1] = "H\t" .. B36(h.starts) .. "\t" .. B36(h.ends) .. "\t" .. Flat(h.title, 100) .. "\t" .. Flat(h.description, 300)
        end
    end
    local payload = table.concat(lines, "\n")
    return "NGM2." .. DC.Base64Url(payload) .. "." .. DC.Adler32(payload)
end

-- An update of any size, as the codes to send in order (3.6.18). NGM Peon
-- takes a code of limited size, and what a guild sends grows with it (every
-- copy of the addon has its own bank donation record), so a big one goes in
-- parts. What other records depend on goes first (settings, then events),
-- the bulky donation records last. Only the last part says how far the
-- update reaches (upto) and carries the lines that aren't records: until it
-- arrives, NGM Peon doesn't count the update as complete.
DC.PART_BYTES = 250000  -- of records, before base64 (NGM Peon takes 400,000 characters or more)
DC.PART_RECORDS = 2500
local FIRST = { GS = 1, AR = 1, BC = 2, EG = 2, BH = 4 }
local function RecordOrder(r) return FIRST[r.key:match("^(%u+):") or ""] or 3 end
local function RecordSize(r) return #r.key + #r.a + #r.v + 16 end

function DC:MakeParts(region, guild, ranks, update)
    local sorted, place = {}, {}
    for i, r in ipairs(update.records) do sorted[i] = r; place[r] = i end
    table.sort(sorted, function(x, y)
        local ox, oy = RecordOrder(x), RecordOrder(y)
        if ox ~= oy then return ox < oy end
        return place[x] < place[y]
    end)
    local parts, cur, size = {}, {}, 0
    for _, r in ipairs(sorted) do
        local n = RecordSize(r)
        if #cur > 0 and (size + n > self.PART_BYTES or #cur >= self.PART_RECORDS) then
            parts[#parts + 1] = cur
            cur, size = {}, 0
        end
        cur[#cur + 1] = r
        size = size + n
    end
    if #parts == 0 then return { self:MakeUpdate(region, guild, ranks, update) } end
    local codes = {}
    for i, records in ipairs(parts) do
        codes[i] = self:MakeUpdate(region, guild, ranks, { since = update.since, upto = update.since, records = records, version = update.version })
    end
    local last = {}
    for k, v in pairs(update) do last[k] = v end
    last.records = cur
    codes[#codes + 1] = self:MakeUpdate(region, guild, ranks, last)
    return codes
end

-- The donation records worth sending (3.6.18). Every copy of the addon has one
-- (BH:<member>) and they mostly say the same: NGM Peon, like the game's own
-- boards, takes the highest number per donor over all of them. So only the
-- few that hold those highest numbers go, picked from every record this game
-- has, not only the changed ones: a record left out before is sent as soon as
-- the one that covered for it no longer does. Officers' updates only (a
-- member's carries just their own). NGM Peon refuses a record whose author
-- isn't in the guild, so those don't count for anyone else's.
function DC:Tallies(records)
    local byName = ns.Roster and ns.Roster.byName
    if not byName or not next(byName) then return records end
    local out, tallies = {}, {}
    for _, r in ipairs(records) do
        if not r.key:find("^BH:") then out[#out + 1] = r end
    end
    local numbers = {} -- "a,b,c,d,e,f" -> the six numbers
    local best = {}    -- month -> donor -> the six highest
    for key, rec in pairs(ns.Sync:Store("guild") or {}) do
        local who = key:match("^BH:(.+)$")
        local month, rest = (rec.v or ""):match("^1;(%d+);(.*)$")
        if who and month and rest ~= "" and rec.a == who and byName[who] and (rec.t or 0) > 0 and ns.Sync.ValidValue("BH", rec.v) then
            local donors = best[month] or {}
            best[month] = donors
            local t = { rec = { key = key, v = rec.v, t = rec.t, a = rec.a }, rows = {}, score = 0 }
            for donor, text in rest:gmatch("([^~/]+)~([^/]*)") do
                local n = numbers[text]
                if not n then
                    n = {}
                    for x in text:gmatch("[^,]+") do n[#n + 1] = tonumber(x, 36) or 0 end
                    for i = #n + 1, 6 do n[i] = 0 end
                    numbers[text] = n
                end
                local top = donors[donor]
                if not top then top = { 0, 0, 0, 0, 0, 0 } donors[donor] = top end
                for i = 1, 6 do if n[i] > top[i] then top[i] = n[i] end end
                t.rows[#t.rows + 1] = { top, n }
            end
            tallies[#tallies + 1] = t
        end
    end
    for _, t in ipairs(tallies) do
        for _, row in ipairs(t.rows) do
            local top, n = row[1], row[2]
            for i = 1, 6 do if n[i] > 0 and n[i] == top[i] then t.score = t.score + 1 end end
        end
    end
    table.sort(tallies, function(x, y)
        if x.score ~= y.score then return x.score > y.score end
        return x.rec.key < y.rec.key
    end)
    local held = {} -- top -> which of its six numbers a chosen record has
    for _, t in ipairs(tallies) do
        local needed = false
        for _, row in ipairs(t.rows) do
            local top, n = row[1], row[2]
            local h = held[top]
            if not h then h = {} held[top] = h end
            for i = 1, 6 do if n[i] > 0 and n[i] == top[i] and not h[i] then h[i], needed = true, true end end
        end
        if needed then out[#out + 1] = t.rec end
    end
    return out
end

-- A code to copy and paste is one piece, so a huge one leaves out some
-- of the other copies' donation records (NGM Desktop sends them all).
DC.PASTE_BYTES = 600000
function DC:FitPaste(records)
    local size = 0
    for _, r in ipairs(records) do size = size + RecordSize(r) end
    if size <= self.PASTE_BYTES then return records end
    local mine, out = "BH:" .. ((ns.PlayerFullName and ns.PlayerFullName()) or ""), {}
    for _, r in ipairs(records) do
        if size > self.PASTE_BYTES and r.key:find("^BH:") and r.key ~= mine then
            size = size - RecordSize(r)
        else out[#out + 1] = r end
    end
    return out
end

-- The guild's message of the day (3.5), for NGM Peon's {motd} tag: kept
-- with the guild as { text, at } (at = when this game first saw it). The
-- game lets addons read it only while it restricts nothing (combat,
-- encounters, chat lockdown), like the Guild Info; the GUILD_MOTD event's
-- text is secret during chat lockdown, so it's skipped then.
function DC:ReadMotd(text)
    local g = ns.DB:Guild()
    if not g then return nil end
    if text == nil then
        if ns.GuildRules and ns.GuildRules.Restricted and ns.GuildRules.Restricted() then return g.motd end
        local get = C_GuildInfo and C_GuildInfo.GetMOTD
        if not get then return g.motd end
        local ok, t = pcall(get)
        if not ok then return g.motd end
        text = t
    end
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return g.motd end
    text = Flat(text, 255)
    if not g.motd or g.motd.text ~= text then g.motd = { text = text, at = ns.DB:Now() } end
    return g.motd
end

-- The game's resets and holidays for NGM Peon (Discord Events), from a read
-- in the last two days; nil without one.
DC.CALENDAR_FRESH = 2 * 86400
-- Guildmates seen with the NGM Addon (3.5.4): what Find shows (any of a
-- person's characters syncing). Only from officers' copies: NGM Peon only
-- takes it from the Guild Master's and officers' codes.
function DC:AddonUsers()
    if not (ns.IsOfficer and ns.IsOfficer()) then return nil end
    local out = {}
    for _, e in ipairs((ns.Roster and ns.Roster.members) or {}) do
        local name = (e.full or ""):gsub("[,\t\r\n]", "")
        if e.hasAddon and name ~= "" and #name <= 60 then out[#out + 1] = name end
    end
    table.sort(out)
    return out
end

function DC:Calendar()
    local GC = ns.GameCalendar
    local got = GC and GC:Get()
    local now = ns.DB:Now()
    if not got or now - (got.at or 0) > self.CALENDAR_FRESH then return nil end
    local r = GC:Resets(now)
    local holidays = {}
    for _, h in ipairs(got.holidays or {}) do
        if h.ends > now then holidays[#holidays + 1] = h end
    end
    return { daily = r.daily, weekly = r.weekly, holidays = holidays }
end

DC.OVERLAP = 14 * 86400 -- before NGM Peon's word: a code made but never pasted is covered
DC.ARRIVAL = 7 * 86400  -- after it: a record written days before it reached the Guild Master's game is covered

-- Main/alt and roles records changed after `since`, oldest first.
function DC:Changes(since)
    local out = {}
    local store = ns.Sync:Store("guild") or {}
    for key, rec in pairs(store) do
        local typ = key:match("^(%u+):")
        -- 3.1: events made in game and sign-ups too (not NGM Peon's own copies)
        -- 3.2: the Guild Master's rules (GS:perm_ / feat_ / lock_), so NGM Peon applies them too
        local rule = typ == "GS" and (key:find("^GS:perm_") or key:find("^GS:feat_") or key:find("^GS:lock_"))
        -- 3.5: auto-rank rules and keep-as-is marks made in game (NGM Peon takes them from whoever may use the rank tools)
        local ranks = (typ == "AR" or typ == "KP") and rec.a ~= (ns.Sync.PEON or "NGM Peon")
        -- 3.6: the guild bank (stock, requests, needs, bank character consent, its settings); NGM Peon only reads it
        local bank = typ == "BK" or typ == "BD" or typ == "BC" or typ == "BR" or typ == "BH" or (typ == "GS" and key:find("^GS:bank_") ~= nil)
        if (typ == "M" or typ == "RL" or typ == "EG" or rule or ranks or bank or (typ == "ES" and rec.a ~= (ns.Sync.PEON or "NGM Peon"))) and (rec.t or 0) > since and rec.a and rec.a ~= ""
            and ns.Sync.ValidValue(typ, rec.v) then
            out[#out + 1] = { key = key, v = rec.v or "", t = rec.t, a = rec.a }
        end
    end
    for _, r in ipairs(self:Joins(since)) do out[#out + 1] = r end
    table.sort(out, function(x, y) if x.t ~= y.t then return x.t < y.t end return x.key < y.key end)
    return out
end

-- Join dates (JN, officer records read from the guild log) for NGM Peon's
-- auto-ranks ("days in the guild"): Blizzard's roster has none. Officers and
-- the Guild Master only. All of them for members still in the guild when NGM
-- Peon has fewer than this copy knows (its code says how many it has:
-- g.peon.joins), so they go once; after that only new ones.
function DC:Joins(since)
    if not (ns.IsOfficer and ns.IsOfficer()) then return {} end
    local byName = ns.Roster and ns.Roster.byName or {}
    local store = ns.Sync:Store("officer") or {}
    local all = {}
    for key, rec in pairs(store) do
        local member = key:match("^JN:(.+)$")
        if member and byName[member] and rec.a and rec.a ~= ""
            and (rec.v or ""):match("^%d+;") and ns.Sync.ValidValue("JN", rec.v) then
            all[#all + 1] = { key = key, v = rec.v, t = rec.t or 0, a = rec.a }
        end
    end
    local peon = (ns.DB:Guild() or {}).peon or {}
    if since == 0 or not peon.joins or peon.joins < #all then return all end
    local out = {}
    for _, r in ipairs(all) do if r.t > since then out[#out + 1] = r end end
    return out
end

-- The Overview's When we play, counted as its default view (active in 30
-- days, a player's characters once): 84 counts, Monday 00:00 first.
function DC:Hours()
    if not (ns.OverviewView and ns.OverviewView.Census) then return nil end
    local c = ns.OverviewView:Census(30, false)
    local counts = {}
    for k = 0, 83 do counts[k + 1] = c.heat[k] or 0 end
    return { sharing = c.sharing or 0, counts = counts }
end

local REGIONS = { [1] = "us", [3] = "eu" }

function DC:Region()
    local ok, id = pcall(function() return GetCurrentRegion and GetCurrentRegion() end)
    return ok and REGIONS[id] or nil
end

-- The code for the player's own guild. Only the Guild Master's game is
-- sure to see every rank's settings, so only the Guild Master makes the
-- setup code. An officer may make the update code: NGM Peon takes
-- everything in it but the ranks (their game may not see every rank's
-- settings, so those it doesn't know go as "--").
-- The guild's ranks as the game has them: { { name, officer, invite } }, or nil and why.
function DC:MyRanks(guess)
    local ranks = {}
    for _, r in ipairs(ns.DB:GuildRanks()) do
        local f = r.index == 0 and { officer = true, invite = true } or ns.Sync:RankFlags(r.index)
        if not f and guess then f = { officer = false, invite = false } end
        if not f then
            return nil, "The game isn't sharing your ranks' settings right now. Open the guild window's rank settings once, then try again."
        end
        if r.name:find("\n", 1, true) then return nil, "A rank name has a line break in it." end
        ranks[#ranks + 1] = { name = r.name, officer = f.officer, invite = f.invite }
    end
    if #ranks < 2 then return nil, "The game hasn't loaded your guild's ranks yet. Try again in a moment." end
    return ranks
end

function DC.RankSignature(ranks)
    local parts = {}
    for i, r in ipairs(ranks) do parts[i] = (r.officer and "O" or "-") .. (r.invite and "I" or "-") .. r.name end
    return table.concat(parts, "\n")
end

function DC:ForMyGuild(mode)
    local guild = GetGuildInfo and GetGuildInfo("player")
    if not guild then return nil, "You're not in a guild." end
    local gm = ns.DB.IsGuildMaster and ns.DB:IsGuildMaster()
    if not gm and mode == "setup" then
        return nil, "Only the Guild Master can make the setup code: only their game sees every rank's settings."
    end
    if not gm and not (ns.IsOfficer and ns.IsOfficer() and (not ns.DB.HasPerm or ns.DB:HasPerm("peoncode"))) then
        return nil, "Your rank can't make codes for NGM Peon (the Guild Master's Permissions). Ask someone who can (Sync tab, step 2)."
    end
    local region = self:Region()
    if not region then return nil, "NGM Peon serves the US and EU regions only, for now." end
    local ranks, why = self:MyRanks(not gm)
    if not ranks then return nil, why end
    if mode == "setup" then return self:Make(region, guild, ranks) end
    -- the update code: only what changed since NGM Peon last had it all
    local g = ns.DB:Guild() or {}
    g.peon = g.peon or {}
    local upto = ns.DB:Now()
    local since = 0
    if mode ~= "all" then
        if g.peon.has then since = math.max(0, g.peon.has - self.ARRIVAL)
        elseif g.peon.made then since = math.max(0, g.peon.made - self.OVERLAP) end
    end
    local changes = self:Changes(since)
    local records = self:FitPaste(self:Tallies(changes))
    -- the When we play grid only when NGM Peon's differs (or everything was asked for)
    local hours = self:Hours()
    if hours and since > 0 and g.peon.hoursHash and ns.Sync.Hash(self.HoursValue(hours)) == g.peon.hoursHash then hours = nil end
    -- (not "ns.Accent and ns.Accent:Tabard()": that keeps only the first colour)
    local bg, border, emblem
    if ns.Accent then bg, border, emblem = ns.Accent:Tabard() end
    local tabard = (bg and border) and { bg = bg, border = border, emblem = emblem } or nil
    local code = self:MakeUpdate(region, guild, ranks, { since = since, upto = upto, hours = hours, records = records, tabard = tabard, calendar = self:Calendar(), motd = self:ReadMotd(), addon = self:AddonUsers(), version = ns.version, got = self:PeonGot() })
    g.peon.made = upto
    if gm then g.peon.ranks = self.RankSignature(ranks) end
    return code, nil, since == 0, #changes, since
end

------------------------------------------------------------------------
-- The code from NGM Peon (/ngm peon): NGMP1.<base64url>.<adler-32>
--   region, guild, has<TAB>t, [hours<TAB>hash], [mine<TAB>t (3.1: how far NGM
--   Peon has this computer's own changes)], [at<TAB>t (3.1: when it was made;
--   the next NGM2 sends the newest back as got)], R<TAB>key<TAB>t<TAB>author<TAB>value
--   (records: M main/alt, RL Tank/Healer/DPS, CN a linked member's @Discord name,
--   HW a month's Hall of Fame champions, GS:peon = "1": NGM Peon crowns them)
-- (ngm-hub's src/records/addoncode.ts makes it). Its records are taken as
-- if the player pasting it had passed them on in guild sync: under the same
-- rules (an officer may pass on anyone's; anyone else only their own), then
-- shared with the guild.
------------------------------------------------------------------------
local B64DEC = {}
for i = 1, 64 do B64DEC[B64:byte(i)] = i - 1 end

function DC.Base64UrlDecode(s)
    local out, n = {}, #s
    for i = 1, n, 4 do
        local a, b, c, d = B64DEC[s:byte(i)], B64DEC[s:byte(i + 1) or 0], B64DEC[s:byte(i + 2) or 0], B64DEC[s:byte(i + 3) or 0]
        if a == nil or b == nil then return nil end
        if s:byte(i + 2) and c == nil or s:byte(i + 3) and d == nil then return nil end
        local v = a * 262144 + b * 4096 + (c or 0) * 64 + (d or 0)
        out[#out + 1] = string.char(math.floor(v / 65536) % 256)
        if c then out[#out + 1] = string.char(math.floor(v / 256) % 256) end
        if d then out[#out + 1] = string.char(v % 256) end
    end
    return table.concat(out)
end

-- code -> { region, guild, has, hoursHash, records = { {key, t, a, v} } }, or nil and why
function DC:ParsePeon(code)
    code = (code or ""):gsub("%s+", "")
    if code == "" then return nil, "Paste the code from NGM Peon (in Discord: /ngm dashboard, Sync tab, step 3)." end
    local body, sum = code:match("^NGMP1%.([A-Za-z0-9_%-]+)%.(%x%x%x%x%x%x%x%x)$")
    if not body then return nil, "That isn't a code from NGM Peon. It starts with NGMP1." end
    local payload = DC.Base64UrlDecode(body)
    if not payload or DC.Adler32(payload) ~= sum:lower() then return nil, "The code doesn't check out. Copy it again from the dashboard." end
    local lines = {}
    for line in (payload .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    local out = { region = lines[1], guild = lines[2], records = {}, events = {} }
    for i = 3, #lines do
        local f = ns.Split(lines[i], "\t")
        if f[1] == "at" then
            -- 3.1: when NGM Peon made this code
            out.at = tonumber(f[2] or "", 36)
        elseif f[1] == "mine" then
            -- 3.1: how far NGM Peon has this computer's own changes (NGM Desktop)
            out.mine = tonumber(f[2] or "", 36)
        elseif f[1] == "has" then
            out.has = tonumber(f[2] or "", 36)
            -- the newest NGM on GitHub, as NGM Peon last checked (NGM Peon adds it)
            out.release = f[3] ~= "" and f[3] or nil
            -- how many members NGM Peon has a join date for (DC:Joins)
            out.joins = tonumber(f[5] or "", 36)
            -- NGM Peon's Hall of Fame: "all=<v>|month=<v>|last=<v>" (Services/HallOfFame.lua)
            if f[4] and f[4] ~= "" and #f[4] <= 12000 then
                out.fame = {}
                for p, v in f[4]:gmatch("(%l+)=([^|]*)") do
                    if (p == "all" or p == "month" or p == "last") and ns.Sync.ValidValue("HB", v) then out.fame[p] = v end
                end
            end
        elseif f[1] == "hours" then out.hoursHash = tonumber(f[2] or "", 36)
        elseif f[1] == "E" and #f >= 7 then
            -- an upcoming event (Services/Events.lua): where to sign up and who's coming
            local id, starts, minutes = tonumber(f[2], 36), tonumber(f[4], 36), tonumber(f[5], 36)
            if not (id and starts and minutes) then return nil, "The code looks damaged. Copy it again from the dashboard." end
            out.events[#out.events + 1] = { id = id, kind = f[3], starts = starts, minutes = minutes, title = f[6], description = f[7] or "",
                channel = f[8] or "", server = f[9] or "", coming = tonumber(f[10] or "", 36) or 0 }
        elseif f[1] == "R" and #f >= 5 then
            local t = tonumber(f[3], 36)
            if not t then return nil, "The code looks damaged. Copy it again from the dashboard." end
            out.records[#out.records + 1] = { key = f[2], t = t, a = f[4], v = table.concat(f, "\t", 5) }
        elseif lines[i] ~= "" then
            return nil, "The code looks damaged. Copy it again from the dashboard."
        end
    end
    if not out.has then return nil, "The code looks damaged. Copy it again from the dashboard." end
    return out
end

-- Brings a code from NGM Peon in. -> { taken, had, refused, players,
-- characters, names }, or nil and why. players: whose main/alts changed;
-- characters: whose Tank/Healer/DPS changed; names: Discord names taken.
function DC:ApplyPeon(code)
    local c, why = self:ParsePeon(code)
    if not c then return nil, why end
    local guild = GetGuildInfo and GetGuildInfo("player")
    if not guild then return nil, "You're not in a guild." end
    if c.guild:lower() ~= guild:lower() or (self:Region() and c.region ~= self:Region()) then
        return nil, ("That code is for <%s>, not <%s>."):format(c.guild, guild)
    end
    local out = { taken = 0, had = 0, refused = 0, players = 0, characters = 0, names = 0, months = 0 }
    local mains = {}
    for _, r in ipairs(c.records) do
        local typ = r.key:match("^(%u+):")
        -- mains, roles, Discord names, champions, and the setting that NGM Peon crowns them
        -- 3.1: links to NGM Peon, who may create events, posts' links and Discord sign-ups
        local wanted = typ == "M" or typ == "RL" or typ == "CN" or (typ == "HW" and r.key:match("^HW:%d%d%d%d%d%d$")) or r.key == "GS:peon"
            or typ == "LK" or typ == "DX" or typ == "EL" or typ == "ES" or r.key == "GS:evranks" or r.key == "GS:gamechat"
            -- 3.4: when Hall of Fame months start, in the guild's time zone
            or r.key == "GS:months"
            -- 3.5: auto-rank rules and settings, NGM Peon's rank notices, keep-as-is marks
            or typ == "AR" or typ == "AN" or typ == "KP"
            -- 3.2: rules the Guild Master set on the dashboard (written as them)
            or (typ == "GS" and (r.key:find("^GS:perm_") or r.key:find("^GS:feat_") or r.key:find("^GS:lock_")) ~= nil)
        if not wanted then
            out.refused = out.refused + 1
        else
            local cur = ns.Sync:Get(r.key)
            if cur and cur.t >= r.t then
                out.had = out.had + 1
            else
                local ok, key = ns.Sync:Intake(r.key, r.t, r.a, nil, r.v, { origin = "remote", channel = "GUILD", sender = ns.PlayerFullName() })
                if not ok and ns.Sync.KeepPeonOwn and ns.Sync:KeepPeonOwn(r.key, r) then
                    -- 3.1: NGM Peon's records a member may not pass on: kept for themselves
                    out.taken = out.taken + 1
                    ok = nil
                elseif ok then
                    out.taken = out.taken + 1
                    ns.Sync:Broadcast(key, ns.Sync:Get(key))
                    local who = key:match("^%u+:(.*)$")
                    if typ == "M" then
                        local main = (r.v ~= "" and r.v) or who
                        if not mains[main] then mains[main] = true; out.players = out.players + 1 end
                    elseif typ == "RL" then out.characters = out.characters + 1
                    elseif typ == "CN" then out.names = out.names + 1
                    elseif typ == "HW" then out.months = out.months + 1 end
                else
                    out.refused = out.refused + 1
                end
            end
        end
    end
    local g = ns.DB:Guild() or {}
    g.peon = g.peon or {}
    if not g.peon.has or c.has > g.peon.has then g.peon.has = c.has end
    if c.mine and c.mine > (g.peon.mine or 0) then g.peon.mine = c.mine end
    -- how far the game has NGM Peon's news (sent back in the next update);
    -- officers share it, so the guild's next update says it too
    if c.at and c.at > (g.peon.got or 0) then g.peon.got = c.at end
    if c.at and ns.Sync.CanWrite and ns.Sync:CanWrite("GS:peongot") and c.at > (tonumber(ns.Sync:Value("GS:peongot") or "", 36) or 0) then
        ns.Sync:Set("GS:peongot", B36(c.at))
    end
    -- how far NGM Peon has the guild's changes: officers share it, so every
    -- copy can say what isn't on Discord yet (DC:NotOnDiscord)
    if ns.Sync.CanWrite and ns.Sync:CanWrite("GS:peonhas") and c.has > (tonumber(ns.Sync:Value("GS:peonhas") or "", 36) or 0) then
        ns.Sync:Set("GS:peonhas", B36(c.has))
    end
    g.peon.hoursHash = c.hoursHash
    g.peon.joins = c.joins
    -- NGM Peon's Hall of Fame: an officer shares it with the guild (HB:<period>);
    -- anyone else keeps it for themselves
    if c.fame then
        g.peon.fame = { at = ns.DB:Now() }
        for p, v in pairs(c.fame) do
            g.peon.fame[p] = v
            if ns.Sync.CanWrite and ns.Sync:CanWrite("HB:" .. p) then ns.Sync:Set("HB:" .. p, v) end
        end
        out.fame = true
    end
    -- the newest release: tells you if you're behind (Services/Roster.lua)
    if c.release and ns.Roster and ns.Roster.IsRelease(c.release) and #c.release <= 20 then
        g.peon.release = c.release
        ns.Roster:CheckVersion()
    end
    -- when the guild last brought NGM Peon's code in (for the reminder); officers share it
    if ns.Sync.CanWrite and ns.Sync:CanWrite("GS:peonat") then ns.Sync:Set("GS:peonat", tostring(ns.DB:Now())) end
    -- Upcoming Events (shared with the guild by an officer)
    if ns.Events then out.events, out.eventsNew, out.eventsRemoved = ns.Events:Take(c.events) end
    return out
end

------------------------------------------------------------------------
-- The reminder: the Guild Master and officers of a guild using NGM Peon are
-- told when the two are out of step: 3 days or more since NGM Peon last had
-- an update code (game to Discord: the newest it said it has, or this
-- player's own last code) or since anyone in the guild brought in NGM Peon's
-- code (Discord to the game; GS:peonat, written by the officer who did).
-- The Guild Master is also told when the ranks changed in game since (only
-- their code brings ranks in). Once a day (ranks: once per change), never in
-- combat.
------------------------------------------------------------------------
DC.REMIND_AFTER = 3 * 86400

-- The reminder's text now and why ("ranks", "never" or "days"), or nil.
function DC:ReminderText(now)
    now = now or ns.DB:Now()
    local isGM = ns.DB.IsGuildMaster and ns.DB:IsGuildMaster()
    if not isGM and not (ns.IsOfficer and ns.IsOfficer()) then return nil end
    local g = ns.DB:Guild()
    if not g then return nil end
    local peon = g.peon or {}
    -- not using NGM Peon (an officer only knows once its code has come in)
    if not (peon.made or ns.Sync:Value("GS:peon") == "1") then return nil end
    local toDiscord = "Type |cffffffff/ngm discord|r and paste it on NGM Peon's dashboard (in Discord: |cffffffff/ngm dashboard|r, Sync tab, step 2)."
    local ranks = self:MyRanks()
    if isGM and ranks and peon.ranks and self.RankSignature(ranks) ~= peon.ranks then
        return "your guild's ranks changed since you last updated NGM Peon. " .. toDiscord, "ranks", self.RankSignature(ranks)
    end
    -- what's overdue, each way (best done daily; told after REMIND_AFTER)
    local function ago(t) return t and math.floor((now - t) / 86400) or nil end
    local last = math.max(peon.made or 0, peon.has or 0)
    local sent = last > 0 and ago(last) or nil
    local rec = ns.Sync:Get("GS:peonat") -- when anyone in the guild last brought in NGM Peon's code
    local got = ago(rec and tonumber(rec.v))
    local late = self.REMIND_AFTER / 86400
    local lines = {}
    if not sent or sent >= late then
        lines[#lines + 1] = ("  " .. ns.GOLD .. "Game to Discord|r: ") .. (sent and ("last done %d days ago. "):format(sent) or "not done yet. ") .. toDiscord
    end
    if not got or got >= late then
        lines[#lines + 1] = ("  " .. ns.GOLD .. "Discord to the game|r: ") .. (got and ("last done %d days ago. "):format(got) or "not done yet. ")
            .. "Copy the code from the Sync tab, step 3 (in Discord: |cffffffff/ngm dashboard|r), type |cffffffff/ngm peon|r and press Bring In."
    end
    if #lines == 0 then return nil end
    return "time to sync with NGM Peon (best done daily).\n" .. table.concat(lines, "\n"), "days"
end

function DC:Remind(now)
    now = now or ns.DB:Now()
    if InCombatLockdown and InCombatLockdown() then return false end
    local text, why, ranks = self:ReminderText(now)
    if not text then return false end
    local g = ns.DB:Guild()
    g.peon = g.peon or {}
    if why == "ranks" then
        -- once per change of ranks (a later change the same day is told too)
        if g.peon.remindedRanks == ranks then return false end
        g.peon.remindedRanks = ranks
    else
        local today = date("!%Y%m%d", now)
        if g.peon.remindedOn == today then return false end
        g.peon.remindedOn = today
    end
    ns:Print(text)
    return true
end

------------------------------------------------------------------------
-- NGM Desktop (ngm-hub docs/DESKTOP.md): when the app is installed (its
-- companion addon, NootropicGuildManager_Peon, defines NGMPeonDesktop), the
-- addon leaves the update code in its saved data at every logout and
-- /reload (g.desktopCode), for the app to send. Same content as
-- /ngm discord, but it changes nothing in the addon (the reminder and
-- what /ngm discord sends next stay as they were), and:
--   the Guild Master's and officers' carry everything (NGM Peon still
--   leaves an officer's ranks out);
--   anyone else's only main/alt and Tank/Healer/DPS records about their
--   own characters (the player's mains and alts), written by them.
-- NGM Peon decides what it takes by who the app belongs to, never by this.
-- -> the codes to send, in order (one, unless the update is big), or nil
------------------------------------------------------------------------
function DC:ForDesktop()
    if type(_G.NGMPeonDesktop) ~= "table" then return nil end -- no app on this computer
    local guild = GetGuildInfo and GetGuildInfo("player")
    local region = self:Region()
    local g = ns.DB:Guild()
    if not (guild and region and g) then return nil end
    local gm = ns.DB.IsGuildMaster and ns.DB:IsGuildMaster() or false
    local officer = gm or (ns.IsOfficer and ns.IsOfficer()) or false
    local ranks = self:MyRanks(not gm)
    if not ranks then return nil end
    local peon = g.peon or {}
    local since = 0
    if peon.has then since = math.max(0, peon.has - self.ARRIVAL)
    elseif peon.made then since = math.max(0, peon.made - self.OVERLAP) end
    local records = self:Changes(since)
    local hours, tabard, calendar, motd, addon
    if officer then
        records = self:Tallies(records)
        hours = self:Hours()
        if hours and since > 0 and peon.hoursHash and ns.Sync.Hash(self.HoursValue(hours)) == peon.hoursHash then hours = nil end
        local bg, border, emblem
        if ns.Accent then bg, border, emblem = ns.Accent:Tabard() end
        tabard = (bg and border) and { bg = bg, border = border, emblem = emblem } or nil
        calendar = self:Calendar()
        motd = self:ReadMotd()
        addon = self:AddonUsers()
    else
        -- the player's own characters: this one, its main and the main's alts
        local me = ns.PlayerFullName()
        local own = { [me] = true }
        local root = ns.DB.RootOf and ns.DB:RootOf(me) or me
        own[root] = true
        for _, alt in ipairs(ns.DB.GetAltsOf and ns.DB:GetAltsOf(root) or {}) do own[alt] = true end
        local mine = {}
        for _, r in ipairs(records) do
            local typ, member = r.key:match("^(%u+):(.+)$")
            -- a sign-up is the member's (ES:<event>:<member>); an event made in game its creator's
            if typ == "ES" then member = member:match("^[^:]+:(.+)$") end
            if typ == "EG" then member = (r.v or ""):match("^%l+;%w+;%w+;([^;]+);") end
            if member and own[member] and own[r.a] then mine[#mine + 1] = r end
        end
        records = mine
    end
    return self:MakeParts(region, guild, ranks, { since = since, upto = ns.DB:Now(), hours = hours, records = records, tabard = tabard, calendar = calendar, motd = motd, addon = addon, version = ns.version })
end

-- NGM Desktop's news: the app keeps NGM Peon's code (the same one the
-- dashboard's Sync tab shows for /ngm peon) in its companion addon,
-- NGMPeonDesktop.codes, one per guild. At login and /reload it's brought in
-- exactly like a pasted code (same rules: an officer's copy passes it on to
-- the guild, anyone else's takes only their own); a code already brought in
-- isn't brought in again.
-- -> the result (as ApplyPeon); false when it was already in; nil when the
-- app has nothing for this guild.
DC.MAX_PEON = 4000000 -- only against a broken file: a full guild's is far smaller
function DC:FromDesktop()
    local d = _G.NGMPeonDesktop
    if type(d) ~= "table" or type(d.codes) ~= "table" then return nil end
    local g = ns.DB:Guild()
    local guild = GetGuildInfo and GetGuildInfo("player")
    if not (g and guild) then return nil end
    for _, code in ipairs(d.codes) do
        local c = type(code) == "string" and #code <= self.MAX_PEON and self:ParsePeon(code)
        if c and c.guild:lower() == guild:lower() then
            local seen = ns.Sync.Hash(code)
            g.peon = g.peon or {}
            if g.peon.desktopIn == seen then return false end
            local got = self:ApplyPeon(code)
            if not got then return nil end
            g.peon.desktopIn = seen
            return got
        end
    end
    return nil
end

-- After every login and /reload: bring the app's news in (once the guild is
-- known) and say how it went.
function DC:DesktopAtLogin(tries)
    tries = tries or 0
    if not (GetGuildInfo and GetGuildInfo("player")) then
        if tries < 6 then C_Timer.After(10, function() DC:DesktopAtLogin(tries + 1) end) end
        return
    end
    local got = self:FromDesktop()
    if got == nil then return end -- no app, or nothing for this guild
    local parts = {}
    if got then
        if got.taken > 0 then parts[#parts + 1] = ("%d change%s"):format(got.taken, got.taken == 1 and "" or "s") end
        if (got.eventsNew or 0) > 0 then parts[#parts + 1] = ("%d new event%s"):format(got.eventsNew, got.eventsNew == 1 and "" or "s") end
        if (got.eventsRemoved or 0) > 0 then parts[#parts + 1] = ("%d event%s removed"):format(got.eventsRemoved, got.eventsRemoved == 1 and "" or "s") end
    end
    ns:Print(ns.GOLD .. "NGM Desktop sync complete:|r " .. (#parts > 0 and table.concat(parts, ", ") or "nothing new") .. ".")
end

-- Reload and Sync (the main window's button, /ngm reload): a /reload, which
-- saves NGM's update for the app to send and loads the app's newest news.
-- Only with the app installed, never in combat.
function DC:DesktopInstalled() return type(_G.NGMPeonDesktop) == "table" end

------------------------------------------------------------------------
-- In sync or not: one rule for everything the game sends NGM Peon
------------------------------------------------------------------------
-- How far NGM Peon has the guild's changes from the game, as far as this
-- copy knows: its own code's, an officer's (GS:peonhas), or this
-- computer's own changes (NGM Desktop: "mine").
function DC:PeonHas()
    local g = ns.DB:Guild() or {}
    local p = g.peon or {}
    return math.max(p.has or 0, p.mine or 0, tonumber(ns.Sync:Value("GS:peonhas") or "", 36) or 0)
end

-- How far this game has NGM Peon's news: its own, or an officer's shared one.
function DC:PeonGot()
    local g = ns.DB:Guild() or {}
    local shared = ns.Sync.Value and ns.Sync:Value("GS:peongot")
    return math.max((g.peon or {}).got or 0, tonumber(shared or "", 36) or 0)
end

-- What the game sends NGM Peon (DC:Changes): mains and alts, Tank / Healer
-- / DPS, events made in game and sign-ups.
DC.TAKES = { M = true, RL = true, EG = true, ES = true }

-- Is this change still to reach NGM Peon (and so Discord)? With NGM Peon
-- only; NGM Peon's own records never are.
function DC:NotOnDiscord(key)
    if not (ns.Sync.PeonGuild and ns.Sync:PeonGuild()) then return false end
    local typ = key:match("^(%u+):")
    local rec = ns.Sync:Get(key)
    if not (typ and self.TAKES[typ] and rec) or rec.a == (ns.Sync.PEON or "NGM Peon") then return false end
    return (rec.t or 0) > self:PeonHas()
end

-- When a change of yours reaches Discord: with NGM Desktop at your next
-- /reload or logout; without it, when an officer's does.
function DC:Carrier()
    if self:DesktopInstalled() then return "at your next /reload or logout, or with Send to Discord" end
    return "when an officer with NGM Desktop reloads or logs out"
end

-- Was this change handed to NGM Desktop already? The game saves at /reload
-- and logout, and NGM Desktop sends it then (SaveForDesktop notes when);
-- NGM Peon's confirmation comes back with the news, at the /reload after.
-- A member's NGM Desktop sends only their own changes; an officer's, all.
function DC:Handed(t, author)
    local g = ns.DB:Guild() or {}
    if not (t and g.desktopAt and t <= g.desktopAt and self:DesktopInstalled()) then return false end
    if (ns.IsOfficer and ns.IsOfficer()) or (ns.DB.IsGuildMaster and ns.DB:IsGuildMaster()) then return true end
    local me = ns.PlayerFullName()
    return author == nil or author == "" or ns.Sync.Same(ns.DB:RootOf(author) or author, ns.DB:RootOf(me) or me)
end

-- The line under something changed in game that NGM Peon hasn't confirmed:
-- sent already (NGM Desktop has it), or not on Discord yet and when it goes.
-- rec: the changed record ({ t, a }); nil: yours, just now.
function DC:PendingText(label, rec)
    local author = rec and rec.a
    if rec and self:Handed(rec.t, author) then
        return "|cff6cbf5aSent to Discord|r |cff9d9d9d(confirmed here at your next /reload)|r"
    end
    local mine = author == nil or author == "" or ns.Sync.Same(ns.DB:RootOf(author) or author, ns.DB:RootOf(ns.PlayerFullName()) or ns.PlayerFullName())
    return ns.ORANGE .. label .. "|r |cff9d9d9d(Discord gets it " .. (mine and self:Carrier()
        or "when its maker or an officer with NGM Desktop reloads or logs out") .. ")|r"
end

-- Said after each change in game: who sees it, and when Discord does.
-- Guild sync sends changes together after a few seconds (S.BATCH_DELAY);
-- guildmates offline get them from whoever's online when they log in.
function DC:Reach()
    local guild = "Guildmates online get it within a minute; the rest when they next log in."
    if not (ns.Sync.PeonGuild and ns.Sync:PeonGuild()) then return guild end
    return guild .. " Discord gets it " .. self:Carrier() .. "."
end
function DC:ReloadAndSync()
    if not self:DesktopInstalled() then
        ns:Print("Reload and Sync needs NGM Desktop (ngmpeon.app). Without it, use the dashboard's Sync tab.")
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        ns:Print("Not in combat. Try again after the fight.")
        return
    end
    ns:Print("Reloading: NGM Desktop sends your changes to NGM Peon now.")
    local reload = (C_UI and C_UI.Reload) or ReloadUI
    if not (reload and pcall(reload)) then ns:Print("The game didn't reload. Type |cffffffff/reload|r instead: it does the same.") end
end

-- Does this guild use NGM Peon, as far as this copy knows? A code was made
-- here, NGM Peon's news came in, or an officer's copy says so (GS:peon).
function DC:UsesPeon(g)
    local p = (g or ns.DB:Guild() or {}).peon or {}
    return (p.made or p.has or p.got or p.mine) ~= nil or ns.Sync:Value("GS:peon") == "1"
end

-- At logout and /reload: the code for the app, or nothing (an old one goes).
-- Only for a guild that uses NGM Peon: an alt's guild without it would be
-- refused every time, and NGM Desktop would show it failing.
function DC:SaveForDesktop()
    local g = ns.DB:Guild()
    if not g then return end
    g.desktopCode, g.desktopParts = nil, nil
    if not self:UsesPeon(g) then return end
    local ok, codes = pcall(self.ForDesktop, self)
    if not ok or not codes then return end
    if #codes == 1 then g.desktopCode = codes[1]
    else
        -- NGM Desktop looks for desktopCode wherever it is, top to bottom
        g.desktopParts = {}
        for i, code in ipairs(codes) do g.desktopParts[i] = { desktopCode = code } end
    end
    -- everything up to now goes with it (DC:Handed)
    g.desktopAt = ns.DB:Now()
end

function DC:Init()
    ns:RegisterEvent("PLAYER_LOGOUT", function() DC:SaveForDesktop() end)
    local fromApp = ns.Safe and ns.Safe(function() DC:DesktopAtLogin() end, "DiscordCode") or function() DC:DesktopAtLogin() end
    C_Timer.After(8, fromApp)
    local remind = ns.Safe and ns.Safe(function() DC:Remind() end, "DiscordCode") or function() DC:Remind() end
    C_Timer.After(60, remind) -- after login, once the roster and ranks are in
    -- ranks renamed or their permissions changed during the session
    ns:RegisterEvent("GUILD_RANKS_UPDATE", function() ns.Debounce("peonranks", 5, remind) end)
    -- the message of the day: read after login, and as it changes
    C_Timer.After(20, function() pcall(DC.ReadMotd, DC) end)
    ns:RegisterEvent("GUILD_MOTD", function(_, text) pcall(DC.ReadMotd, DC, text) end)
end
