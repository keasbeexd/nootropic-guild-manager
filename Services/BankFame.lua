--[[
    Nootropic Guild Manager - bank Hall of Fame (docs/RELEASE-bank-hof.md)
    Two Hall of Fame cards, "Gold donated" and "Items donated", worked out
    from the guild bank's own logs (the money log and each tab's item log).
    Only deposits count; nothing is ever subtracted.

    The logs have no entry IDs and give times as "ago" offsets, and each copy
    only sees them when someone opens the guild bank. So every copy keeps what
    it has read (per guild, on this computer) and lines each new read up
    against the last by sequence: only the entries after the overlap are new.

      BH:<member> = "1;<month>;<donor>~<g all>,<g this>,<g last>,<i all>,<i this>,<i last>/..."

    <month> is the guild's month the record was written in, "this" and "last"
    are relative to it, numbers are base 36 (gold in copper). The record is
    the member's own copy's tally (selfOnly like HF:); a board takes the
    higher number per person over all copies' records, so a copy that missed
    some of the log can't lower anyone's total and copies that saw different
    parts of it converge.
]]
--[[
    Nootropic Guild Manager - bank Hall of Fame (docs/RELEASE-bank-hof.md)
    Two Hall of Fame cards, "Gold donated" and "Items donated", worked out
    from the guild bank's own logs (the money log and each tab's item log).
    Only deposits count; nothing is ever subtracted.

    3.6.5: the logs are kept. The game's log is small (the last 25 entries a
    tab) and has no entry IDs, only "3 hours ago". So every copy keeps every
    entry it has read, with an estimated time, for as long as the Audit keeps
    its entries, and shares them:

      BL:<member> = "1;<hours>,<kind>,<tab>,<who>,<item>,<count>/..."   (newest first, base 36)

    kind d deposit, w withdraw, m move, r repair, f withdrawn for a tab, b tab bought; tab 0 is the
    money log. Copies merge each other's entries: the same entry (same kind, tab, person, item and
    count) within two hours of an entry already held is the same entry; identical entries a copy
    saw twice stay two. The Audit lists them under "Guild bank log", and that merged log is what
    the donation numbers are counted from. When an entry ages out it is folded into the person's
    monthly total, which is kept for good.

      BH:<member> = "1;<month>;<donor>~<g all>,<g this>,<g last>,<i all>,<i this>,<i last>/..."

    is each copy's totals for the boards (and NGM Peon). <month> is the guild's month the record was
    written in, "this" and "last" are relative to it, numbers are base 36 (gold in copper). A board
    takes the higher number per person over all copies' records.
]]
local _, ns = ...
local BF = {}
ns.BankFame = BF

BF.VERSION = "1"
-- this session's happenings, for /ngm bankdebug
BF.session = { opened = 0, closed = 0, updates = 0, starts = 0, reads = 0, publishes = 0 }
BF.PUBLISH_EVERY = 600
BF.HOUR = 3600
BF.TOLERANCE = 2 * 3600
-- the game's own idea of a month and a year (TimeUtil: 30 days, 12 months)
BF.HOURS_PER_DAY, BF.HOURS_PER_MONTH, BF.HOURS_PER_YEAR = 24, 30 * 24, 360 * 24

function BF.AgeHours(y, mo, d, h)
    return (y or 0) * BF.HOURS_PER_YEAR + (mo or 0) * BF.HOURS_PER_MONTH + (d or 0) * BF.HOURS_PER_DAY + (h or 0)
end

local function IDOfLink(link) return link and tonumber(link:match("item:(%d+)")) end

------------------------------------------------------------------------
-- What this copy has kept: ns.DB:Guild().bankFame
--   entries = { { t, kind, tab, who, what, n, old }, ... }   what the logs said (old: counted before 3.6.5)
--   tally[<donor>][<month>] = { g = copper, i = items }      totals of entries that aged out (and those from before 3.6.5)
--   floor = the time of the first read with 3.6.5
------------------------------------------------------------------------
local function State()
    local g = ns.DB:Guild()
    if not g then return nil end
    g.bankFame = g.bankFame or {}
    local s = g.bankFame
    s.entries, s.tally = s.entries or {}, s.tally or {}
    s.log = nil -- 3.6.4's read positions: the entries replace them
    return s
end

BF.KINDS = { deposit = "d", withdraw = "w", move = "m", repair = "r", withdrawForTab = "f", buyTab = "b" }

local function Key(e) return table.concat({ e.tab, e.kind, e.who, e.what, e.n }, "|") end

-- A lookup of `list` by key and by time slot, so a match checks a few entries, not every one that
-- shares the key (a busy bank log repeats the same entry many times).
function BF.Index(list)
    local by = {}
    local idx = { by = by }
    function idx.put(e)
        local k = Key(e)
        local slots = by[k]
        if not slots then slots = {} by[k] = slots end
        local s = math.floor(e.t / BF.TOLERANCE)
        local slot = slots[s]
        if not slot then slot = {} slots[s] = slot end
        slot[#slot + 1] = e
    end
    for _, e in ipairs(list) do idx.put(e) end
    return idx
end

-- Adds the `incoming` entries that `list` doesn't have yet; returns those. The same entry seen by
-- another copy, or at another time of the same hour, is matched one to one. Pass `idx` (BF.Index of
-- `list`) to take in several logs without rebuilding the lookup each time.
function BF.Merge(list, incoming, idx)
    idx = idx or BF.Index(list)
    local used, added = {}, {}
    local span = BF.TOLERANCE
    for _, w in ipairs(incoming) do
        local hit
        local slots = idx.by[Key(w)]
        if slots then
            local s = math.floor(w.t / span)
            for d = -1, 1 do
                local slot = slots[s + d]
                if slot then
                    for _, e in ipairs(slot) do
                        if not used[e] and math.abs(e.t - w.t) <= span then hit = e break end
                    end
                end
                if hit then break end
            end
        end
        if hit then
            used[hit] = true
        else
            list[#list + 1] = w
            used[w] = true
            idx.put(w)
            added[#added + 1] = w
        end
    end
    return added
end

function BF.Month(now, ageHours)
    return ns.HallOfFame.Month(now - ageHours * BF.HOUR)
end

-- BF.Merge into the kept entries. The lookup is built once for several logs in a
-- row (a long history makes it costly) and rebuilt if the list changed otherwise;
-- whoever finishes the run drops it (BF.kept).
function BF:MergeKept(state, incoming)
    local c = self.kept
    if not (c and c.list == state.entries and c.n == #state.entries) then
        c = { list = state.entries, idx = BF.Index(state.entries) }
        self.kept = c
    end
    local added = BF.Merge(c.list, incoming, c.idx)
    c.n = #c.list
    return added
end

local function Cutoff(now)
    local keep = ns.Sync and ns.Sync.RetentionSeconds and ns.Sync:RetentionSeconds() or 30 * 86400
    return now - keep
end

-- Adds a deposit to the totals of a month
local function Fold(state, e)
    if e.kind ~= "d" or not e.who or e.who == "" then return end
    local m = ns.HallOfFame.Month(e.t)
    local t = state.tally[e.who]
    if not t then t = {} state.tally[e.who] = t end
    local b = t[m]
    if not b then b = { g = 0, i = 0 } t[m] = b end
    if e.tab == 0 then b.g = b.g + e.n else b.i = b.i + e.n end
end

-- Entries older than the Audit keeps go into the totals for good
function BF:Prune(now)
    local state = State()
    if not state then return 0 end
    now = now or ns.DB:Now()
    local cutoff, keep, n = Cutoff(now), {}, 0
    for _, e in ipairs(state.entries) do
        if e.t < cutoff then
            if not e.old then Fold(state, e) end
            n = n + 1
        else
            keep[#keep + 1] = e
        end
    end
    if n > 0 then state.entries = keep end
    return n
end

-- Takes one log's entries (as read from the game, see ReadMoney/ReadTab), keeps the new ones.
-- `old`: the first read with 3.6.5, whose deposits the totals already hold.
function BF:Ingest(logName, list, now, old)
    local state = State()
    if not state then return 0 end
    now = now or ns.DB:Now()
    local fresh = {}
    for _, r in ipairs(list) do
        if r.kind and r.who and r.who ~= "" then
            fresh[#fresh + 1] = { t = now - r.age * BF.HOUR, kind = r.kind, tab = r.tab, who = r.who, what = r.what or 0, n = r.n or 0, old = old or nil }
        end
    end
    local added = self:MergeKept(state, fresh)
    if #added > 0 then self.dirty = true ns:Fire("BANK_LOG_CHANGED") end
    return #added
end

------------------------------------------------------------------------
-- Reading the game's logs
------------------------------------------------------------------------
function BF:Available()
    return type(GetNumGuildBankMoneyTransactions) == "function" and type(GetGuildBankMoneyTransaction) == "function"
end

local function Donor(name)
    if not name or name == "" then return nil end
    return (ns.NormalizeName and ns.NormalizeName(name)) or name
end

-- The money log: every entry that names someone (the summary line "depositSummary" has no name).
function BF:ReadMoney()
    if not self:Available() then return nil end
    local list = {}
    for i = 1, GetNumGuildBankMoneyTransactions() do
        local kind, name, amount, y, mo, d, h = GetGuildBankMoneyTransaction(i)
        list[#list + 1] = { rk = kind, kind = BF.KINDS[kind], who = Donor(name), tab = 0, what = 0, n = tonumber(amount) or 0, age = BF.AgeHours(y, mo, d, h) }
    end
    return list
end

-- One tab's item log.
function BF:ReadTab(tab)
    if type(GetNumGuildBankTransactions) ~= "function" then return nil end
    local list = {}
    for i = 1, GetNumGuildBankTransactions(tab) do
        local kind, name, link, count, _, _, y, mo, d, h = GetGuildBankTransaction(tab, i)
        list[#list + 1] = { rk = kind, kind = BF.KINDS[kind], who = Donor(name), tab = tab, what = IDOfLink(link) or 0, n = tonumber(count) or 1, age = BF.AgeHours(y, mo, d, h) }
    end
    return list
end

-- What one read of a log looked like (for /ngm bankdebug): counts only, no names
local function Stat(list, raw)
    local st = { raw = raw or 0, usable = 0, unmapped = 0, noname = 0, kinds = {} }
    for _, r in ipairs(list or {}) do
        local k = tostring(r.rk)
        st.kinds[k] = (st.kinds[k] or 0) + 1
        if not r.kind then st.unmapped = st.unmapped + 1
        elseif not r.who or r.who == "" then st.noname = st.noname + 1
        else st.usable = st.usable + 1 end
        if r.age then
            if not st.oldest or r.age > st.oldest then st.oldest = r.age end
            if not st.newest or r.age < st.newest then st.newest = r.age end
        end
    end
    return st
end

-- Reads everything the game has loaded: the money log and every tab viewable.
function BF:ReadAll()
    local state = State()
    if not state then return 0 end
    local now = ns.DB:Now()
    local first = state.floor == nil
    local added = 0
    local diag = { at = now, first = first, tabs = GetNumGuildBankTabs and GetNumGuildBankTabs() or 0, viewable = 0, t = {} }
    local money = self:ReadMoney()
    if money then
        diag.money = Stat(money, GetNumGuildBankMoneyTransactions())
        if #money > 0 then added = added + self:Ingest("money", money, now, first) end
    end
    for tab = 1, diag.tabs do
        local _, _, canView = GetGuildBankTabInfo(tab)
        if canView then
            diag.viewable = diag.viewable + 1
            local list = self:ReadTab(tab)
            if list then
                diag.t[tab] = Stat(list, GetNumGuildBankTransactions(tab))
                if #list > 0 then added = added + self:Ingest("t" .. tab, list, now, first) end
            end
        end
    end
    if first then state.floor = now end
    self:Prune(now)
    self.kept = nil
    diag.added = added
    state.diag = diag
    self.session.reads = self.session.reads + 1
    return added
end

-- With the guild bank open: ask for the money log and each tab's log, one
-- at a time (the game answers each with GUILDBANKLOG_UPDATE), then read.
-- The tabs are looked at after the money log's turn, not the moment the bank opens: the game may
-- not know them yet then. `done` is called when the read is over (/ngm bankdebug).
function BF:Start(done)
    local S = self.session
    if not (QueryGuildBankLog and GetNumGuildBankTabs and GetGuildBankTabInfo) then
        S.noApi = true
        if done then done() end
        return
    end
    S.starts = S.starts + 1
    S.tabsAtOpen = GetNumGuildBankTabs()
    S.queried = {}
    local function ask(what)
        if self.open then
            S.queried[#S.queried + 1] = what
            QueryGuildBankLog(what)
        end
    end
    C_Timer.After(1.5, function() ask((MAX_GUILDBANK_TABS or 8) + 1) end)
    -- 3.6.13: the game may still know no tab after 3 seconds; look again (up to 4 more
    -- times, 2 seconds apart) rather than read the money log alone
    local function askTabs(try)
        local n = 0
        for tab = 1, GetNumGuildBankTabs() or 0 do
            local _, _, canView = GetGuildBankTabInfo(tab)
            if canView then
                n = n + 1
                C_Timer.After(n * 1.5, function() ask(tab) end)
            end
        end
        S.tabsAsked, S.tabTries = n, try + 1
        if n == 0 and try < 4 and self.open then
            C_Timer.After(2, function() askTabs(try + 1) end)
            return
        end
        C_Timer.After(n * 1.5 + 2, function()
            if self.open then self:ReadAll() self:Publish() end
            if done then done() end
        end)
    end
    C_Timer.After(3, function() askTabs(0) end)
end

------------------------------------------------------------------------
-- The shared record
------------------------------------------------------------------------
local function B36(n) return ns.Sync.Base36(math.floor(n)) end
local function From36(s) return tonumber(s, 36) or 0 end

-- This copy's totals for the month as of `month`: { donor = { g all/this/last, i all/this/last } }
-- (what aged out and what came before 3.6.5, plus the deposits among the kept entries)
function BF:Totals(month)
    local state = State()
    local out = {}
    if not state then return out end
    local prev = ns.HallOfFame.PrevMonth(month)
    local function add(donor, m, g, i)
        local r = out[donor]
        if not r then r = { 0, 0, 0, 0, 0, 0 } out[donor] = r end
        r[1], r[4] = r[1] + g, r[4] + i
        if m == month then r[2], r[5] = r[2] + g, r[5] + i end
        if m == prev then r[3], r[6] = r[3] + g, r[6] + i end
    end
    for donor, months in pairs(state.tally) do
        for m, b in pairs(months) do add(donor, m, b.g, b.i) end
    end
    for _, e in ipairs(state.entries) do
        if e.kind == "d" and not e.old and e.who and e.who ~= "" then
            local m = ns.HallOfFame.Month(e.t)
            if e.tab == 0 then add(e.who, m, e.n, 0) else add(e.who, m, 0, e.n) end
        end
    end
    for donor, r in pairs(out) do if r[1] == 0 and r[4] == 0 then out[donor] = nil end end
    return out
end

-- The kept entries, newest first (for the Audit's "Guild bank log")
function BF:Entries()
    local state = State()
    if not state then return {} end
    local out = {}
    for _, e in ipairs(state.entries) do out[#out + 1] = e end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

-- Copper as the game's coin text. Newer clients only have it as C_CurrencyInfo.GetCoinTextureString
-- (the global is gone, 3.6.9); fall back to plain text so a missing function never breaks a window.
function ns.CoinText(copper)
    copper = math.floor(tonumber(copper) or 0)
    local fn = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString) or GetCoinTextureString
    if type(fn) == "function" then
        local ok, text = pcall(fn, copper)
        if ok and text then return text end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end
local Coins = ns.CoinText

-- One entry as a line: "Mira deposited 20x [item] (tab 2)"
function BF.Describe(e)
    local who = ns.ShortName(e.who)
    if e.tab == 0 then
        local verb = { d = "deposited", w = "withdrew", r = "paid for repairs:", f = "withdrew for a tab:", b = "bought a tab:" }
        return ("%s %s %s"):format(who, verb[e.kind] or "moved", Coins(e.n))
    end
    local verb = { d = "deposited", w = "withdrew", m = "moved" }
    return ("%s %s %dx %s (tab %d)"):format(who, verb[e.kind] or "moved", e.n, ns.ItemName and (ns.ItemName(e.what)) or ("item " .. e.what), e.tab)
end

-- The entries as the shared record: "1;" and newest first as many as fit
function BF.EncodeLog(list)
    local sorted = {}
    for _, e in ipairs(list) do
        if not (e.who or ""):find("[,/;|\t\n]") then sorted[#sorted + 1] = e end
    end
    table.sort(sorted, function(a, b) return a.t > b.t end)
    local parts, size = {}, 2
    for _, e in ipairs(sorted) do
        local part = table.concat({ ns.Sync.Base36(math.floor(e.t / 3600)), e.kind, e.tab, e.who, ns.Sync.Base36(e.what), ns.Sync.Base36(e.n) }, ",")
        size = size + #part + 1
        if size > BF.MAX_BYTES then break end
        parts[#parts + 1] = part
    end
    return "1;" .. table.concat(parts, "/")
end

function BF.DecodeLog(v)
    local body = (v or ""):match("^1;(.*)$")
    if not body then return nil end
    local out = {}
    for entry in (body .. "/"):gmatch("([^/]*)/") do
        local hrs, kind, tab, who, what, n = entry:match("^(%w+),(%l),(%d+),([^,]+),(%w+),(%w+)$")
        if hrs then
            out[#out + 1] = { t = (tonumber(hrs, 36) or 0) * 3600, kind = kind, tab = tonumber(tab), who = who, what = tonumber(what, 36) or 0, n = tonumber(n, 36) or 0 }
        end
    end
    return out
end

-- Takes in what the other copies share. A record already taken in (same text) is skipped, and
-- `limit` caps how many new records one call decodes, so a big guild never stalls a frame
-- ("script ran too long"). Returns the entries added and how many records are still waiting.
BF.taken = {}
function BF:Receive(limit)
    local state = State()
    if not state then return 0, 0 end
    local now = ns.DB:Now()
    local me = "BL:" .. ns.PlayerFullName()
    local cutoff = Cutoff(now)
    local added, done, waiting = 0, 0, 0
    for key, rec in pairs(ns.Sync:Store("guild") or {}) do
        if key:find("^BL:") and key ~= me and BF.taken[key] ~= rec.v then
            if limit and done >= limit then
                waiting = waiting + 1
            else
                done = done + 1
                BF.taken[key] = rec.v
                local list = BF.DecodeLog(rec.v)
                if list then
                    local fresh = {}
                    for _, e in ipairs(list) do if e.t >= cutoff then fresh[#fresh + 1] = e end end
                    added = added + #self:MergeKept(state, fresh)
                end
            end
        end
    end
    if added > 0 then
        -- Only a copy that has read the bank itself passes this on (3.6.23). Every copy
        -- used to, so one officer opening the bank made every guildmate online send
        -- nearly the same log and totals back.
        if self.session.reads > 0 then self.dirty = true end
        ns:Fire("BANK_LOG_CHANGED")
        ns:Fire("HALL_OF_FAME_CHANGED")
    end
    return added, waiting
end

-- Receives a few records at a time, a moment apart
function BF:ReceiveSpread()
    local _, waiting = BF:Receive(3)
    if waiting > 0 then
        C_Timer.After(0.25, function() BF:ReceiveSpread() end)
    else
        self.kept = nil
    end
end

-- A record holds at most MAX_BYTES (a record may be 4000 bytes). A big guild
-- can have more donors than fit: the biggest are kept, by their share of the
-- guild's biggest gold or biggest item total, whichever is higher.
BF.MAX_BYTES = 3500

function BF.Encode(month, totals)
    local names, topG, topI = {}, 1, 1
    for name, r in pairs(totals) do
        if not name:find("[,~/:;|\t\n]") then
            names[#names + 1] = name
            if r[1] > topG then topG = r[1] end
            if r[4] > topI then topI = r[4] end
        end
    end
    local function score(name) return math.max(totals[name][1] / topG, totals[name][4] / topI) end
    table.sort(names, function(a, b)
        local sa, sb = score(a), score(b)
        if sa ~= sb then return sa > sb end
        return a < b
    end)
    local head = BF.VERSION .. ";" .. tostring(month) .. ";"
    local parts, size = {}, #head
    for _, name in ipairs(names) do
        local nums = {}
        for i, n in ipairs(totals[name]) do nums[i] = B36(n) end
        local part = name .. "~" .. table.concat(nums, ",")
        size = size + #part + 1
        if size > BF.MAX_BYTES then break end
        parts[#parts + 1] = part
    end
    table.sort(parts)
    return head .. table.concat(parts, "/")
end

-- (decoded once per value: the boards read every record each time. Don't
-- change what this returns.)
local decoded, decodedN = {}, 0
function BF.Decode(v)
    local hit = v and decoded[v]
    if hit then return hit end
    local ver, month, rest = (v or ""):match("^(%w+);(%d+);(.*)$")
    if ver ~= BF.VERSION then return nil end
    local out = { month = tonumber(month), donors = {} }
    for entry in (rest .. "/"):gmatch("([^/]*)/") do
        local name, nums = entry:match("^([^~]+)~(.+)$")
        if name then
            local r = {}
            for x in nums:gmatch("[^,]+") do r[#r + 1] = From36(x) end
            for i = #r + 1, 6 do r[i] = 0 end
            out.donors[name] = r
        end
    end
    if decodedN >= 1000 then decoded, decodedN = {}, 0 end
    decoded[v], decodedN = out, decodedN + 1
    return out
end

function BF:Publish()
    local S = self.session
    S.publishes, S.publishAt = S.publishes + 1, ns.DB:Now()
    if not (IsInGuild() and ns.DB:Guild() and ns.Sync.readyFor) then
        S.publish = "not sent: not in a guild, or sync not ready"
        return false
    end
    local sent = false
    local state = State()
    if state and #state.entries > 0 then
        local value = BF.EncodeLog(state.entries)
        local key = "BL:" .. ns.PlayerFullName()
        if (ns.Sync:Value(key) or "") ~= value then ns.Sync:Set(key, value) sent = true end
    end
    local month = ns.HallOfFame.Month()
    local totals = self:Totals(month)
    if not next(totals) then
        self.dirty = false
        S.publish = "no donation record: no deposit counted yet"
        return sent
    end
    local value = BF.Encode(month, totals)
    local key = "BH:" .. ns.PlayerFullName()
    self.dirty = false
    if (ns.Sync:Value(key) or "") ~= value then
        local ok = ns.Sync:Set(key, value) and true or false
        S.publish = ok and "donation record written" or "donation record refused by Sync:Set"
        return ok or sent
    end
    S.publish = "donation record already up to date"
    return sent
end

-- Every copy's record, decoded, as of now's month: period -> donor -> { gold, items }
-- (the higher number over all copies' records).
function BF:Boards(period, month)
    month = month or ns.HallOfFame.Month()
    local out = {}
    for key, rec in pairs(ns.Sync:Store("guild") or {}) do
        if key:find("^BH:") then
            local r = BF.Decode(rec.v)
            if r then
                for donor, n in pairs(r.donors) do
                    local gold, items = 0, 0
                    if period == "all" then
                        gold, items = n[1], n[4]
                    elseif r.month == month then
                        if period == "month" then gold, items = n[2], n[5] else gold, items = n[3], n[6] end
                    elseif r.month == ns.HallOfFame.PrevMonth(month) and period == "last" then
                        gold, items = n[2], n[5]
                    end
                    local o = out[donor]
                    if not o then o = { gold = 0, items = 0 } out[donor] = o end
                    if gold > o.gold then o.gold = gold end
                    if items > o.items then o.items = items end
                end
            end
        end
    end
    return out
end

-- One character's donations for a period: { bankgold = copper, bankitems = n }, or nil.
function BF:For(full, period, month, boards)
    boards = boards or self:Boards(period, month)
    local b = boards[full]
    if not b or (b.gold == 0 and b.items == 0) then return nil end
    local out = {}
    if b.gold > 0 then out.bankgold = b.gold end
    if b.items > 0 then out.bankitems = b.items end
    return out
end

------------------------------------------------------------------------
-- /ngm bankdebug: what this copy saw and did, for a bug report. Counts and settings only: no names of
-- characters or guildmates, no item names.
------------------------------------------------------------------------
local function YN(v) return v and "yes" or "no" end

local function Ago(t, now)
    if not t then return "never" end
    local s = math.max(0, now - t)
    if s < 120 then return s .. " s ago" end
    if s < 7200 then return math.floor(s / 60) .. " min ago" end
    return math.floor(s / 3600) .. " h ago"
end

local function KindList(kinds)
    local names = {}
    for k in pairs(kinds or {}) do names[#names + 1] = k end
    table.sort(names)
    local out = {}
    for _, k in ipairs(names) do out[#out + 1] = k .. " " .. kinds[k] end
    return #out > 0 and table.concat(out, ", ") or "none"
end

local function StatLine(label, st)
    if not st then return label .. ": not read" end
    local span = st.newest and (", newest " .. st.newest .. " h old, oldest " .. st.oldest .. " h old") or ""
    return ("%s: game says %d entries, countable %d, unknown kind %d, no name %d (%s)%s"):format(
        label, st.raw, st.usable, st.unmapped, st.noname, KindList(st.kinds), span)
end

function BF:ReportLines(live)
    local now = ns.DB:Now()
    local S = self.session
    local state = State()
    local L = {}
    local function add(fmt, ...) L[#L + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end

    add("Guild bank: %s", live and "live read just now" or "no live read (the guild bank is not open: open it and type this again)")
    local bankOn = ns.Bank and ns.Bank.On and ns.Bank:On()
    add("Guild Bank setting on: %s. Gold donated card on: %s. Items donated card on: %s.", YN(bankOn),
        YN(ns.HallOfFame.On("bankgold")), YN(ns.HallOfFame.On("bankitems")))
    local req, fixed = "none", true
    if ns.DB.FameRequirement then req, fixed = ns.DB:FameRequirement() end
    local me = ns.PlayerFullName()
    local linked = ns.Sync.Linked and ns.Sync:Linked(me)
    add("Hall of Fame requirement: %s%s. This character is linked to NGM Peon: %s.", tostring(req), fixed and " (no NGM Peon: not applied)" or "", YN(linked))
    add("Guild uses NGM Peon: %s. Sync ready: %s. Boards come from: %s.", YN(ns.Sync.PeonGuild and ns.Sync:PeonGuild()),
        YN(ns.Sync.readyFor), (ns.HallOfFame.PeonCrowns and ns.HallOfFame:PeonCrowns()) and "NGM Peon's boards" or "this guild's copies")

    local api = {}
    for _, name in ipairs({ "GetNumGuildBankMoneyTransactions", "GetGuildBankMoneyTransaction", "GetNumGuildBankTransactions",
        "GetGuildBankTransaction", "QueryGuildBankLog", "GetNumGuildBankTabs", "GetGuildBankTabInfo" }) do
        if type(_G[name]) ~= "function" then api[#api + 1] = name end
    end
    if not (C_CurrencyInfo and type(C_CurrencyInfo.GetCoinTextureString) == "function") and type(GetCoinTextureString) ~= "function" then
        api[#api + 1] = "GetCoinTextureString (shown as plain text)"
    end
    add("Game functions missing: %s.", #api > 0 and table.concat(api, ", ") or "none")

    add("This session: bank opened %d times (last %s), closed %d, log updates from the game %d, read cycles %d, reads done %d.",
        S.opened, Ago(S.openedAt, now), S.closed, S.updates, S.starts, S.reads)
    do
        local v = {}
        for k, n in pairs(S.via or {}) do v[#v + 1] = k .. " " .. n end
        table.sort(v)
        add("Opening and closing signals seen: %s.", #v > 0 and table.concat(v, ", ") or "none (no sign of the bank window at all)")
    end
    add("Tabs known when the bank opened: %s; tab logs asked for after %s look(s): %s. Logs asked for: %s.", S.tabsAtOpen and tostring(S.tabsAtOpen) or "no read this session",
        tostring(S.tabTries or 0), tostring(S.tabsAsked or "none"),
        S.queried and #S.queried > 0 and table.concat(S.queried, ",") or "none")
    add("Last send: %s (%s).", S.publish or "none this session", Ago(S.publishAt, now))

    local d = state and state.diag
    if d then
        add("")
        add("Last read: %s, %d tabs known, %d viewable%s, %d new entries kept.", Ago(d.at, now), d.tabs, d.viewable,
            d.first and " (the first read with this version)" or "", d.added or 0)
        add(StatLine("Money log", d.money))
        for tab = 1, d.tabs do
            if d.t[tab] then add(StatLine("Tab " .. tab .. " log", d.t[tab])) end
        end
    else
        add("")
        add("Nothing read yet by this copy.")
    end

    add("")
    if state then
        local deposits, old, counted, tabDep = 0, 0, 0, 0
        for _, e in ipairs(state.entries) do
            if e.kind == "d" then
                deposits = deposits + 1
                if e.old then old = old + 1 else counted = counted + 1 end
                if e.tab ~= 0 then tabDep = tabDep + 1 end
            end
        end
        local donors = 0
        for _ in pairs(state.tally) do donors = donors + 1 end
        add("Kept entries: %d (deposits %d: counted %d, from the first read %d and so not counted again; item deposits %d). Folded-in donors: %d. First read: %s.",
            #state.entries, deposits, counted, old, tabDep, donors, Ago(state.floor, now))
        local month = ns.HallOfFame.Month()
        local totals = self:Totals(month)
        local donorsNow, gold, items = 0, 0, 0
        for _, r in pairs(totals) do donorsNow = donorsNow + 1 gold, items = gold + r[1], items + r[4] end
        local mine = totals[me]
        add("This copy's totals: %d donors, %s gold donated, %d items. This character's own: %s.", donorsNow,
            Coins(gold), items,
            mine and ("%s, %d items"):format(Coins(mine[1]), mine[4]) or "none")
    else
        add("This copy has no guild data yet.")
    end

    local own = ns.Sync:Value("BH:" .. me)
    local ownLog = ns.Sync:Value("BL:" .. me)
    local bh, bl = 0, 0
    for key in pairs(ns.Sync:Store("guild") or {}) do
        if key:find("^BH:") then bh = bh + 1 elseif key:find("^BL:") then bl = bl + 1 end
    end
    add("Shared records: own donation record %s, own log record %s; guild-wide %d donation records and %d log records.",
        own and own ~= "" and (#own .. " bytes, valid " .. YN(ns.Sync.ValidValue("BH", own))) or "none",
        ownLog and ownLog ~= "" and (#ownLog .. " bytes, valid " .. YN(ns.Sync.ValidValue("BL", ownLog))) or "none", bh, bl)
    local board = self:For(me, "all")
    add("Shown for this character on the Hall of Fame (all time): gold %s, items %s.",
        board and board.bankgold and Coins(board.bankgold) or "none",
        board and board.bankitems and tostring(board.bankitems) or "none")
    return L
end

function BF:Report(live)
    return table.concat(self:ReportLines(live), "\n")
end

-- The guild bank opened or closed. The game can say so in more than one way, and a client may use
-- only some of them (a 3.6.6 report showed logs arriving but GUILDBANKFRAME_OPENED never): the event,
-- the interaction manager's event and the bank window itself all lead here; the first one wins.
local function Via(via)
    local S = BF.session
    S.via = S.via or {}
    S.via[via] = (S.via[via] or 0) + 1
end

function BF:Opened(via)
    Via(via)
    if self.open then return end
    local S = self.session
    self.open = true
    S.opened, S.openedAt = S.opened + 1, ns.DB:Now()
    if via ~= "event" and ns.BankScan and ns.BankScan.OnGuildBankOpened then ns.BankScan:OnGuildBankOpened() end
    self:Start()
end

function BF:Closed(via)
    Via(via)
    if not self.open then return end
    self.session.closed = self.session.closed + 1
    self.open = false
    if self:Available() then self:ReadAll() self:Publish() end
end

-- Is the bank window up right now, whether or not an event said so?
function BF:IsOpen()
    if self.open then return true end
    local f = _G.GuildBankFrame
    if f and f.IsShown and f:IsShown() then self:Opened("window") return true end
    return false
end

local hooked
local function HookWindow()
    local f = _G.GuildBankFrame
    if hooked or not (f and f.HookScript) then return end
    hooked = true
    f:HookScript("OnShow", function() BF:Opened("window") end)
    f:HookScript("OnHide", function() BF:Closed("window") end)
    if f:IsShown() then BF:Opened("window") end
end

function BF:Init()
    ns:RegisterEvent("GUILDBANKFRAME_OPENED", function() BF:Opened("event") end)
    ns:RegisterEvent("GUILDBANKFRAME_CLOSED", function() BF:Closed("event") end)
    local kind = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.GuildBanker
    if kind then
        ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, t) if t == kind then BF:Opened("interaction") end end)
        ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, t) if t == kind then BF:Closed("interaction") end end)
    end
    ns:RegisterEvent("ADDON_LOADED", function(_, name) if name == "Blizzard_GuildBankUI" then HookWindow() end end)
    HookWindow()
    ns:RegisterEvent("GUILDBANKLOG_UPDATE", function()
        BF.session.updates = BF.session.updates + 1
        if BF.open then BF.dirty = true end
    end)
    ns:On("HALL_OF_FAME_CHANGED", function() ns.Debounce("bankfamereceive", 2, function() BF:ReceiveSpread() end) end)
    C_Timer.NewTicker(BF.PUBLISH_EVERY, function() if BF.dirty then BF:Publish() end end)
end
