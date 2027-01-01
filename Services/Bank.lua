--[[
    Nootropic Guild Manager - the guild bank (3.6, docs/RELEASE-3.6.md)
    Stock, requests and needs, on top of the records in Core/Records.lua:

      BK:<source>:<page>  = "scanned;pages;gold;item:count,item:count"
                            source g1..g8 (a guild bank tab), m<character>
                            (a bank character's bags, bank and mailbox), n<character>
                            (a bank character's own guild's bank, up to 3.6.4),
                            o<Guild> (3.6.5: another guild's bank, once for all the bank
                            characters in it: "scanned;pages;gold;chars;body")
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
    local chars
    if not t then
        t, pages, gold, chars, body = (v or ""):match("^(%w+);(%d+);(%d*);([^;|\t\n]+);([%d:,]*)$")
        if not t then return nil end
    end
    return { t = tonumber(t, 36) or 0, pages = tonumber(pages), gold = tonumber(gold), body = body, chars = chars }
end

local function CharList(chars)
    local out = {}
    for name in (chars or ""):gmatch("[^,]+") do out[#out + 1] = name end
    return out
end

-- A guild's name as a key part (no separators)
local function KeyName(name) return ((name or ""):gsub("[:;,|\t\r\n]", " "):sub(1, 40)) end

-- Writes a source's stock; unchanged pages are left alone, surplus ones removed
function BK:WriteSource(source, items, gold, t, chars)
    local bodies = Body(items)
    local first = ParsePage(Val("BK:" .. source .. ":1"))
    local old = first and first.pages or 0
    -- a guild bank tab is published by everyone who has had the bank open, each from
    -- their own last look (3.6.23): an older look never replaces a newer one
    if first and source:match("^g%d$") and first.t > (t or ns.DB:Now()) then return true end
    local same = first and old == #bodies and (first.gold or 0) == (gold or 0) and (first.chars or "") == (chars or "")
    if same then
        for i = 1, #bodies do
            local p = ParsePage(Val("BK:" .. source .. ":" .. i))
            if not p or p.body ~= bodies[i] then same = false break end
        end
    end
    if same then return true end
    local stamp = S().Base36(t or ns.DB:Now())
    for i, body in ipairs(bodies) do
        local ok, why = S():Set(("BK:%s:%d"):format(source, i), table.concat(chars and { stamp, #bodies, gold or "", chars, body } or { stamp, #bodies, gold or "", body }, ";"))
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
    return { items = items, t = first.t, gold = first.gold, chars = first.chars }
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

-- The guild this character is in now (a tab scan remembers which guild's bank it was)
local function GuildName() return GetGuildInfo and GetGuildInfo("player") or nil end

-- One bank character's stock as the reads allow: m (bags, bank, mail) and n (own guild's bank)
local function Snapshot(mule, reads)
    local saved = Saved()
    local mine = saved and saved[mule]
    if not mine then return nil end
    local m, n, gold, t, guild = {}, {}, nil, 0, nil
    local haveM, haveN = false, false
    local map = { b = "bags", k = "bank", m = "mail" }
    for flag, part in pairs(map) do
        local e = reads:find(flag, 1, true) and mine.parts[part]
        if e then Sum(m, e.items) haveM = true t = math.max(t, e.t) end
    end
    if reads:find("g", 1, true) then
        -- one guild's tabs only: a character that changed guilds still has the
        -- old one's saved until each is seen again
        local newest, of = 0, ""
        for _, e in pairs(mine.tabs) do
            if e.t > newest then newest, of = e.t, e.guild or "" end
        end
        for _, e in pairs(mine.tabs) do
            if (e.guild or "") == of then
                Sum(n, e.items) haveN = true gold = (gold or 0) + (e.gold or 0) t = math.max(t, e.t)
            end
        end
        if of ~= "" then guild = of end
    end
    return { m = haveM and m or nil, n = haveN and n or nil, t = t, guild = guild }
end

-- Publishes what this character knows: the guild bank tabs it has seen
-- (when the bank is on) and the bank characters it owns (when shared)
function BK:PublishMine()
    if not ns.DB:Guild() then return end
    local me = Me()
    if self:On() then
        local saved = Saved()
        local mine = saved and saved[me]
        -- (only tabs seen in the guild you're in now, as a member of it: they are saved for the
        -- whole account and stay after a guild change. A bank character in another guild has that
        -- guild's bank go out below as its own source.)
        local guild = GuildName()
        if mine and ns.Roster and ns.Roster.byName and ns.Roster.byName[me] then
            for tab, e in pairs(mine.tabs) do
                if e.guild == guild then self:WriteSource(tab, e.items, e.gold, e.t) end
            end
        end
    end
    for _, m in ipairs(self:Mules()) do
        if S():BankOwns(me, m.name) and self:Consent(m.name) == "1" then
            local snap = Snapshot(m.name, m.reads or "")
            if snap and snap.m then self:WriteSource("m" .. m.name, snap.m, nil, snap.t) end
            if snap and snap.n then self:PublishOtherGuild(m.name, snap) end
        end
    end
end

-- Another guild's bank, seen by one of its bank characters: one source for the
-- whole guild. The characters named are the ones still listed and sharing; the
-- newer scan's items win, so two characters in it never double the stock.
function BK:PublishOtherGuild(mule, snap)
    local guild = KeyName(snap.guild ~= nil and snap.guild or (ns.ShortName(mule) .. "'s guild"))
    local own = GuildName() and KeyName(GuildName())
    self:LeaveOtherGuilds(mule, guild ~= own and guild or nil)
    -- a bank character in this guild: its guild's bank is this one, already in the guild tabs
    if guild == own then return true end
    local source = "o" .. guild
    local old = self:ReadSource(source)
    local chars, seen = {}, {}
    local function add(name)
        if not seen[name] and self:IsMule(name) and self:Consent(name) == "1" then seen[name] = true chars[#chars + 1] = name end
    end
    add(mule)
    for _, name in ipairs(CharList(old and old.chars)) do add(name) end
    table.sort(chars)
    local items, t = snap.n, snap.t
    if old and old.t > snap.t then items, t = old.items, old.t end
    return self:WriteSource(source, items, nil, t, table.concat(chars, ","))
end

-- A bank character that changed guilds comes off the other banks it was named
-- on (`keep` is the one it's in now); a bank left with nobody is emptied.
function BK:LeaveOtherGuilds(mule, keep)
    local gone = {}
    for key, rec in pairs(Store()) do
        local guild = key:match("^BK:o([^:]+):1$")
        if guild and guild ~= keep and (rec.v or "") ~= "" then
            local first = ParsePage(rec.v)
            for _, name in ipairs(CharList(first and first.chars)) do
                if name == mule then gone[#gone + 1] = guild break end
            end
        end
    end
    for _, guild in ipairs(gone) do
        local old = self:ReadSource("o" .. guild)
        if old then
            local chars = {}
            for _, name in ipairs(CharList(old.chars)) do
                if name ~= mule then chars[#chars + 1] = name end
            end
            if #chars > 0 then
                self:WriteSource("o" .. guild, old.items, nil, old.t, table.concat(chars, ","))
            else
                for i = 1, ParsePage(Val("BK:o" .. guild .. ":1")).pages do S():Set(("BK:o%s:%d"):format(guild, i), "") end
            end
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
-- Every source that may show: { id, fkey, kind = "guild"|"mule"|"mule-guild"|"other-guild", label, items, t, gold,
-- owner (a bank character's owner), owners and chars (for an other guild) }.
-- fkey is what the Filter names: "guild", a bank character's name, or "o<Guild>".
-- `filter` (optional): { sources = { [fkey] = true }, owner = name, noOther = true }
local function Passes(s, filter)
    if not filter then return true end
    if filter.noOther and (s.kind == "mule-guild" or s.kind == "other-guild") then return false end
    if filter.sources and next(filter.sources) and not filter.sources[s.fkey] then return false end
    if filter.owner and filter.owner ~= "" then
        if s.owner == filter.owner then return true end
        for _, o in ipairs(s.owners or {}) do if o == filter.owner then return true end end
        return false
    end
    return true
end

-- every source is read from its pages, and the Bank tab asks several times per
-- redraw: the full list is kept until a record changes
local cached, cachedStore, cachedVersion
function BK:Sources(filter)
    local store, version = Store(), S().storeVersion
    if cached and version and store == cachedStore and version == cachedVersion then
        if not filter then return cached end
        local kept = {}
        for _, s2 in ipairs(cached) do if Passes(s2, filter) then kept[#kept + 1] = s2 end end
        return kept
    end
    local out = {}
    for i = 1, 8 do
        local r = self:ReadSource("g" .. i)
        if r then out[#out + 1] = { id = "g" .. i, fkey = "guild", kind = "guild", label = "Guild bank, tab " .. i, items = r.items, t = r.t, gold = r.gold } end
    end
    local mules = S():BankMules()
    local covered = {}
    -- other guilds' banks: once each, while one of its characters is still listed and sharing
    for key, rec in pairs(Store()) do
        local guild = key:match("^BK:o([^:]+):1$")
        if guild and (rec.v or "") ~= "" then
            local r = self:ReadSource("o" .. guild)
            if r and r.chars then
                local chars, owners, seenOwner = {}, {}, {}
                for _, name in ipairs(CharList(r.chars)) do
                    local m = mules[name]
                    if m and self:Consent(name) == "1" then
                        chars[#chars + 1] = ns.ShortName(name)
                        covered[name] = true
                        if not seenOwner[m.owner] then seenOwner[m.owner] = true owners[#owners + 1] = m.owner end
                    end
                end
                if #chars > 0 then
                    table.sort(chars) table.sort(owners)
                    out[#out + 1] = { id = "o" .. guild, fkey = "o" .. guild, kind = "other-guild", guild = guild,
                        label = ("%s's bank (%s)"):format(guild, table.concat(chars, ", ")),
                        items = r.items, t = r.t, owners = owners, chars = chars }
                end
            end
        end
    end
    for _, m in ipairs(self:Mules()) do
        if self:Consent(m.name) == "1" then
            local r = self:ReadSource("m" .. m.name)
            if r then out[#out + 1] = { id = "m" .. m.name, fkey = m.name, kind = "mule", label = m.name, items = r.items, t = r.t, owner = m.owner } end
            local n = (not covered[m.name]) and self:ReadSource("n" .. m.name)
            if n then out[#out + 1] = { id = "n" .. m.name, fkey = m.name, kind = "mule-guild", label = m.name .. " (its guild's bank, withdraw first)", items = n.items, t = n.t, owner = m.owner } end
        end
    end
    cached, cachedStore, cachedVersion = out, store, version
    if filter then
        local kept = {}
        for _, s2 in ipairs(out) do if Passes(s2, filter) then kept[#kept + 1] = s2 end end
        return kept
    end
    return out
end

-- Do I own the bank character(s) behind this source? (the green lines)
function BK:IsMine(s2)
    local me = Me()
    if s2.kind == "mule" or s2.kind == "mule-guild" then return S():BankOwns(me, s2.fkey) end
    if s2.kind == "other-guild" then
        for _, name in ipairs(CharList(Val("BK:" .. s2.id .. ":1"):match("^%w+;%d+;%d*;([^;]+);") or "")) do
            if S():BankOwns(me, name) then return true end
        end
    end
    return false
end

-- Where an item is held: { source, label, kind, n, t, owner, mine } per source, guild bank first
-- (fastest to reach), then the newest scan. `mine`: I own that bank character.
-- `sources`: Sources(filter) from the caller, when it asks about several items.
function BK:Holders(id, filter, sources)
    local out = {}
    for _, s2 in ipairs(sources or self:Sources(filter)) do
        local n = s2.items[id]
        if n and n > 0 then
            out[#out + 1] = { source = s2.id, fkey = s2.fkey, label = s2.label, kind = s2.kind, n = n, t = s2.t, owner = s2.owner, owners = s2.owners, mine = self:IsMine(s2) }
        end
    end
    table.sort(out, function(a, b)
        local ga, gb = a.kind == "guild" and 0 or 1, b.kind == "guild" and 0 or 1
        if ga ~= gb then return ga < gb end
        if a.t ~= b.t then return a.t > b.t end
        return a.label < b.label
    end)
    return out
end

-- The owners of the shared bank characters, for the Filter
function BK:Owners()
    local seen, out = {}, {}
    for _, m in ipairs(self:Mules()) do
        if self:Consent(m.name) == "1" and not seen[m.owner] then seen[m.owner] = true out[#out + 1] = m.owner end
    end
    table.sort(out)
    return out
end

-- Deletes what a removed (or no longer sharing) bank character left behind:
-- its stock pages, its consent and what it saw (account-wide). Every client does
-- this on its own, so no delete message has to reach anyone; the authority
-- check refuses any copy of it that arrives later.
function BK:Purge()
    local store = (S().Store and S():Store("guild"))
    if not store then return 0 end
    if store["GS:bank_mules"] == nil then return 0 end -- the list hasn't arrived: nothing is "removed" yet
    local mules = S():BankMules()
    local function live(name) return mules[name] ~= nil and self:Consent(name) ~= "0" end
    local dead = {}
    for key, rec in pairs(store) do
        local kind, name = key:match("^BK:([mn])([^:]+):%d+$")
        if kind then
            if not live(name) then dead[#dead + 1] = key end
        elseif key:match("^BK:o[^:]+:%d+$") then
            local source = key:match("^BK:(o[^:]+):%d+$")
            local first = store["BK:" .. source .. ":1"]
            local any = false
            for _, c in ipairs(CharList(first and (first.v or ""):match("^%w+;%d+;%d*;([^;]+);"))) do
                if mules[c] and self:Consent(c) == "1" then any = true end
            end
            if not any then dead[#dead + 1] = key end
        else
            local c = key:match("^BC:(.+)$")
            if c and not mules[c] then dead[#dead + 1] = key end
        end
    end
    for _, key in ipairs(dead) do store[key] = nil end
    if #dead > 0 then S().storeVersion = (S().storeVersion or 0) + 1 end
    -- What its owner's characters saw (account-wide) goes too, but only for a character this
    -- guild's list used to name and now doesn't (or whose owner said no here): another guild
    -- using NGM may not list it, and that says nothing about this guild's list.
    local saved = Saved()
    local dropped = 0
    local sv = ns.DB.sv
    local key = ns.DB.GuildKey and ns.DB:GuildKey()
    if saved and sv and key then
        sv.bankListed = sv.bankListed or {}
        local before = sv.bankListed[key] or {}
        local now = {}
        for name in pairs(mules) do now[name] = true end
        for char, mine in pairs(saved) do
            local gone = (before[char] and not mules[char]) or self:Consent(char) == "0"
            if gone and not (mules[char] and self:Consent(char) ~= "0") then
                if next(mine.parts or {}) then mine.parts = {} dropped = dropped + 1 end
                if mules[char] or before[char] then
                    if next(mine.tabs or {}) and not (ns.Roster and ns.Roster.byName and ns.Roster.byName[char]) then mine.tabs = {} dropped = dropped + 1 end
                end
                if not next(mine.parts or {}) and not next(mine.tabs or {}) then saved[char] = nil end
            end
        end
        sv.bankListed[key] = now
    end
    if #dead > 0 or dropped > 0 then
        if S().auditCache ~= nil then S().auditCache = nil end
        ns:Fire("BANK_CHANGED")
    end
    return #dead
end

ns:On("BANK_CHANGED", function() ns.Debounce("bankpurge", 1, function() BK:Purge() end) end)
ns:On("GUILD_SETTINGS_CHANGED", function() ns.Debounce("bankpurge", 1, function() BK:Purge() end) end)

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

-- Open requests above a rank's limit, for officers to see. `counts`: open
-- requests by requester, when the caller has them already.
function BK:OverLimit(r, counts)
    local e = ns.Roster and ns.Roster.byName and ns.Roster.byName[r.requester]
    local limit = e and self:Limit(e.rankIndex)
    return limit ~= nil and (counts and counts[r.requester] or self:OpenCount(r.requester)) > limit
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
