--[[
    Nootropic Guild Manager - guild bank scanners (3.6, docs/RELEASE-3.6.md)
    Reads what a character holds: bags, bank, mailbox attachments and, with a
    guild bank open, its tabs. Items are kept by item ID and count only.

      ns.BankScan.found[source] = { t = time, items = { [itemID] = count }, gold = copper? }
      source: "bags", "bank", "mail", "g1".."g8" (guild bank tabs)

    Test build: every scan prints a line to chat, and /ngm bankscan prints
    what is held and which bag IDs the game answered for.
]]
local _, ns = ...
local SC = {}
ns.BankScan = SC
SC.found = {}
SC.verbose = false -- chat messages from the scans; on for debugging only

local function Say(fmt, ...)
    if SC.verbose then ns:Print("bank scan: " .. fmt:format(...)) end
end

local function Total(items)
    local kinds, count = 0, 0
    for _, n in pairs(items) do kinds = kinds + 1 count = count + n end
    return kinds, count
end

local function Keep(source, items, extra)
    local entry = { t = ns.DB:Now(), items = items }
    if extra then for k, v in pairs(extra) do entry[k] = v end end
    SC.found[source] = entry
    ns:Fire("BANK_SCANNED", source)
    return entry
end

local function IDOfLink(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Can this item be handed to someone? Bound items can't, and neither can
-- items that bind when picked up or are quest-bound (bindType 1 and 4, the 14th
-- value of GetItemInfo). Quest items that bind to no one stay. If the game
-- hasn't loaded the item yet we keep it.
local function Tradable(info)
    if info.isBound then return false end
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not fn then return true end
    local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = pcall(fn, info.itemID)
    if ok and (bindType == 1 or bindType == 4) then return false end
    return true
end

-- Counts the items in one container into `items`; returns its slot count
local function ReadBag(bag, items)
    local slots = C_Container and C_Container.GetNumSlots and C_Container.GetNumSlots(bag)
        or (C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bag)) or 0
    for slot = 1, slots do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        -- soulbound items can't be handed out: leave them out
        if info and info.itemID and Tradable(info) then items[info.itemID] = (items[info.itemID] or 0) + (info.stackCount or 1) end
    end
    return slots
end

-- Bags: the backpack and the equipped bags (IDs 0 to NUM_BAG_SLOTS)
function SC:ScanBags()
    local items, ids = {}, {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local n = ReadBag(bag, items)
        if n > 0 then ids[#ids + 1] = bag .. "=" .. n end
    end
    Keep("bags", items)
    local kinds, count = Total(items)
    Say("bags: %d kinds, %d items (bag ids %s)", kinds, count, table.concat(ids, " "))
end

-- Bank: every container above the bags that the game gives slots for
-- (the bank itself is -1; bank bags and, where the game has them, bank tabs follow)
function SC:ScanBank()
    local items, ids = {}, {}
    local last = (NUM_BAG_SLOTS or 4) + (NUM_BANKBAGSLOTS or 7) + 8
    for bag = -1, last do
        if bag < 0 or bag > (NUM_BAG_SLOTS or 4) then
            local n = ReadBag(bag, items)
            if n > 0 then ids[#ids + 1] = bag .. "=" .. n end
        end
    end
    Keep("bank", items)
    local kinds, count = Total(items)
    Say("bank: %d kinds, %d items (container ids %s)", kinds, count, #ids > 0 and table.concat(ids, " ") or "none")
end

-- Mailbox: attachments of every letter in the inbox (needs the mailbox open)
function SC:ScanMail()
    if not (GetInboxNumItems and GetInboxItem) then Say("no mailbox functions here") return end
    local items, letters, shown = {}, 0, false
    local per = ATTACHMENTS_MAX_RECEIVE or 16
    local num = GetInboxNumItems()
    for i = 1, num do
        letters = letters + 1
        for j = 1, per do
            local name, id, _, count = GetInboxItem(i, j)
            if name then
                local item = IDOfLink(GetInboxItemLink and GetInboxItemLink(i, j)) or (type(id) == "number" and id) or nil
                if not shown then
                    shown = true
                    Say("first attachment: name=%s second=%s count=%s link id=%s", tostring(name), tostring(id), tostring(count), tostring(item))
                end
                if item then items[item] = (items[item] or 0) + (tonumber(count) or 1) end
            end
        end
    end
    Keep("mail", items)
    local kinds, count = Total(items)
    Say("mailbox: %d letters, %d kinds, %d items", letters, kinds, count)
end

-- Guild bank: ask for every tab we may view, read each as the game answers
local pending
function SC:StartGuildBank()
    if not (GetNumGuildBankTabs and GetGuildBankTabInfo and QueryGuildBankTab) then Say("no guild bank functions here") return end
    pending = {}
    for tab = 1, GetNumGuildBankTabs() do
        local _, _, canView = GetGuildBankTabInfo(tab)
        if canView then
            pending[tab] = true
            QueryGuildBankTab(tab)
        end
    end
    Say("guild bank opened: asking for %d tab(s)", (function() local n = 0 for _ in pairs(pending) do n = n + 1 end return n end)())
end

function SC:ReadGuildTab(tab)
    local items = {}
    for slot = 1, 98 do
        local link = GetGuildBankItemLink(tab, slot)
        local id = IDOfLink(link)
        if id then
            local _, count = GetGuildBankItemInfo(tab, slot)
            items[id] = (items[id] or 0) + (tonumber(count) or 1)
        end
    end
    local gold = GetGuildBankMoney and GetGuildBankMoney() or nil
    local guildName = GetGuildInfo and GetGuildInfo("player") or nil
    Keep("g" .. tab, items, { gold = gold, guild = guildName })
    local kinds, count = Total(items)
    Say("guild bank tab %d: %d kinds, %d items%s", tab, kinds, count, gold and (", gold %d copper"):format(gold) or "")
end

function SC:OnGuildBankSlots()
    if not pending then return end
    local tab = GetCurrentGuildBankTab and GetCurrentGuildBankTab()
    -- the tab the game just answered for is read as it is; the others we asked
    -- for only once they show items (an empty answer may just not have arrived)
    for t in pairs(pending) do
        local ready = t == tab
        if not ready then
            for slot = 1, 98 do
                if GetGuildBankItemLink(t, slot) then ready = true break end
            end
        end
        if ready then
            self:ReadGuildTab(t)
            pending[t] = nil
        end
    end
end

function SC:Report()
    local order = { "bags", "bank", "mail", "g1", "g2", "g3", "g4", "g5", "g6", "g7", "g8" }
    local any
    for _, s in ipairs(order) do
        local e = SC.found[s]
        if e then
            any = true
            local kinds, count = Total(e.items)
            ns:Print(("%s: %d kinds, %d items, scanned %d min ago"):format(s, kinds, count, math.floor((ns.DB:Now() - e.t) / 60)))
        end
    end
    if not any then ns:Print("Nothing scanned yet. Open your bank, mailbox or guild bank, or log in on a bank character.") end
end

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(5, function() SC:ScanBags() end) end)
ns:RegisterEvent("BAG_UPDATE_DELAYED", function() if SC.found.bags then SC:ScanBags() end end)
ns:RegisterEvent("BANKFRAME_OPENED", function() C_Timer.After(1, function() SC:ScanBank() end) end)
ns:RegisterEvent("MAIL_INBOX_UPDATE", function() C_Timer.After(0.5, function() SC:ScanMail() end) end)
ns:RegisterEvent("GUILDBANKFRAME_OPENED", function() SC:StartGuildBank() end)
ns:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED", function() SC:OnGuildBankSlots() end)
