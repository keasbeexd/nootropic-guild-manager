--[[
    Nootropic Guild Manager - Guild Bank tab (3.6, docs/RELEASE-3.6.md)
    One list with five views: Stock (every source, with Request), Requests
    (open ones: approve, decline, send, cancel), Log (finished), Needs (what the
    guild asks for) and Settings (Guild Master only: on/off, bank characters,
    limits per rank). The logic is in Services/Bank.lua.
]]
local _, ns = ...
local W = ns.Widgets
local BV = {}
ns.BankView = BV

local ROW_H = 24
local VIEWS = {
    { key = "stock", label = "Stock" },
    { key = "requests", label = "Requests" },
    { key = "log", label = "Log" },
    { key = "needs", label = "Needs" },
    { key = "settings", label = "Settings" },
}
BV.view = "stock"

local function ItemName(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, link = false, nil, nil
    if fn then ok, name, link = pcall(fn, id) end
    if ok and type(link) == "string" then return link end
    if ok and type(name) == "string" then return name end
    return "item " .. id
end
local function Ago(t) return ns.FormatDate and ns.FormatDate(t) or tostring(t) end
local function Short(n) return n and ns.ShortName(n) or "" end

-- An item typed or shift-clicked into a prompt: a link, an id, or "item:123"
local function ParseItem(text)
    return tonumber((tostring(text or ""):match("item:(%d+)"))) or tonumber((tostring(text or ""):match("^%s*(%d+)")))
end

function BV:Build(frame)
    local page = CreateFrame("Frame", nil, frame)
    page:SetAllPoints()
    page:Hide()
    self.page, self.frame = page, frame

    self.viewButtons = {}
    local prev
    for _, v in ipairs(VIEWS) do
        local b = W.Button(page, v.label, 96, 22, "alt")
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", frame, "TOPLEFT", 80, -33) end
        b:SetScript("OnClick", function() BV:SetView(v.key) end)
        b.view = v.key
        self.viewButtons[v.key] = b
        prev = b
    end

    self.action = W.Button(page, "", 150, 22)
    self.action:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -33)
    self.info = page:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.info:SetPoint("RIGHT", self.action, "LEFT", -10, 0)
    self.info:SetJustifyH("RIGHT")

    local search = CreateFrame("EditBox", "NootropicGMBankSearch", page, "SearchBoxTemplate")
    search:SetSize(200, 20)
    search:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT", 8, -6)
    search:SetAutoFocus(false)
    if search.Instructions then search.Instructions:SetText("Search items, names...") end
    search:HookScript("OnTextChanged", function(eb)
        BV.text = eb:GetText():lower()
        ns.Debounce("banksearch", 0.15, function() BV:Refresh() end)
    end)
    self.searchBox = search

    local scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -4, -6)
    scrollBox:SetPoint("BOTTOMRIGHT", frame.Inset, "BOTTOMRIGHT", -20, 4)
    local scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW_H)
    view:SetElementInitializer("Button", function(row, e) BV:InitRow(row, e) end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
    self.scrollBox = scrollBox

    self.empty = page:CreateFontString(nil, "OVERLAY", "NGMFontDim")
    self.empty:SetPoint("CENTER", scrollBox, "CENTER", 0, 20)
    self.empty:SetWidth(460)

    page:SetScript("OnShow", function() BV:Refresh() end)
    local function again() if page:IsVisible() then ns.Debounce("bankview", 0.2, function() BV:Refresh() end) end end
    ns:On("BANK_CHANGED", again)
    ns:On("BANK_SCANNED", again)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ev:SetScript("OnEvent", again)
end

function BV:SetView(key)
    self.view = key
    self:Refresh()
end

------------------------------------------------------------------------
-- Rows: { cols = {a, b, c, d}, buttons = { {label, fn}, ... }, tip = {title, ...}, onClick = fn }
------------------------------------------------------------------------
function BV:InitRow(row, e)
    if not row.built then
        row.built = true
        row:SetHeight(ROW_H)
        row.Stripe = row:CreateTexture(nil, "BACKGROUND")
        row.Stripe:SetAllPoints()
        row.Stripe:SetColorTexture(1, 1, 1, 0.035)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        row:GetHighlightTexture():SetAlpha(0.3)
        row.cells = {}
        for i = 1, 4 do
            local fs = row:CreateFontString(nil, "OVERLAY", i == 1 and "NGMFontTextSmall" or "NGMFontDimSmall")
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(false)
            row.cells[i] = fs
        end
        row.buttons = {}
        for i = 1, 3 do
            local b = W.Button(row, "", 78, 20, "alt")
            b:SetPoint("RIGHT", row, "RIGHT", -(i - 1) * 82 - 4, 0)
            row.buttons[i] = b
        end
        row:SetScript("OnClick", function(self) if self.entry and self.entry.onClick then self.entry.onClick(self) end end)
        row:SetScript("OnEnter", function(self)
            local t = self.entry and self.entry.tip
            if not t then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if t.link then GameTooltip:SetHyperlink(t.link) else GameTooltip:AddLine(t.title or "") end
            for _, l in ipairs(t.lines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.entry = e
    row.Stripe:SetShown(e._stripe)
    local w = math.max(300, self.scrollBox:GetWidth())
    local btnW = #(e.buttons or {}) * 82 + 4
    local avail = w - btnW - 8
    local widths = e.widths or { 0.46, 0.2, 0.2, 0.14 }
    local x = 8
    for i, fs in ipairs(row.cells) do
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(avail * widths[i] - 6)
        fs:SetText(e.cols[i] or "")
        x = x + avail * widths[i]
    end
    for i, b in ipairs(row.buttons) do
        local def = e.buttons and e.buttons[i]
        if def then
            b:SetText(def[1])
            b:SetScript("OnClick", function() def[2]() end)
            b:Show()
        else
            b:Hide()
        end
    end
end

local function Rank(i)
    local n = GuildControlGetRankName and GuildControlGetRankName(i + 1)
    return (n and n ~= "") and n or ("Rank " .. i)
end

local function MyName() return ns.PlayerFullName() end
local function IsRequester(r) return r.requester == MyName() end

function BV:StockRows()
    local rows, byItem = {}, {}
    for _, s in ipairs(ns.Bank:Sources()) do
        for id, n in pairs(s.items) do
            local e = byItem[id]
            if not e then e = { id = id, total = 0, where = {} } byItem[id] = e rows[#rows + 1] = e end
            e.total = e.total + n
            e.where[#e.where + 1] = ("%s: %d"):format(s.label, n)
        end
    end
    local out = {}
    for _, e in ipairs(rows) do
        e.name = ItemName(e.id)
        local plain = e.name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
        if not self.text or self.text == "" or plain:find(self.text, 1, true) then
            local id = e.id
            out[#out + 1] = {
                sort = plain, cols = { e.name, tostring(e.total), #e.where .. (#e.where == 1 and " source" or " sources") },
                widths = { 0.55, 0.15, 0.3, 0 },
                tip = { link = "item:" .. id, lines = e.where },
                buttons = ns.DB:HasPerm("bankrequest") and { { "Request", function() BV:AskRequest(id) end } } or nil,
            }
        end
    end
    table.sort(out, function(a, b) return a.sort < b.sort end)
    return out
end

function BV:AskRequest(id)
    W.Prompt(("How many of %s? You can add a note after the number."):format(ItemName(id)), "1", function(v)
        local n, note = tostring(v):match("^%s*(%d+)%s*(.*)$")
        local ok, why = ns.Bank:Request(id, n, note)
        if not ok then ns:Print(why or "Could not request that.") end
        BV:Refresh()
    end, 120)
end

local STAGE = { r = "Requested", a = "Approved, not sent", s = "Sent", d = "Declined", c = "Cancelled" }

function BV:RequestRows(list, isLog)
    local out = {}
    local officer = ns.DB:HasPerm("bankapprove")
    for _, r in ipairs(list) do
        local id = r.id
        local plain = (ItemName(r.item) .. " " .. r.requester):lower()
        if not self.text or self.text == "" or plain:find(self.text, 1, true) then
            local who = Short(r.requester) .. (BV:Over(r) and "  (over limit)" or "")
            local e = {
                cols = { ("%dx %s"):format(r.count, ItemName(r.item)), who, STAGE[r.stage], isLog and (Short(r.sender ~= "" and r.sender or r.approver)) or Ago(r.t) },
                tip = { link = "item:" .. r.item, lines = { r.note ~= "" and ("Note: " .. r.note) or nil,
                    r.approver ~= "" and ("Approved by " .. Short(r.approver)) or nil,
                    r.sender ~= "" and ("Sent by " .. Short(r.sender)) or nil } },
                widths = { 0.4, 0.22, 0.2, 0.18 },
                buttons = {},
            }
            if not isLog then
                if officer then
                    if r.stage == "r" then e.buttons[#e.buttons + 1] = { "Approve", function() ns.Bank:Approve(id) end } end
                    e.buttons[#e.buttons + 1] = { "Sent", function() ns.Bank:Send(id) end }
                    e.buttons[#e.buttons + 1] = { "Decline", function() ns.Bank:Decline(id) end }
                elseif IsRequester(r) then
                    e.buttons[#e.buttons + 1] = { "Cancel", function() ns.Bank:Cancel(id) end }
                end
            end
            out[#out + 1] = e
        end
    end
    return out
end

function BV:Over(r) return ns.IsOfficer() and ns.Bank:OverLimit(r) end

function BV:NeedRows()
    local out = {}
    local officer = ns.DB:HasPerm("bankneeds")
    for _, n in ipairs(ns.Bank:Needs()) do
        local id = n.id
        out[#out + 1] = {
            cols = { ItemName(n.item), ("have %d of %d"):format(n.have, n.wanted), n.note },
            widths = { 0.45, 0.25, 0.3, 0 },
            tip = { link = "item:" .. n.item },
            buttons = officer and { { "Remove", function() ns.Bank:RemoveNeed(id) end } } or nil,
        }
    end
    return out
end

function BV:SettingRows()
    local B = ns.Bank
    local out = {}
    out[#out + 1] = { cols = { "Guild bank", B:On() and "On" or "Off", "Turns the whole bank on or off" }, widths = { 0.3, 0.2, 0.5, 0 },
        buttons = { { B:On() and "Turn off" or "Turn on", function() B:SetOn(not B:On()) BV:Refresh() end } } }
    out[#out + 1] = { cols = { "|cffffd100Bank characters|r", "Owner", "Reads (b bags, k bank, m mail, g own guild's bank)" }, widths = { 0.3, 0.2, 0.5, 0 } }
    for _, m in ipairs(B:Mules()) do
        local c = B:Consent(m.name)
        out[#out + 1] = { cols = { Short(m.name), Short(m.owner), m.reads .. (c == "1" and "" or c == "0" and "   (owner said no)" or "   (owner not asked yet)") }, widths = { 0.3, 0.2, 0.5, 0 },
            buttons = { { "Reads", function() BV:AskReads(m) end }, { "Remove", function() BV:RemoveMule(m) end } } }
    end
    out[#out + 1] = { cols = { "|cffffd100Open requests allowed at once|r", "", "Per rank; blank means no limit" }, widths = { 0.3, 0.2, 0.5, 0 } }
    for i = 1, (GuildControlGetNumRanks and GuildControlGetNumRanks() or 0) do
        local rank = i - 1
        local lim = B:Limit(rank)
        out[#out + 1] = { cols = { Rank(rank), lim and tostring(lim) or "No limit", "" }, widths = { 0.3, 0.2, 0.5, 0 },
            buttons = { { "Change", function() BV:AskLimit(rank) end } } }
    end
    return out
end

function BV:AskLimit(rank)
    W.Prompt(("Open requests at once for %s (blank for no limit):"):format(Rank(rank)), tostring(ns.Bank:Limit(rank) or ""), function(v)
        ns.Bank:SetLimit(rank, tonumber(v))
        BV:Refresh()
    end, 4)
end

function BV:AskReads(m)
    W.Prompt("What it reads: any of b (bags), k (bank), m (mail), g (its guild's bank):", m.reads, function(v)
        local reads = tostring(v):lower():gsub("[^bkmg]", "")
        local list = ns.Bank:Mules()
        for _, x in ipairs(list) do if x.name == m.name then x.reads = reads end end
        ns.Bank:SetMules(list)
        BV:Refresh()
    end, 4)
end

function BV:RemoveMule(m)
    W.Confirm(("Remove %s from the guild bank?"):format(Short(m.name)), function()
        local keep = {}
        for _, x in ipairs(ns.Bank:Mules()) do if x.name ~= m.name then keep[#keep + 1] = x end end
        ns.Bank:SetMules(keep)
        BV:Refresh()
    end)
end

function BV:AddMule()
    W.Prompt("Bank character (name, or Name-Realm):", "", function(name)
        name = ns.NormalizeName(ns.Trim(tostring(name)))
        if not name then return end
        W.Prompt("Whose character is it? Their main or any character of theirs in this guild:", MyName(), function(owner)
            owner = ns.NormalizeName(ns.Trim(tostring(owner))) or MyName()
            local list = ns.Bank:Mules()
            list[#list + 1] = { name = name, owner = owner, reads = "bkm" }
            ns.Bank:SetMules(list)
            BV:Refresh()
        end, 40)
    end, 40)
end

function BV:AskNeed()
    W.Prompt("Item (shift-click it into this box, or type its number):", "", function(text)
        local id = ParseItem(text)
        if not id then ns:Print("Could not read an item from that.") return end
        W.Prompt(("How many of %s does the guild need?"):format(ItemName(id)), "20", function(v)
            local ok, why = ns.Bank:PostNeed(id, v, "")
            if not ok then ns:Print(why) end
            BV:Refresh()
        end, 8)
    end, 120)
end

function BV:Refresh()
    if not self.page or not self.page:IsVisible() then return end
    local B = ns.Bank
    local mayManage = B:MayManage()
    if self.view == "settings" and not mayManage then self.view = "stock" end
    for key, b in pairs(self.viewButtons) do
        if key == "settings" then b:SetShown(mayManage) end
        b:SetEnabled(key ~= self.view)
    end

    local rows, hint, action = {}, "", nil
    local built, err = pcall(function() rows, hint, action = self:BuildRows(B, mayManage) end)
    if not built then
        rows, hint, action = {}, "Something went wrong showing this: " .. tostring(err), nil
        ns:Print("Guild Bank view error: " .. tostring(err))
    end
    self:Show(rows, hint, action)
end

function BV:BuildRows(B, mayManage)
    local rows, hint, action = {}, "", nil
    if not B:On() and self.view ~= "settings" then
        hint = mayManage and "The guild bank is off. Turn it on in Settings." or "The Guild Master has not turned the guild bank on yet."
    elseif self.view == "stock" then
        rows = self:StockRows()
        local gold = B:Gold()
        self.info:SetText(gold and ("Bank gold: " .. GetCoinTextureString(gold)) or "")
        hint = #rows == 0 and "No stock yet. Open the guild bank, or log in a bank character (its owner must agree first)." or ""
    elseif self.view == "requests" then
        rows = self:RequestRows(B:Open())
        hint = #rows == 0 and "No open requests." or ""
    elseif self.view == "log" then
        rows = self:RequestRows(B:Log(), true)
        self.info:SetText(("Keeping %d days  (Options)"):format(ns.DB:Settings().bankLogDays or 30))
        hint = #rows == 0 and "Nothing finished yet." or ""
    elseif self.view == "needs" then
        rows = self:NeedRows()
        if ns.DB:HasPerm("bankneeds") then action = { "Post a need", function() BV:AskNeed() end } end
        hint = #rows == 0 and "The guild has not asked for anything." or ""
    elseif self.view == "settings" then
        rows = self:SettingRows()
        action = { "Add bank character", function() BV:AddMule() end }
    end
    return rows, hint, action
end

function BV:Show(rows, hint, action)
    if self.view ~= "stock" and self.view ~= "log" then self.info:SetText("") end
    if action then
        self.action:SetText(action[1])
        self.action:SetScript("OnClick", function() action[2]() end)
        self.action:Show()
    else
        self.action:Hide()
    end
    self.searchBox:SetShown(self.view ~= "settings")
    for i, e in ipairs(rows) do e._stripe = (i % 2 == 0) end
    local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
    self.scrollBox:SetDataProvider(CreateDataProvider(rows), retain)
    self.empty:SetText(hint)
end

