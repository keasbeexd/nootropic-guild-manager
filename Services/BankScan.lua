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
-- (the bank itself is -1; bank bags and, where the game has them, bank tabs follow).
-- Only while the bank is open, and only once the game has the bank's own slots:
-- a read before then would keep an empty bank (3.6.13).
SC.bankOpen = false
SC.bk = { opens = 0, reads = 0, early = 0 }

function SC:ScanBank()
    if not self.bankOpen then return end
    local items, ids = {}, {}
    local main = ReadBag(-1, items)
    if main == 0 then
        self.bk.early = self.bk.early + 1
        Say("bank: the game has no bank slots yet, not kept")
        return
    end
    ids[1] = "-1=" .. main
    local last = (NUM_BAG_SLOTS or 4) + (NUM_BANKBAGSLOTS or 7) + 8
    for bag = (NUM_BAG_SLOTS or 4) + 1, last do
        local n = ReadBag(bag, items)
        if n > 0 then ids[#ids + 1] = bag .. "=" .. n end
    end
    self.bk.reads = self.bk.reads + 1
    Keep("bank", items)
    local kinds, count = Total(items)
    Say("bank: %d kinds, %d items (container ids %s)", kinds, count, table.concat(ids, " "))
end

-- The bank opened or closed. The game can say so in more than one way (the event, the
-- interaction manager, the bank window), and a client may use only some of them.
function SC:BankOpened()
    if self.bankOpen then return end
    self.bankOpen = true
    self.bk.opens = self.bk.opens + 1
    -- once the contents have had time to arrive, and once more in case they were slow
    C_Timer.After(1, function() SC:ScanBank() end)
    C_Timer.After(4, function() SC:ScanBank() end)
end

function SC:BankClosed()
    self.bankOpen = false
end

-- Something moved in the bank while it is open: read it again
local function BankChanged()
    if SC.bankOpen then ns.Debounce("bankscan", 1, function() SC:ScanBank() end) end
end

local bankHooked
local function HookBankWindow()
    local f = _G.BankFrame
    if bankHooked or not (f and f.HookScript) then return end
    bankHooked = true
    f:HookScript("OnShow", function() SC:BankOpened() end)
    f:HookScript("OnHide", function() SC:BankClosed() end)
end

function SC:BankLine()
    local bk = self.bk
    return ("bank: opened %d time(s) this session, read %d, too early %d, open now %s"):format(bk.opens, bk.reads, bk.early, self.bankOpen and "yes" or "no")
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

-- Guild bank: ask for every tab we may view, read each as the game answers.
-- The game may not know the tabs the moment the bank opens (GetNumGuildBankTabs
-- answers 0 on a first open): we ask again a few times, and again when the tab
-- list arrives (GUILDBANK_UPDATE_TABS). Whatever tab the game answers for while
-- the bank is open is read, asked for or not (3.6.13: a GM's bank never loaded).
local pending
SC.gb = { starts = 0, tabs = nil, viewable = nil, slotEvents = 0, reads = 0 }

local function BankOpen()
    if ns.BankFame and ns.BankFame.IsOpen then return ns.BankFame:IsOpen() end
    local f = _G.GuildBankFrame
    return f and f.IsShown and f:IsShown() or false
end

local function Count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

function SC:StartGuildBank(retry)
    if not (GetNumGuildBankTabs and GetGuildBankTabInfo and QueryGuildBankTab) then Say("no guild bank functions here") return end
    pending = pending or {}
    local gb = self.gb
    gb.starts = gb.starts + 1
    local tabs, viewable = GetNumGuildBankTabs() or 0, 0
    for tab = 1, tabs do
        local _, _, canView = GetGuildBankTabInfo(tab)
        if canView then
            viewable = viewable + 1
            if not pending[tab] and not (self.found["g" .. tab] and self.found["g" .. tab].session == gb.session) then
                pending[tab] = true
                QueryGuildBankTab(tab)
            end
        end
    end
    gb.tabs, gb.viewable = tabs, viewable
    Say("guild bank opened: %d tab(s), %d viewable, %d waiting", tabs, viewable, Count(pending))
    -- the tabs aren't known yet: ask again shortly while the bank stays open
    retry = retry or 0
    if viewable == 0 and retry < 4 and C_Timer then
        C_Timer.After(1.5 * (retry + 1), function() if BankOpen() then SC:StartGuildBank(retry + 1) end end)
    end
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
    self.gb.reads = self.gb.reads + 1
    Keep("g" .. tab, items, { gold = gold, guild = guildName, session = self.gb.session })
    local kinds, count = Total(items)
    Say("guild bank tab %d: %d kinds, %d items%s", tab, kinds, count, gold and (", gold %d copper"):format(gold) or "")
end

function SC:OnGuildBankSlots()
    self.gb.slotEvents = self.gb.slotEvents + 1
    local tab = GetCurrentGuildBankTab and GetCurrentGuildBankTab()
    -- the tab the game just answered for is read as it is, asked for or not
    if tab and tab >= 1 and (pending and pending[tab] or BankOpen()) then
        self:ReadGuildTab(tab)
        if pending then pending[tab] = nil end
    end
    -- the others we asked for only once they show items (an empty answer may just not have arrived)
    for t in pairs(pending or {}) do
        for slot = 1, 98 do
            if GetGuildBankItemLink(t, slot) then
                self:ReadGuildTab(t)
                pending[t] = nil
                break
            end
        end
    end
end

function SC:OnGuildBankOpened()
    pending = {}
    self.gb.session = (self.gb.session or 0) + 1
    self:StartGuildBank()
end

-- One line on the guild bank side of the scan, for /ngm bankscan
function SC:GuildBankLine()
    local gb = self.gb
    return ("guild bank: opened %d time(s) this session, tabs %s, viewable %s, waiting %d, game answers %d, tabs read %d"):format(
        gb.session or 0, tostring(gb.tabs or "?"), tostring(gb.viewable or "?"), Count(pending), gb.slotEvents, gb.reads)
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
    ns:Print(SC:BankLine())
    ns:Print(SC:GuildBankLine())
end

ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(5, function() SC:ScanBags() end) end)
-- (a moment later and once: bags change with every shot of ammo and every loot)
ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
    if SC.found.bags then ns.Debounce("bagscan", 1, function() SC:ScanBags() end) end
    BankChanged()
end)
ns:RegisterEvent("BANKFRAME_OPENED", function() SC:BankOpened() end)
ns:RegisterEvent("BANKFRAME_CLOSED", function() SC:BankClosed() end)
ns:RegisterEvent("PLAYERBANKSLOTS_CHANGED", BankChanged)
do
    local kind = Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker
    if kind then
        ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, t) if t == kind then SC:BankOpened() end end)
        ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, t) if t == kind then SC:BankClosed() end end)
    end
end
HookBankWindow()
ns:RegisterEvent("MAIL_INBOX_UPDATE", function() C_Timer.After(0.5, function() SC:ScanMail() end) end)
ns:RegisterEvent("GUILDBANKFRAME_OPENED", function() SC:OnGuildBankOpened() end)
ns:RegisterEvent("GUILDBANKBAGSLOTS_CHANGED", function() SC:OnGuildBankSlots() end)
ns:RegisterEvent("GUILDBANK_UPDATE_TABS", function() if BankOpen() then SC:StartGuildBank() end end)
