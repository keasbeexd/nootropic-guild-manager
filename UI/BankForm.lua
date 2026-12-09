--[[
    Nootropic Guild Manager - Guild Bank forms (3.6)
    One small window, three jobs:
      request   an item, how many, a note              (Request button / Requests view)
      need      what the guild needs, how many, a note (officers, Needs view)
      mule      a bank character: name, owner, what it reads (Guild Master, Settings view)
    ns.BankForm:Open("request", { item = 19019 })   ns.BankForm:Open("mule", { mule = entry })
]]
local _, ns = ...
local W = ns.Widgets
local F = {}
ns.BankForm = F

local READS = {
    { key = "b", label = "Bags" },
    { key = "k", label = "Bank" },
    { key = "m", label = "Mailbox" },
    { key = "g", label = "Its own guild's bank" },
}

-- An item typed, pasted, or shift-clicked: a link, a number, or a name the game knows
local function ParseItem(text)
    text = ns.Trim(text or "")
    local id = tonumber(text:match("item:(%d+)")) or tonumber(text:match("^(%d+)$"))
    if id then return id end
    if text ~= "" then
        local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        if fn then
            local ok, found = pcall(fn, text)
            if ok and tonumber(found) then return tonumber(found) end
        end
    end
    return nil
end

local function Field(parent, label, width, y)
    local fs = parent:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    fs:SetPoint("TOPLEFT", 20, y - 5)
    fs:SetWidth(84)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 22)
    box:SetPoint("TOPLEFT", 112, y)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function(eb) eb:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(eb) eb:ClearFocus() end)
    return box, fs
end

function F:Build()
    local f = CreateFrame("Frame", "NootropicGMBankForm", UIParent, "BasicFrameTemplateWithInset")
    ns.Theme:Skin(f)
    W.CombatSafeClose(f)
    f:SetSize(430, 300)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "NootropicGMBankForm")
    ns.Gamepad:Register(f, "popup")
    self.frame = f

    -- item: icon, box, and what the game calls it
    self.icon = f:CreateTexture(nil, "ARTWORK")
    self.icon:SetSize(34, 34)
    self.icon:SetPoint("TOPLEFT", 20, -38)
    self.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    self.item, self.itemLabel = Field(f, "Item", 270, -38)
    self.item:ClearAllPoints()
    self.item:SetPoint("TOPLEFT", 66, -36)
    self.itemLabel:Hide()
    self.item:SetScript("OnTextChanged", function() F:ItemChanged() end)
    self.itemName = f:CreateFontString(nil, "OVERLAY", "NGMFontText")
    self.itemName:SetPoint("TOPLEFT", 66, -62)
    self.itemName:SetPoint("RIGHT", -20, 0)
    self.itemName:SetJustifyH("LEFT")
    self.itemName:SetWordWrap(false)
    self.itemHint = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.itemHint:SetPoint("LEFT", self.item, "RIGHT", 8, 0)
    self.itemHint:SetText("shift-click, ID or name")

    -- how many
    self.count, self.countLabel = Field(f, "How many", 60, -100)
    self.count:SetNumeric(true)
    self.count:SetMaxLetters(6)
    self.minus = W.Button(f, "-", 28, 22)
    self.minus:SetPoint("LEFT", self.count, "RIGHT", 8, 0)
    self.minus:SetScript("OnClick", function() F:Step(-1) end)
    self.plus = W.Button(f, "+", 28, 22)
    self.plus:SetPoint("LEFT", self.minus, "RIGHT", 4, 0)
    self.plus:SetScript("OnClick", function() F:Step(1) end)
    self.have = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.have:SetPoint("LEFT", self.plus, "RIGHT", 10, 0)

    -- a note
    self.note, self.noteLabel = Field(f, "Note", 290, -134)
    self.note:SetMaxLetters(100)

    -- mule: name, owner, reads
    self.mule, self.muleLabel = Field(f, "Character", 220, -38)
    self.owner, self.ownerLabel = Field(f, "Owner", 220, -72)
    -- guild members come from the same picker as Main/Alt (a bank character outside the guild is typed)
    self.pickMule = W.Button(f, "Pick", 60, 22, "alt")
    self.pickMule:SetPoint("LEFT", self.mule, "RIGHT", 8, 0)
    self.pickMule:SetScript("OnClick", function()
        ns.MemberPicker:Open({ title = "Bank character", onPick = function(full) F.mule:SetText(full) F.frame:Show() end })
    end)
    self.pickOwner = W.Button(f, "Pick", 60, 22, "alt")
    self.pickOwner:SetPoint("LEFT", self.owner, "RIGHT", 8, 0)
    self.pickOwner:SetScript("OnClick", function()
        ns.MemberPicker:Open({ title = "Owner of the bank character", onPick = function(full) F.owner:SetText(full) F.frame:Show() end })
    end)
    self.readLabel = f:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    self.readLabel:SetPoint("TOPLEFT", 20, -110)
    self.readLabel:SetText("It reads")
    self.reads = {}
    for i, r in ipairs(READS) do
        local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        c:SetSize(24, 24)
        c:SetPoint("TOPLEFT", 108, -106 - (i - 1) * 26)
        local label = c.Text or c.text
        if type(label) ~= "table" then
            label = c:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
            label:SetPoint("LEFT", c, "RIGHT", 2, 1)
        end
        label:SetFontObject("NGMFontTextSmall")
        label:SetText(r.label)
        c.key = r.key
        self.reads[i] = c
    end
    self.readNote = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.readNote:SetPoint("TOPLEFT", 20, -214)
    self.readNote:SetPoint("RIGHT", -20, 0)
    self.readNote:SetJustifyH("LEFT")
    self.readNote:SetText("Its own guild's bank is another guild's stock showing here. Items from it need its withdraw rights first.")

    self.result = f:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    self.result:SetPoint("BOTTOMLEFT", 20, 46)
    self.result:SetPoint("RIGHT", -20, 0)
    self.result:SetJustifyH("LEFT")

    self.save = W.Button(f, "Save", 130, 24)
    self.save:SetPoint("BOTTOMRIGHT", -16, 14)
    self.save:SetScript("OnClick", function() F:Save() end)
    self.cancel = W.Button(f, "Cancel", 100, 24, "alt")
    self.cancel:SetPoint("RIGHT", self.save, "LEFT", -8, 0)
    self.cancel:SetScript("OnClick", function() f:Hide() end)
end

function F:Step(d)
    local n = tonumber(self.count:GetText()) or 1
    n = math.max(1, math.min(99999, n + d))
    self.count:SetText(tostring(n))
end

function F:ItemChanged()
    local id = ParseItem(self.item:GetText())
    self.itemID = id
    if not id then
        self.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        self.itemName:SetText(self.item:GetText() == "" and "" or "|cff9d9d9dNo item found yet|r")
        self.have:SetText("")
        return
    end
    local name = ns.ItemName(id)
    self.itemName:SetText(name)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    if self.mode == "request" or self.mode == "need" then
        self.have:SetText(("The guild has %d"):format(ns.Bank:Totals()[id] or 0))
    end
end

local TITLES = { request = "Request an item", need = "Post a guild need", mule = "Bank character" }

function F:Open(mode, data)
    if not self.frame then self:Build() end
    data = data or {}
    self.mode, self.data = mode, data
    local item = mode ~= "mule"
    for _, w in ipairs({ self.icon, self.item, self.itemName, self.itemHint, self.count, self.countLabel, self.minus, self.plus, self.have, self.note, self.noteLabel }) do w:SetShown(item) end
    for _, w in ipairs({ self.mule, self.muleLabel, self.owner, self.ownerLabel, self.readLabel, self.readNote, self.pickMule, self.pickOwner }) do w:SetShown(not item) end
    for _, c in ipairs(self.reads) do c:SetShown(not item) end
    W.SetTitle(self.frame, TITLES[mode])
    self.result:SetText("")
    if item then
        self.frame:SetHeight(250)
        self.item:SetText(data.item and tostring(data.item) or "")
        self.count:SetText(tostring(data.count or 1))
        self.note:SetText("")
        self.save:SetText(mode == "request" and "Send request" or "Post need")
        self:ItemChanged()
        if mode == "request" then
            local ok, limit = ns.Bank:WithinLimit()
            if limit then self.result:SetText(("|cff9d9d9dYou have %d of %d open requests.|r"):format(ns.Bank:OpenCount(ns.PlayerFullName()), limit)) end
        end
    else
        self.frame:SetHeight(300)
        local m = data.mule
        self.mule:SetText(m and m.name or "")
        self.mule:SetEnabled(not m)
        self.pickMule:SetEnabled(not m)
        self.owner:SetText(m and m.owner or ns.PlayerFullName())
        local reads = m and m.reads or "bkm"
        for _, c in ipairs(self.reads) do c:SetChecked(reads:find(c.key, 1, true) ~= nil) end
        self.save:SetText("Save")
    end
    self.frame:Show()
    self.frame:Raise()
end

local function Fail(self, why) self.result:SetText("|cffff5050" .. tostring(why) .. "|r") end

function F:Save()
    local mode = self.mode
    if mode == "mule" then
        local name = ns.NormalizeName(ns.Trim(self.mule:GetText()))
        local owner = ns.NormalizeName(ns.Trim(self.owner:GetText())) or ns.PlayerFullName()
        if not name then return Fail(self, "Type the bank character's name.") end
        local reads = ""
        for _, r in ipairs(READS) do
            for _, c in ipairs(self.reads) do if c.key == r.key and c:GetChecked() then reads = reads .. r.key end end
        end
        local list, found = ns.Bank:Mules(), false
        for _, m in ipairs(list) do if m.name == name then m.owner, m.reads, found = owner, reads, true end end
        if not found then list[#list + 1] = { name = name, owner = owner, reads = reads } end
        local ok, why = ns.Bank:SetMules(list)
        if not ok then return Fail(self, why or "Could not save.") end
    else
        local id = self.itemID
        if not id then return Fail(self, "Pick an item first.") end
        local count = tonumber(self.count:GetText())
        if not count or count < 1 then return Fail(self, "Pick how many.") end
        local ok, why
        if mode == "request" then ok, why = ns.Bank:Request(id, count, self.note:GetText())
        else ok, why = ns.Bank:PostNeed(id, count, self.note:GetText()) end
        if not ok then return Fail(self, why or "Could not save.") end
    end
    self.frame:Hide()
    if ns.BankView then ns.BankView:Refresh() end
end
