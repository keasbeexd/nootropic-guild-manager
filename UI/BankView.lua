--[[
    Nootropic Guild Manager - Guild Bank tab (3.6, docs/RELEASE-3.6.md)
    One list of cards, as the Upcoming Events tab's, with four views: Stock
    (one grid of every item from every source, hover for where it is held, right click to Request;
    the Filter narrows it to the guild bank or some bank characters), Requests (open ones: approve, decline, send,
    cancel; finished ones are in the Audit), Needs (what the guild asks for) and
    Settings (Guild Master only: on/off, bank characters, limits per rank).
    Requests, needs and bank characters are made in UI/BankForm.lua; the
    logic is in Services/Bank.lua.
]]
local _, ns = ...
local W = ns.Widgets
local BV = {}
ns.BankView = BV

local CARD_H, HEADER_H = 66, 30
local CELL, GAP = 40, 4 -- the stock grid: an item's icon and the space between
local VIEWS = {
    { key = "stock", label = "Stock" },
    { key = "requests", label = "Requests" },
    { key = "needs", label = "Needs" },
    { key = "settings", label = "Settings" },
}
BV.view = "stock"

local GRAY, GREEN, RED, BLUE = "|cff9d9d9d", "|cff20ff20", "|cffff5050", "|cff71d5ff"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function ItemName(id) return (ns.ItemName(id)) end
local function ItemIcon(id)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    return icon or QUESTION
end
local function Ago(t) return ns.FormatDate and ns.FormatDate(t) or tostring(t) end
local function Short(n) return n and ns.ShortName(n) or "" end
local function Plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()) end

local READ_WORD = { b = "bags", k = "bank", m = "mailbox", g = "its own guild's bank" }
local function ReadWords(reads)
    local out = {}
    for _, k in ipairs({ "b", "k", "m", "g" }) do if (reads or ""):find(k, 1, true) then out[#out + 1] = READ_WORD[k] end end
    return #out > 0 and table.concat(out, ", ") or "nothing"
end

local STAGE = {
    r = { "Requested", "|cffffd100" }, a = { "Approved, not sent", BLUE },
    s = { "Sent", GREEN }, d = { "Declined", RED }, c = { "Cancelled", GRAY },
}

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

    -- Filter (Stock): where the items are held, like Find's Filter
    local filter = W.Button(page, "Filter", 90, 22)
    filter:SetPoint("LEFT", search, "RIGHT", 8, 0)
    filter:SetScript("OnClick", function(b) BV:FilterMenu(b) end)
    W.Tooltip(filter, "Filter", "Show only what the guild bank or some bank characters hold, or one owner's bank characters.")
    self.filterBtn = filter
    local sum = CreateFrame("Button", nil, page)
    sum:SetPoint("LEFT", filter, "RIGHT", 10, 0)
    sum:SetPoint("RIGHT", self.info, "LEFT", -10, 0)
    sum:SetHeight(20)
    sum.Text = sum:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    sum.Text:SetAllPoints()
    sum.Text:SetJustifyH("LEFT")
    sum.Text:SetWordWrap(false)
    sum:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Where the stock comes from")
        for _, line in ipairs(BV.sourceLines or {}) do GameTooltip:AddLine(line, 1, 1, 1) end
        GameTooltip:Show()
    end)
    sum:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.summary = sum

    local scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", search, "BOTTOMLEFT", -4, -6)
    scrollBox:SetPoint("BOTTOMRIGHT", frame.Inset, "BOTTOMRIGHT", -20, 4)
    local scrollBar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
    local view = CreateScrollBoxListLinearView()
    if view.SetElementExtentCalculator then
        view:SetElementExtentCalculator(function(_, e) return e.header and HEADER_H or e.cells and (CELL + GAP) or CARD_H end)
    else
        view:SetElementExtent(CARD_H)
    end
    view:SetElementInitializer("Button", function(row, e) BV:InitRow(row, e) end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)
    self.scrollBox = scrollBox

    self.empty = page:CreateFontString(nil, "OVERLAY", "NGMFontDim")
    self.empty:SetPoint("CENTER", scrollBox, "CENTER", 0, 20)
    self.empty:SetWidth(460)

    page:SetScript("OnShow", function() BV:Refresh() end)
    -- the grid's lines depend on the width: lay it out again when the window is resized
    scrollBox:HookScript("OnSizeChanged", function(_, w)
        if BV.lastWidth and math.abs(w - BV.lastWidth) < CELL / 2 then return end
        if page:IsVisible() then ns.Debounce("bankresize", 0.15, function() BV:Refresh() end) end
    end)
    local function again() if page:IsVisible() then ns.Debounce("bankview", 0.2, function() BV:Refresh() end) end end
    ns:On("BANK_CHANGED", again)
    ns:On("BANK_SCANNED", again)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ev:SetScript("OnEvent", again)
    -- names that arrive late also fix the Audit's lines
    -- (this event is frequent: only lines already worded need another go)
    ev:HookScript("OnEvent", function()
        if not ns.Sync.auditCache then return end
        ns.Debounce("bankauditnames", 1, function()
            local stale
            for _, e in ipairs(ns.Sync.auditCache or {}) do
                if e.typ == "BR" and e.desc then e.desc, stale = nil, true end
            end
            if stale then ns:Fire("AUDIT_CHANGED") end
        end)
    end)
end

function BV:SetView(key)
    self.view = key
    self:Refresh()
end

------------------------------------------------------------------------
-- A card: icon, title and a status on the right, a note under the title,
-- a small line under that, buttons bottom right.
-- Row data: { icon, title, right, sub, meta, buttons = { {label, fn} }, tip = { link, lines }, header }
------------------------------------------------------------------------
function BV:InitRow(row, e)
    if not row.built then
        row.built = true
        row.Header = row:CreateFontString(nil, "OVERLAY", "NGMFontLabel")
        row.Header:SetPoint("BOTTOMLEFT", 4, 4)
        local card = CreateFrame("Frame", nil, row)
        card:SetPoint("TOPLEFT", 0, -2)
        card:SetPoint("BOTTOMRIGHT", 0, 2)
        ns.Theme:Box(card)
        row.card = card
        card.Icon = card:CreateTexture(nil, "ARTWORK")
        card.Icon:SetSize(38, 38)
        card.Icon:SetPoint("LEFT", 10, 0)
        card.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.Title = card:CreateFontString(nil, "OVERLAY", "NGMFontText")
        card.Title:SetJustifyH("LEFT")
        card.Title:SetWordWrap(false)
        card.Right = card:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
        card.Right:SetPoint("TOPRIGHT", -12, -9)
        card.Right:SetJustifyH("RIGHT")
        card.Sub = card:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
        card.Sub:SetJustifyH("LEFT")
        card.Sub:SetWordWrap(false)
        card.Meta = card:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
        card.Meta:SetJustifyH("LEFT")
        card.Meta:SetWordWrap(false)
        card.buttons = {}
        for i = 1, 3 do
            local b = W.Button(card, "", 78, 22)
            b:SetPoint("BOTTOMRIGHT", -10 - (i - 1) * 82, 8)
            card.buttons[i] = b
        end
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
    local card = row.card
    self:InitCells(row, e)
    row.Header:SetShown(e.header ~= nil)
    card:SetShown(e.header == nil and not e.cells)
    if e.cells then return end
    if e.header then row.Header:SetText(ns.Theme.Upper and ns.Theme.Upper(e.header) or e.header) return end

    local hasIcon = e.icon ~= nil
    card.Icon:SetShown(hasIcon)
    if hasIcon then card.Icon:SetTexture(e.icon) end
    local left = hasIcon and 58 or 14
    local nb = #(e.buttons or {})
    card.Title:ClearAllPoints()
    card.Title:SetPoint("TOPLEFT", left, -9)
    card.Title:SetPoint("RIGHT", card.Right, "LEFT", -10, 0)
    card.Title:SetText(e.title or "")
    card.Right:SetText(e.right or "")
    card.Sub:ClearAllPoints()
    card.Sub:SetPoint("TOPLEFT", left, -28)
    card.Sub:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    card.Sub:SetText(e.sub or "")
    card.Meta:ClearAllPoints()
    card.Meta:SetPoint("BOTTOMLEFT", left, 11)
    card.Meta:SetPoint("RIGHT", card, "RIGHT", -(nb * 82 + 18), 0)
    card.Meta:SetText(e.meta or "")
    for i, b in ipairs(card.buttons) do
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

-- The Stock view is a grid, like the game's guild bank: one row of the list
-- holds a line of item cells. Hover for the item and where it is held; right
-- click for the menu (Request).
function BV:Cell(row, i)
    local c = row.cells[i]
    if c then return c end
    c = CreateFrame("Button", nil, row)
    c:SetSize(CELL, CELL)
    c:SetPoint("TOPLEFT", (i - 1) * (CELL + GAP), -2)
    c:RegisterForClicks("AnyUp")
    c.Edge = c:CreateTexture(nil, "BACKGROUND")
    c.Edge:SetPoint("TOPLEFT", -1, 1)
    c.Edge:SetPoint("BOTTOMRIGHT", 1, -1)
    c.Icon = c:CreateTexture(nil, "ARTWORK")
    c.Icon:SetAllPoints()
    c.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.Count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    c.Count:SetPoint("BOTTOMRIGHT", -2, 2)
    c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    c:SetScript("OnEnter", function(self)
        local d = self.data
        if not d then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. d.id)
        GameTooltip:AddLine(" ")
        local shown = 0
        for _, h in ipairs(d.holders) do
            shown = shown + 1
            if shown > 8 then GameTooltip:AddLine(("and %d more"):format(#d.holders - 8), 0.6, 0.6, 0.6) break end
            local line = ("%s: %d"):format(BV:HolderName(h), h.n)
            if h.kind == "mule-guild" then line = line .. " (withdraw first)" end
            if h.t and h.t > 0 then line = line .. "  " .. GRAY .. Ago(h.t) .. "|r" end
            if h.mine then GameTooltip:AddLine(GREEN .. line .. "|r") else GameTooltip:AddLine(line, 1, 1, 1) end
        end
        if BV.canAsk then GameTooltip:AddLine("Right click to request", 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c:SetScript("OnClick", function(self, button)
        local d = self.data
        if button ~= "RightButton" or not d then return end
        local items = { { text = d.name, isTitle = true } }
        if BV.canAsk then
            items[#items + 1] = { text = "Request", func = function() ns.BankForm:Open("request", { item = d.id }) end }
        else
            items[#items + 1] = { text = "You can't request items", func = function() end }
        end
        W.ShowMenu(self, items)
    end)
    row.cells[i] = c
    return c
end

function BV:InitCells(row, e)
    row.cells = row.cells or {}
    local list = e.cells or {}
    for i, d in ipairs(list) do
        local c = self:Cell(row, i)
        c.data = d
        c.Icon:SetTexture(d.icon)
        c.Count:SetText(d.total > 1 and (d.total > 9999 and "*" or d.total) or "")
        local col = d.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality]
        if col and d.quality > 1 then c.Edge:SetColorTexture(col.r, col.g, col.b, 1) else c.Edge:SetColorTexture(0.25, 0.25, 0.25, 1) end
        c:Show()
    end
    for i = #list + 1, #row.cells do row.cells[i]:Hide() end
end

local function Rank(i)
    local n = GuildControlGetRankName and GuildControlGetRankName(i + 1)
    return (n and n ~= "") and n or ("Rank " .. i)
end
local function MyName() return ns.PlayerFullName() end

-- A holder's name for a line: a bank character shows its owner ("Mule (Jim's)")
function BV:HolderName(h)
    if h.kind == "mule" or h.kind == "mule-guild" then
        local owner = h.owner and Short(h.owner) or ""
        local name = h.kind == "mule" and Short(h.label) or Short(h.label:gsub(" %(.*$", ""))
        return owner ~= "" and ("%s (%s's)"):format(name, owner) or name
    end
    return h.label
end

local SORTS = { { "name", "Name" }, { "quality", "Quality" }, { "type", "Type" } }

function BV:Filter()
    local s = ns.DB:Settings()
    s.bankFilter = s.bankFilter or {}
    return s.bankFilter
end

function BV:FilterActive()
    local f = self:Filter()
    return (f.sources and next(f.sources) ~= nil) or (f.owner and f.owner ~= "") or f.noOther or false
end

function BV:FilterMenu(owner)
    local f = self:Filter()
    local B = ns.Bank
    local function change(fn) return function() fn() BV:Refresh() end end
    local items = { { text = "Held by", isTitle = true } }
    f.sources = f.sources or {}
    -- Everything is on by default: no choice made (an empty set) shows every box ticked. Unticking
    -- one keeps the rest; ticking them all again goes back to no choice.
    local all = {}
    local function on(key) return next(f.sources) == nil or f.sources[key] == true end
    local function check(key, text)
        all[#all + 1] = key
        items[#items + 1] = { text = text, checked = function() return on(key) end,
            func = change(function()
                if next(f.sources) == nil then for _, k in ipairs(all) do f.sources[k] = true end end
                f.sources[key] = (not f.sources[key]) or nil
                local full = true
                for _, k in ipairs(all) do if not f.sources[k] then full = false end end
                if full then f.sources = {} end
            end) }
    end
    check("guild", "Guild bank")
    local seen = {}
    for _, s2 in ipairs(B:Sources()) do
        if s2.kind == "other-guild" and not seen[s2.fkey] then seen[s2.fkey] = true check(s2.fkey, s2.label) end
    end
    for _, m in ipairs(B:Mules()) do
        if B:Consent(m.name) == "1" then check(m.name, ("%s (%s's)"):format(Short(m.name), Short(m.owner))) end
    end
    local owners = B:Owners()
    if #owners > 1 then
        local sub = { { text = "Anyone", checked = function() return not f.owner or f.owner == "" end, radio = true, func = change(function() f.owner = nil end) } }
        for _, o in ipairs(owners) do
            sub[#sub + 1] = { text = Short(o), checked = function() return f.owner == o end, radio = true, func = change(function() f.owner = o end) }
        end
        items[#items + 1] = { divider = true }
        items[#items + 1] = { text = "Owner", submenu = sub }
    end
    items[#items + 1] = { text = "Other guilds' banks", checked = function() return not f.noOther end, func = change(function() f.noOther = (not f.noOther) or nil end) }
    local sort = {}
    for _, sd in ipairs(SORTS) do
        sort[#sort + 1] = { text = sd[2], checked = function() return (f.sort or "name") == sd[1] end, radio = true, func = change(function() f.sort = sd[1] end) }
    end
    items[#items + 1] = { text = "Sort", submenu = sort }
    items[#items + 1] = { divider = true }
    items[#items + 1] = { text = "Clear the filter", func = change(function() f.sources, f.owner, f.noOther = {}, nil, nil end) }
    W.ShowMenu(owner, items)
end

function BV:StockRows()
    local f = self:Filter()
    local filter = self:FilterActive() and f or nil
    local byItem, list = {}, {}
    local sources = ns.Bank:Sources(filter)
    local oldest
    self.sourceLines = {}
    for _, s in ipairs(sources) do
        s.mine = ns.Bank:IsMine(s)
        oldest = (not oldest or s.t < oldest) and s.t or oldest
        local who = s.owner and (" (" .. Short(s.owner) .. "'s)") or ""
        self.sourceLines[#self.sourceLines + 1] = ("%s%s, scanned %s"):format(s.label, s.kind == "mule" and who or "", Ago(s.t))
        for id, n in pairs(s.items) do
            local e = byItem[id]
            if not e then e = { id = id, total = 0, holders = {} } byItem[id] = e list[#list + 1] = e end
            e.total = e.total + n
            e.holders[#e.holders + 1] = { label = s.label, kind = s.kind, n = n, t = s.t, owner = s.owner, mine = s.mine }
        end
    end
    local line = ("%d source%s"):format(#sources, #sources == 1 and "" or "s")
    if oldest then line = line .. ", oldest scan " .. Ago(oldest) end
    if filter then line = (BLUE .. "Filtered|r  ") .. line end
    self.summaryText = line
    local canAsk = ns.DB:HasPerm("bankrequest")
    local out = {}
    for _, e in ipairs(list) do
        local name = ItemName(e.id)
        local plain = Plain(name)
        if not self.text or self.text == "" or plain:find(self.text, 1, true) then
            local id = e.id
            local quality, itemType
            if GetItemInfo then
                local _, _, q, _, _, kind = GetItemInfo(id)
                quality, itemType = q, kind
            end
            table.sort(e.holders, function(a, b)
                local ga, gb = a.kind == "guild" and 0 or 1, b.kind == "guild" and 0 or 1
                if ga ~= gb then return ga < gb end
                if a.t ~= b.t then return a.t > b.t end
                return a.label < b.label
            end)
            out[#out + 1] = { sort = plain, id = id, name = name, icon = ItemIcon(id), total = e.total,
                quality = quality, holders = e.holders, kind = itemType or "Other" }
        end
    end
    local mode = f.sort or "name"
    table.sort(out, function(a, b)
        if mode == "quality" and (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
        if mode == "type" and a.kind ~= b.kind then return a.kind < b.kind end
        return a.sort < b.sort
    end)
    self.canAsk = canAsk
    -- lines of cells that fit the width, as the game's bank lays them out
    local width = self.scrollBox and self.scrollBox:GetWidth() or 0
    self.lastWidth = width
    local stride = width > 0 and math.max(1, math.floor((width + GAP) / (CELL + GAP))) or 12
    local lines = {}
    local function lay(from, to)
        for i = from, to, stride do
            local line = { cells = {} }
            for k = i, math.min(i + stride - 1, to) do line.cells[#line.cells + 1] = out[k] end
            lines[#lines + 1] = line
        end
    end
    if mode == "type" then
        local i = 1
        while i <= #out do
            local j = i
            while j < #out and out[j + 1].kind == out[i].kind do j = j + 1 end
            lines[#lines + 1] = { header = out[i].kind }
            lay(i, j)
            i = j + 1
        end
    else
        lay(1, #out)
    end
    return lines, #out
end

function BV:RequestRows()
    local out = {}
    local officer = ns.DB:HasPerm("bankapprove")
    -- read once for all the requests, not again for each one
    local open, counts, sources = ns.Bank:Open(), {}, officer and ns.Bank:Sources() or nil
    for _, r in ipairs(open) do counts[r.requester] = (counts[r.requester] or 0) + 1 end
    for _, r in ipairs(open) do
        local id = r.id
        local name = ItemName(r.item)
        -- the whole guild's requests only for who can act on them; everyone else sees their own
        local seen = officer or r.requester == MyName() or (ns.DB.RootOf and ns.DB:RootOf(r.requester) == ns.DB:RootOf(MyName()))
        if seen and (not self.text or self.text == "" or (Plain(name) .. " " .. r.requester:lower() .. " " .. (r.note or ""):lower()):find(self.text, 1, true)) then
            local st = STAGE[r.stage]
            local meta = ("%s, %s"):format(Short(r.requester), Ago(r.t))
            if r.approver ~= "" and r.stage == "a" then meta = meta .. ", approved by " .. Short(r.approver) end
            if ns.IsOfficer() and ns.Bank:OverLimit(r, counts) then meta = meta .. "  " .. RED .. "over limit|r" end
            if officer then
                local held = {}
                for _, h in ipairs(ns.Bank:Holders(r.item, nil, sources)) do
                    if #held < 3 then held[#held + 1] = ("%s %d"):format(BV:HolderName(h), h.n) end
                end
                if #held > 0 then meta = meta .. "  " .. GRAY .. "Held by: " .. table.concat(held, ", ") .. "|r" end
            end
            local e = {
                icon = ItemIcon(r.item), title = ("%dx %s"):format(r.count, name),
                right = st[2] .. st[1] .. "|r",
                sub = r.note ~= "" and r.note or nil,
                meta = meta, tip = { link = "item:" .. r.item }, buttons = {},
            }
            if officer then
                if r.stage == "r" then e.buttons[#e.buttons + 1] = { "Approve", function() ns.Bank:Approve(id) end } end
                e.buttons[#e.buttons + 1] = { "Sent", function() ns.Bank:Send(id) end }
                e.buttons[#e.buttons + 1] = { "Decline", function() ns.Bank:Decline(id) end }
            elseif r.requester == MyName() then
                e.buttons[#e.buttons + 1] = { "Cancel", function() ns.Bank:Cancel(id) end }
            end
            out[#out + 1] = e
        end
    end
    return out
end

function BV:NeedRows()
    local out = {}
    local officer = ns.DB:HasPerm("bankneeds")
    local canAsk = ns.DB:HasPerm("bankrequest")
    for _, n in ipairs(ns.Bank:Needs()) do
        local id, item = n.id, n.item
        local name = ItemName(item)
        if not self.text or self.text == "" or Plain(name):find(self.text, 1, true) then
            local met = n.have >= n.wanted
            local e = {
                icon = ItemIcon(item), title = name,
                right = (met and GREEN or "|cffffd100") .. ("have %d of %d"):format(n.have, n.wanted) .. "|r",
                sub = n.note ~= "" and n.note or nil,
                meta = met and "The guild has enough" or ("The guild still needs %d"):format(n.wanted - n.have),
                tip = { link = "item:" .. item }, buttons = {},
            }
            if officer then e.buttons[#e.buttons + 1] = { "Remove", function() ns.Bank:RemoveNeed(id) end } end
            out[#out + 1] = e
        end
    end
    return out
end

function BV:SettingRows()
    local B = ns.Bank
    local out = {}
    out[#out + 1] = { header = "Guild bank" }
    out[#out + 1] = { title = "Guild bank", right = B:On() and (GREEN .. "On|r") or (GRAY .. "Off|r"),
        sub = "Turns the Stock, Requests and Needs tabs on or off for the guild.",
        buttons = { { B:On() and "Turn off" or "Turn on", function() B:SetOn(not B:On()) BV:Refresh() end } } }
    out[#out + 1] = { header = "Bank characters" }
    local mules = B:Mules()
    for _, m in ipairs(mules) do
        local c = B:Consent(m.name)
        local state = c == "1" and (GREEN .. "Shared by its owner|r") or c == "0" and (RED .. "Its owner said no|r") or (GRAY .. "Its owner has not answered yet|r")
        out[#out + 1] = {
            title = m.name, right = "Owner: " .. Short(m.owner), sub = "Reads: " .. ReadWords(m.reads), meta = state,
            buttons = { { "Edit", function() ns.BankForm:Open("mule", { mule = m }) end }, { "Remove", function() BV:RemoveMule(m) end } },
        }
    end
    if #mules == 0 then out[#out + 1] = { title = "No bank characters yet", sub = "Add one with the button above. Its owner is asked to share it." } end
    out[#out + 1] = { header = "Open requests per member, by rank" }
    for i = 1, (GuildControlGetNumRanks and GuildControlGetNumRanks() or 0) do
        local rank = i - 1
        local lim = B:Limit(rank)
        out[#out + 1] = { title = Rank(rank), right = lim and (lim .. " per member") or (GRAY .. "No limit|r"),
            sub = "Each " .. Rank(rank) .. " can have this many open requests at once.",
            buttons = { { "Change", function() BV:AskLimit(rank) end } } }
    end
    return out
end

function BV:AskLimit(rank)
    W.Prompt(("Open requests at once for each member of %s (blank for no limit):"):format(Rank(rank)), tostring(ns.Bank:Limit(rank) or ""), function(v)
        ns.Bank:SetLimit(rank, tonumber(v))
        BV:Refresh()
    end, 4)
end

function BV:RemoveMule(m)
    W.Confirm(("Remove %s from the guild bank? Everything it holds, and what it saw, is deleted for everyone."):format(Short(m.name)), function()
        local keep = {}
        for _, x in ipairs(ns.Bank:Mules()) do if x.name ~= m.name then keep[#keep + 1] = x end end
        ns.Bank:SetMules(keep)
        BV:Refresh()
    end)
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
        local count
        rows, count = self:StockRows()
        local gold = B:Gold()
        self.info:SetText(gold and ("Bank gold: " .. ns.CoinText(gold)) or "")
        hint = count == 0 and "No stock yet. Open the guild bank, or log in a bank character (its owner must agree first)." or ""
    elseif self.view == "requests" then
        rows = self:RequestRows()
        if ns.DB:HasPerm("bankrequest") then action = { "Request an item", function() ns.BankForm:Open("request") end } end
        hint = #rows == 0 and "No open requests." or ""
    elseif self.view == "needs" then
        rows = self:NeedRows()
        if ns.DB:HasPerm("bankneeds") then action = { "Post a need", function() ns.BankForm:Open("need") end } end
        hint = #rows == 0 and "The guild has not asked for anything." or ""
    elseif self.view == "settings" then
        rows = self:SettingRows()
        action = { "Add bank character", function() ns.BankForm:Open("mule") end }
    end
    return rows, hint, action
end

function BV:Show(rows, hint, action)
    if self.view ~= "stock" then self.info:SetText("") end
    if action then
        self.action:SetText(action[1])
        self.action:SetScript("OnClick", function() action[2]() end)
        self.action:Show()
    else
        self.action:Hide()
    end
    self.searchBox:SetShown(self.view ~= "settings")
    local stock = self.view == "stock"
    self.filterBtn:SetShown(stock)
    self.summary:SetShown(stock)
    self.summary.Text:SetText(stock and (self.summaryText or "") or "")
    self.filterBtn:SetText(stock and self:FilterActive() and "Filter *" or "Filter")
    local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
    self.scrollBox:SetDataProvider(CreateDataProvider(rows), retain)
    self.empty:SetText(hint)
end
