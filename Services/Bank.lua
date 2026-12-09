--[[
    Nootropic Guild Manager - the guild bank (3.6, docs/RELEASE-3.6.md)
    Stock, requests and needs, on top of the records in Core/Records.lua:

      BK:<source>:<page>  = "scanned;pages;gold;item:count,item:count"
                            source g1..g8 (a guild bank tab), m<character>
                            (a bank character's bags, bank and mailbox), n<character>
                            (a bank character's own guild's bank)
      BR:<id>             = "stage;requester;item;count;approved by;sent by;note"
                            stage r requested, a approved, s sent, d declined, c cancelled
      BD:<id>             = "item;wanted;note"      a guild need
      BC:<character>      = "1" shared, "0" not shared (by the owner)
      GS:bank_on / bank_mules / bank_limits         the Guild Bank settings

    Scans (Services/BankScan.lua) are kept per character in the account-wide
    saved data, so a bank character outside the guild can still feed it: the
    owner's next guild character publishes what the bank character saw.
]]
local _, ns = ...
local BK = {}
ns.Bank = BK

local PAGE_BYTES = 3000
local STAGE_NAME = { r = "Requested", a = "Approved", s = "Sent", d = "Declined", c = "Cancelled" }
BK.STAGE_NAME = STAGE_NAME

local function S() return ns.Sync end
local function Me() return ns.PlayerFullName() end
local function Store() return (S().Store and S():Store("guild")) or {} end
local function Val(key) local r = Store()[key] return r and r.v or "" end

------------------------------------------------------------------------
-- Settings (GS:bank_*)
------------------------------------------------------------------------
function BK:On() return Val("GS:bank_on") == "1" end

-- Bank characters, sorted: { name, owner, reads }, reads any of b k m g
function BK:Mules()
    local out = {}
    for name, m in pairs(S():BankMules()) do out[#out + 1] = { name = name, owner = m.owner, reads = m.reads } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

function BK:SetMules(list)
    local parts = {}
    for _, m in ipairs(list) do parts[#parts + 1] = table.concat({ m.name, m.owner, m.reads or "" }, ",") end
    return S():Set("GS:bank_mules", table.concat(parts, ";"))
end

function BK:SetOn(on) return S():Set("GS:bank_on", on and "1" or "0") end

-- Open requests allowed at once per rank index; nil = unlimited
function BK:Limit(rankIndex)
    for r, n in Val("GS:bank_limits"):gmatch("(%d+):(%d+)") do
        if tonumber(r) == rankIndex then return tonumber(n) end
    end
    return nil
end

function BK:SetLimit(rankIndex, n)
    local out = {}
    for r, v in Val("GS:bank_limits"):gmatch("(%d+):(%d+)") do
        if tonumber(r) ~= rankIndex then out[#out + 1] = r .. ":" .. v end
    end
    if n then out[#out + 1] = rankIndex .. ":" .. n end
    table.sort(out, function(a, b) return tonumber(a:match("^%d+")) < tonumber(b:match("^%d+")) end)
    return S():Set("GS:bank_limits", table.concat(out, ","))
end

-- Is this character the Guild Master or allowed to enter the settings?
function BK:MayManage() return ns.DB:HasPerm("bankmanage") end

------------------------------------------------------------------------
-- Consent of a bank character's owner (BC:<character>)
------------------------------------------------------------------------
-- "1" shared, "0" declined, nil not asked yet
function BK:Consent(mule)
    local v = Val("BC:" .. mule)
    if v == "1" or v == "0" then return v end
    return nil
end

function BK:SetConsent(mule, share)
    local ok, why = S():Set("BC:" .. mule, share and "1" or "0")
    if ok then self:PublishMine() end
    return ok, why
end

-- Bank characters I own that haven't been asked yet (for the prompt)
function BK:UnaskedMine()
    local out = {}
    for _, m in ipairs(self:Mules()) do
        if S():BankOwns(Me(), m.name) and self:Consent(m.name) == nil then out[#out + 1] = m end
    end
    return out
end

------------------------------------------------------------------------
-- Pages: writing and reading a source
------------------------------------------------------------------------
local function Body(items)
    local ids = {}
    for id in pairs(items) do ids[#ids + 1] = id end
    table.sort(ids)
    local pages, cur = {}, {}
    local size = 0
    for _, id in ipairs(ids) do
        local piece = id .. ":" .. items[id]
        if size + #piece + 1 > PAGE_BYTES and #cur > 0 then
            pages[#pages + 1] = table.concat(cur, ",")
            cur, size = {}, 0
        end
        cur[#cur + 1] = piece
        size = size + #piece + 1
    end
    pages[#pages + 1] = table.concat(cur, ",")
    return pages
end

local function ParsePage(v)
    local t, pages, gold, body = (v or ""):match("^(%w+);(%d+);(%d*);([%d:,]*)$")
    if not t then return nil end
    return { t = tonumber(t, 36) or 0, pages = tonumber(pages), gold = tonumber(gold), body = body }
end

-- Writes a source's stock; unchanged pages are left alone, surplus ones removed
function BK:WriteSource(source, items, gold, t)
    local bodies = Body(items)
    local first = ParsePage(Val("BK:" .. source .. ":1"))
    local old = first and first.pages or 0
    local same = first and old == #bodies and (first.gold or 0) == (gold or 0)
    if same then
        for i = 1, #bodies do
            local p = ParsePage(Val("BK:" .. source .. ":" .. i))
            if not p or p.body ~= bodies[i] then same = false break end
        end
    end
    if same then return true end
    local stamp = S().Base36(t or ns.DB:Now())
    for i, body in ipairs(bodies) do
        local ok, why = S():Set(("BK:%s:%d"):format(source, i), table.concat({ stamp, #bodies, gold or "", body }, ";"))
        if not ok then return nil, why end
    end
    for i = #bodies + 1, old do S():Set(("BK:%s:%d"):format(source, i), "") end
    return true
end

-- A source's stock: { items = {id=count}, t, gold } or nil (missing or incomplete)
function BK:ReadSource(source)
    local first = ParsePage(Val("BK:" .. source .. ":1"))
    if not first then return nil end
    local items = {}
    for i = 1, first.pages do
        local p = ParsePage(Val("BK:" .. source .. ":" .. i))
        if not p then return nil end
        for id, n in p.body:gmatch("(%d+):(%d+)") do items[tonumber(id)] = (items[tonumber(id)] or 0) + tonumber(n) end
    end
    return { items = items, t = first.t, gold = first.gold }
end

------------------------------------------------------------------------
-- What this character saw (account-wide), and publishing it
------------------------------------------------------------------------
local function Saved()
    local sv = ns.DB.sv
    if not sv then return nil end
    sv.bank = sv.bank or {}
    return sv.bank
end

local function Sum(into, items) for id, n in pairs(items) do into[id] = (into[id] or 0) + n end end

function BK:Remember(source, entry)
    local saved = Saved()
    if not saved then return end
    local me = Me()
    local mine = saved[me] or { parts = {}, tabs = {} }
    saved[me] = mine
    mine.seen = ns.DB:Now()
    if source:match("^g%d$") then mine.tabs[source] = entry else mine.parts[source] = entry end
end

-- One bank character's stock as the reads allow: m (bags, bank, mail) and n (own guild's bank)
local function Snapshot(mule, reads)
    local saved = Saved()
    local mine = saved and saved[mule]
    if not mine then return nil end
    local m, n, gold, t = {}, {}, nil, 0
    local haveM, haveN = false, false
    local map = { b = "bags", k = "bank", m = "mail" }
    for flag, part in pairs(map) do
        local e = reads:find(flag, 1, true) and mine.parts[part]
        if e then Sum(m, e.items) haveM = true t = math.max(t, e.t) end
    end
    if reads:find("g", 1, true) then
        for _, e in pairs(mine.tabs) do Sum(n, e.items) haveN = true gold = (gold or 0) + (e.gold or 0) t = math.max(t, e.t) end
    end
    return { m = haveM and m or nil, n = haveN and n or nil, t = t }
end

-- Publishes what this character knows: the guild bank tabs it has seen
-- (when the bank is on) and the bank characters it owns (when shared)
function BK:PublishMine()
    if not ns.DB:Guild() then return end
    local me = Me()
    if self:On() then
        local saved = Saved()
        local mine = saved and saved[me]
        -- (guild bank tabs are this guild's only for a member of it; a bank character's own guild's
        -- bank goes out below as its own source)
        if mine and ns.Roster and ns.Roster.byName and ns.Roster.byName[me] and not self:IsMule(me) then
            for tab, e in pairs(mine.tabs) do self:WriteSource(tab, e.items, e.gold, e.t) end
        end
    end
    for _, m in ipairs(self:Mules()) do
        if S():BankOwns(me, m.name) and self:Consent(m.name) == "1" then
            local snap = Snapshot(m.name, m.reads or "")
            if snap and snap.m then self:WriteSource("m" .. m.name, snap.m, nil, snap.t) end
            if snap and snap.n then self:WriteSource("n" .. m.name, snap.n, nil, snap.t) end
        end
    end
end

function BK:IsMule(name) return S():BankMules()[name] ~= nil end

-- A fresh scan: remember it, publish a moment later
ns:On("BANK_SCANNED", function(source)
    local e = ns.BankScan and ns.BankScan.found[source]
    if e then BK:Remember(source, e) end
    ns.Debounce("bankpublish", 5, function() BK:PublishMine() end)
end)

------------------------------------------------------------------------
-- Stock for the Bank tab
------------------------------------------------------------------------
-- Every source that may show: { id, kind = "guild"|"mule"|"mule-guild", label, items, t, gold, owner }
function BK:Sources()
    local out = {}
    for i = 1, 8 do
        local r = self:ReadSource("g" .. i)
        if r then out[#out + 1] = { id = "g" .. i, kind = "guild", label = "Guild bank, tab " .. i, items = r.items, t = r.t, gold = r.gold } end
    end
    for _, m in ipairs(self:Mules()) do
        if self:Consent(m.name) == "1" then
            local r = self:ReadSource("m" .. m.name)
            if r then out[#out + 1] = { id = "m" .. m.name, kind = "mule", label = m.name, items = r.items, t = r.t, owner = m.owner } end
            local n = self:ReadSource("n" .. m.name)
            if n then out[#out + 1] = { id = "n" .. m.name, kind = "mule-guild", label = m.name .. " (its guild's bank, withdraw first)", items = n.items, t = n.t, owner = m.owner } end
        end
    end
    return out
end

-- Items in total over every source: id -> count
function BK:Totals()
    local total = {}
    for _, s in ipairs(self:Sources()) do Sum(total, s.items) end
    return total
end

-- Bank gold (read-only) in copper, or nil
function BK:Gold()
    local best, t = nil, -1
    for _, s in ipairs(self:Sources()) do
        if s.kind == "guild" and s.gold and s.t > t then best, t = s.gold, s.t end
    end
    return best
end

------------------------------------------------------------------------
-- Requests (BR)
------------------------------------------------------------------------
-- An item's name (a link when the game knows it), and whether it was found.
-- Unknown items are asked for; GET_ITEM_INFO_RECEIVED follows when they arrive.
function ns.ItemName(id)
    id = tonumber(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, link = false, nil, nil
    if fn and id then ok, name, link = pcall(fn, id) end
    if ok and type(link) == "string" then return link, true end
    if ok and type(name) == "string" then return name, true end
    if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return "item " .. tostring(id), false
end

function BK.ParseRequest(v)
    local stage, who, item, count, approver, sender, note = (v or ""):match("^(%l);([^;]+);(%d+);(%d+);([^;]*);([^;]*);(.*)$")
    if not stage then return nil end
    return { stage = stage, requester = who, item = tonumber(item), count = tonumber(count), approver = approver, sender = sender, note = note }
end

local function Encode(r)
    return table.concat({ r.stage, r.requester, r.item, r.count, r.approver or "", r.sender or "", r.note or "" }, ";")
end

local function Clip(s, n) return (tostring(s or ""):gsub("[;|\t\r\n]", " "):sub(1, n)) end

-- Every request: { id, t, a (last author), stage, requester, item, count, approver, sender, note }
function BK:Requests()
    local out = {}
    for key, rec in pairs(Store()) do
        local id = key:match("^BR:(.+)$")
        local r = id and BK.ParseRequest(rec.v)
        if r then r.id, r.t, r.a = id, rec.t, rec.a out[#out + 1] = r end
    end
    table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.id < b.id end)
    return out
end

function BK:Open() local out = {} for _, r in ipairs(self:Requests()) do if r.stage == "r" or r.stage == "a" then out[#out + 1] = r end end return out end

function BK:OpenCount(requester)
    local n = 0
    for _, r in ipairs(self:Open()) do if r.requester == requester then n = n + 1 end end
    return n
end

-- May I make one more request? (my rank's limit, counted over my open ones); true or false, limit
function BK:WithinLimit(requester)
    local rank = ns.DB:MyRankIndex()
    local limit = rank and self:Limit(rank)
    if not limit then return true end
    return self:OpenCount(requester or Me()) < limit, limit
end

local seq = 0
local function NewID()
    seq = seq + 1
    return S().Base36(ns.DB:Now()) .. S().Base36(math.random(46656, 1679615)):sub(1, 3) .. seq
end

function BK:Request(item, count, note)
    item, count = tonumber(item), tonumber(count)
    if not (item and count and count >= 1 and count <= 99999) then return nil, "Pick an item and a number." end
    if not self:On() then return nil, "The guild bank is off." end
    local ok, limit = self:WithinLimit()
    if not ok then return nil, ("You have %d open requests (your rank's limit)."):format(limit) end
    local id = NewID()
    local r = { stage = "r", requester = Me(), item = item, count = count, note = Clip(note, 100) }
    local set, why = S():Set("BR:" .. id, Encode(r))
    return set and id or nil, why
end

local function Move(self, id, stage, field)
    local rec = Store()["BR:" .. id]
    local r = rec and BK.ParseRequest(rec.v)
    if not r then return nil, "That request is gone." end
    if r.stage == "s" or r.stage == "d" or r.stage == "c" then return nil, "That request is finished." end
    r.stage = stage
    if field then r[field] = Me() end
    if stage == "s" and r.approver == "" then r.approver = Me() end
    return S():Set("BR:" .. id, Encode(r))
end

function BK:Approve(id) return Move(self, id, "a", "approver") end
function BK:Decline(id) return Move(self, id, "d", "approver") end
function BK:Send(id) return Move(self, id, "s", "sender") end
function BK:Cancel(id) return Move(self, id, "c") end

-- Open requests above a rank's limit, for officers to see
function BK:OverLimit(r)
    local e = ns.Roster and ns.Roster.byName and ns.Roster.byName[r.requester]
    local limit = e and self:Limit(e.rankIndex)
    return limit ~= nil and self:OpenCount(r.requester) > limit
end

------------------------------------------------------------------------
-- Needs (BD)
------------------------------------------------------------------------
function BK:Needs()
    local total, out = self:Totals(), {}
    for key, rec in pairs(Store()) do
        local id = key:match("^BD:(.+)$")
        local item, want, note = (rec.v or ""):match("^(%d+);(%d+);(.*)$")
        if id and item then
            item, want = tonumber(item), tonumber(want)
            out[#out + 1] = { id = id, t = rec.t, item = item, wanted = want, note = note, have = total[item] or 0 }
        end
    end
    table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.id < b.id end)
    return out
end

function BK:PostNeed(item, wanted, note)
    item, wanted = tonumber(item), tonumber(wanted)
    if not (item and wanted and wanted >= 1 and wanted <= 999999) then return nil, "Pick an item and a number." end
    local id = NewID()
    local set, why = S():Set("BD:" .. id, ("%d;%d;%s"):format(item, wanted, Clip(note, 100)))
    return set and id or nil, why
end

function BK:RemoveNeed(id) return S():Set("BD:" .. id, "") end

-- publish what we know a while after login, once the sync has had time to settle
C_Timer.After(45, function() if ns.DB:Guild() then BK:PublishMine() end end)
