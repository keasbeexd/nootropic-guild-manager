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
local _, ns = ...
local BF = {}
ns.BankFame = BF

BF.VERSION = "1"
BF.PUBLISH_EVERY = 600
BF.HOUR = 3600
-- the game's own idea of a month and a year (TimeUtil: 30 days, 12 months)
BF.HOURS_PER_DAY, BF.HOURS_PER_MONTH, BF.HOURS_PER_YEAR = 24, 30 * 24, 360 * 24

function BF.AgeHours(y, mo, d, h)
    return (y or 0) * BF.HOURS_PER_YEAR + (mo or 0) * BF.HOURS_PER_MONTH + (d or 0) * BF.HOURS_PER_DAY + (h or 0)
end

local function IDOfLink(link) return link and tonumber(link:match("item:(%d+)")) end

------------------------------------------------------------------------
-- What this copy has read: ns.DB:Guild().bankFame
--   log[<name>] = { sigs = { "sig", ... oldest first }, at = time }  name: "money" or "t<tab>"
--   tally[<donor>][<month>] = { g = copper, i = items }
------------------------------------------------------------------------
local function State()
    local g = ns.DB:Guild()
    if not g then return nil end
    g.bankFame = g.bankFame or {}
    local s = g.bankFame
    s.log, s.tally = s.log or {}, s.tally or {}
    return s
end

-- Entries (any order) -> oldest first. Each entry: { sig, age (hours), donor, g | i }.
-- Which end of the log the game lists first isn't documented, so it is read
-- from the ages: a first entry older than the last means oldest first.
function BF.Order(list)
    local n = #list
    if n < 2 then return list end
    if list[1].age < list[n].age then
        local out = {}
        for i = n, 1, -1 do out[#out + 1] = list[i] end
        return out
    end
    return list
end

-- Longest k such that the last k of `prev` equal the first k of `cur`.
function BF.Overlap(prev, cur)
    for k = math.min(#prev, #cur), 1, -1 do
        local same = true
        for j = 1, k do
            if prev[#prev - k + j] ~= cur[j].sig then same = false break end
        end
        if same then return k end
    end
    return 0
end

-- The entries of `cur` (oldest first) that are new since the last read of
-- this log, `prev` being its signatures then (nil: never read).
-- With no overlap at all, only entries younger than the gap since the last
-- read count (the log may have rolled over completely).
function BF.NewEntries(prev, cur, sinceHours)
    local out = {}
    if not prev then
        for _, e in ipairs(cur) do out[#out + 1] = e end
        return out
    end
    local k = BF.Overlap(prev, cur)
    if k == 0 then
        for _, e in ipairs(cur) do
            if e.age <= (sinceHours or 0) + 1 then out[#out + 1] = e end
        end
        return out
    end
    for i = k + 1, #cur do out[#out + 1] = cur[i] end
    return out
end

function BF.Month(now, ageHours)
    return ns.HallOfFame.Month(now - ageHours * BF.HOUR)
end

-- Adds entries to the tally; returns how many were added.
function BF:Count(state, entries, now)
    local n = 0
    for _, e in ipairs(entries) do
        local donor = e.donor
        if donor and donor ~= "" then
            local m = BF.Month(now, e.age)
            local t = state.tally[donor]
            if not t then t = {} state.tally[donor] = t end
            local b = t[m]
            if not b then b = { g = 0, i = 0 } t[m] = b end
            b.g = b.g + (e.g or 0)
            b.i = b.i + (e.i or 0)
            n = n + 1
        end
    end
    return n
end

-- Takes one log's entries (as read from the game), updates the tally.
function BF:Ingest(logName, list, now)
    local state = State()
    if not state then return 0 end
    now = now or ns.DB:Now()
    local cur = BF.Order(list)
    local old = state.log[logName]
    local sigs = {}
    for i, e in ipairs(cur) do sigs[i] = e.sig end
    local fresh = BF.NewEntries(old and old.sigs, cur, old and (now - old.at) / BF.HOUR or 0)
    local added = self:Count(state, fresh, now)
    state.log[logName] = { sigs = sigs, at = now }
    if added > 0 then self.dirty = true end
    return added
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

-- The money log: deposits only (the other types are withdrawals, repairs,
-- tab purchases and the like, and "depositSummary" has no name).
function BF:ReadMoney()
    if not self:Available() then return nil end
    local list = {}
    for i = 1, GetNumGuildBankMoneyTransactions() do
        local kind, name, amount, y, mo, d, h = GetGuildBankMoneyTransaction(i)
        list[#list + 1] = {
            sig = table.concat({ tostring(kind), tostring(name), tostring(amount) }, "|"),
            age = BF.AgeHours(y, mo, d, h),
            donor = kind == "deposit" and Donor(name) or nil,
            g = kind == "deposit" and (tonumber(amount) or 0) or nil,
        }
    end
    return list
end

-- One tab's item log: deposits only (withdraw and move don't count).
function BF:ReadTab(tab)
    if type(GetNumGuildBankTransactions) ~= "function" then return nil end
    local list = {}
    for i = 1, GetNumGuildBankTransactions(tab) do
        local kind, name, link, count, _, _, y, mo, d, h = GetGuildBankTransaction(tab, i)
        count = tonumber(count) or 1
        list[#list + 1] = {
            sig = table.concat({ tostring(kind), tostring(name), tostring(IDOfLink(link) or link), count }, "|"),
            age = BF.AgeHours(y, mo, d, h),
            donor = kind == "deposit" and Donor(name) or nil,
            i = kind == "deposit" and count or nil,
        }
    end
    return list
end

-- Reads everything the game has loaded: the money log and every tab viewable.
function BF:ReadAll()
    local added = 0
    local money = self:ReadMoney()
    if money and #money > 0 then added = added + self:Ingest("money", money) end
    for tab = 1, (GetNumGuildBankTabs and GetNumGuildBankTabs() or 0) do
        local _, _, canView = GetGuildBankTabInfo(tab)
        if canView then
            local list = self:ReadTab(tab)
            if list and #list > 0 then added = added + self:Ingest("t" .. tab, list) end
        end
    end
    return added
end

-- With the guild bank open: ask for the money log and each tab's log, one
-- at a time (the game answers each with GUILDBANKLOG_UPDATE), then read.
function BF:Start()
    if not (QueryGuildBankLog and GetNumGuildBankTabs and GetGuildBankTabInfo) then return end
    local asks = { (MAX_GUILDBANK_TABS or 8) + 1 }
    for tab = 1, GetNumGuildBankTabs() do
        local _, _, canView = GetGuildBankTabInfo(tab)
        if canView then asks[#asks + 1] = tab end
    end
    for i, what in ipairs(asks) do
        C_Timer.After(i * 1.5, function()
            if self.open then QueryGuildBankLog(what) end
        end)
    end
    C_Timer.After(#asks * 1.5 + 2, function() if self.open then self:ReadAll() self:Publish() end end)
end

------------------------------------------------------------------------
-- The shared record
------------------------------------------------------------------------
local function B36(n) return ns.Sync.Base36(math.floor(n)) end
local function From36(s) return tonumber(s, 36) or 0 end

-- This copy's tally for the month as of `month`: { donor = { g all/this/last, i all/this/last } }
function BF:Totals(month)
    local state = State()
    local out = {}
    if not state then return out end
    local prev = ns.HallOfFame.PrevMonth(month)
    for donor, months in pairs(state.tally) do
        local r = { 0, 0, 0, 0, 0, 0 }
        for m, b in pairs(months) do
            r[1], r[4] = r[1] + b.g, r[4] + b.i
            if m == month then r[2], r[5] = b.g, b.i end
            if m == prev then r[3], r[6] = b.g, b.i end
        end
        if r[1] > 0 or r[4] > 0 then out[donor] = r end
    end
    return out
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

function BF.Decode(v)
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
    return out
end

function BF:Publish()
    if not (IsInGuild() and ns.DB:Guild() and ns.Sync.readyFor) then return false end
    local month = ns.HallOfFame.Month()
    local totals = self:Totals(month)
    if not next(totals) then return false end
    local value = BF.Encode(month, totals)
    local key = "BH:" .. ns.PlayerFullName()
    self.dirty = false
    if (ns.Sync:Value(key) or "") ~= value then return ns.Sync:Set(key, value) and true or false end
    return false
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

function BF:Init()
    ns:RegisterEvent("GUILDBANKFRAME_OPENED", function() BF.open = true BF:Start() end)
    ns:RegisterEvent("GUILDBANKFRAME_CLOSED", function()
        if BF.open then
            BF.open = false
            if BF:Available() then BF:ReadAll() BF:Publish() end
        end
    end)
    ns:RegisterEvent("GUILDBANKLOG_UPDATE", function()
        if BF.open then BF.dirty = true end
    end)
    C_Timer.NewTicker(BF.PUBLISH_EVERY, function() if BF.dirty then BF:Publish() end end)
end
