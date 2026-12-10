--[[
    Nootropic Guild Manager - My bank characters (3.6, docs/RELEASE-3.6.md)
    The guild's bank characters that are yours: whether their stock is shared
    with the guild. Laid out and opened like Get Connected (UI/ConnectGuide.lua):
    a step for each bank character with where it stands, opening by itself a
    little after every login and /reload while one is unanswered. It needs an
    answer, so there is no Don't Show Again: Not Now closes it until the next
    login or /reload, and a bank character the Guild Master lists later asks
    once more. Options and /ngm mules open it any time, to change an answer.
]]
local _, ns = ...
local W = ns.Widgets
local BM = {}
ns.BankMules = BM

local GREEN, ORANGE = "|cff6cbf5a", "|cfffe8019"
local LABEL = { ["1"] = GREEN .. "Shared|r", ["0"] = GREEN .. "Not shared|r" }

function BM:Build()
    local f = CreateFrame("Frame", "NootropicGMBankMules", UIParent, "BasicFrameTemplateWithInset")
    ns.Theme:Skin(f)
    W.CombatSafeClose(f)
    f:SetSize(480, 300)
    f:SetPoint("TOP", 0, -120)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "NootropicGMBankMules")
    ns.Gamepad:Register(f, "popup")
    W.SetTitle(f, "My bank characters")
    self.frame = f
    self.intro = f:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    self.intro:SetPoint("TOPLEFT", 18, -34)
    self.intro:SetPoint("TOPRIGHT", -18, -34)
    self.intro:SetJustifyH("LEFT")
    self.rows = {}
    self.later = W.Button(f, "Not Now", 110, 24, "alt")
    self.later:SetPoint("BOTTOMRIGHT", -16, 14)
    self.later:SetScript("OnClick", function() f:Hide() end)
    W.Tooltip(self.later, "Not now", "Closes this until your next login or /reload. It asks again then, until each bank character is answered.")
    f:SetScript("OnShow", function() BM:Refresh() end)
end

function BM:Row(i)
    local f = self.frame
    local r = self.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, f)
    r.Title = r:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    r.Title:SetPoint("TOPLEFT", 0, 0)
    r.State = r:CreateFontString(nil, "OVERLAY", "NGMFontLabelSmall")
    r.State:SetPoint("TOPRIGHT", 0, 0)
    r.Text = r:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    r.Text:SetPoint("TOPLEFT", r.Title, "BOTTOMLEFT", 0, -4)
    r.Text:SetJustifyH("LEFT")
    r.Yes = W.Button(r, "", 130, 22)
    r.Yes:SetPoint("TOPLEFT", r.Text, "BOTTOMLEFT", 0, -6)
    r.No = W.Button(r, "", 130, 22)
    r.No:SetPoint("LEFT", r.Yes, "RIGHT", 8, 0)
    self.rows[i] = r
    return r
end

-- My bank characters: the ones the Guild Master listed with me (or one of my
-- characters) as the owner
function BM:Mine()
    local mine = {}
    if not (ns.Bank and ns.Bank.Mules) then return mine end
    for _, m in ipairs(ns.Bank:Mules()) do
        if ns.Sync:BankOwns(ns.PlayerFullName(), m.name) then mine[#mine + 1] = m end
    end
    return mine
end

-- Needs an answer by itself: the bank is on and one of mine is unanswered
function BM:Needed()
    return ns.Bank and ns.Bank.On and ns.Bank:On() and ns.Bank.UnaskedMine and #ns.Bank:UnaskedMine() > 0 or false
end

function BM:Refresh()
    local f = self.frame
    local mine = self:Mine()
    local width = f:GetWidth() - 36
    if #mine == 0 then
        self.intro:SetText("None of your characters is a bank character of this guild. The Guild Master adds them in the Guild Bank tab's Settings.")
    else
        self.intro:SetText("Your guild lists these characters of yours as bank characters. Sharing lets guildmates see what one holds (item and count, only what the Guild Master set it to read). Log in on each one to update it.")
    end
    local y = -34 - self.intro:GetStringHeight() - 14
    for i, m in ipairs(mine) do
        local r = self:Row(i)
        local c = ns.Bank:Consent(m.name)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 18, y)
        r:SetWidth(width)
        r.Title:SetText(("%d. %s"):format(i, ns.ShortName(m.name)))
        r.State:SetText(LABEL[c or ""] or (ORANGE .. "To do|r"))
        r.Text:SetWidth(width)
        r.Text:SetText(c == nil and "Share what this character holds with the guild?"
            or c == "1" and "Guildmates can see what it holds." or "Guildmates can't see what it holds.")
        r.Yes:SetText(c == "1" and "Stop sharing" or "Share")
        r.No:SetText("Don't Share")
        r.No:SetShown(c == nil) -- once answered, the one button flips it
        r.Yes:SetScript("OnClick", function()
            ns.Bank:SetConsent(m.name, c ~= "1")
            BM:Answered()
        end)
        r.No:SetScript("OnClick", function()
            ns.Bank:SetConsent(m.name, false)
            BM:Answered()
        end)
        local h = r.Title:GetStringHeight() + 4 + r.Text:GetStringHeight() + 6 + 22
        r:SetHeight(h)
        r:Show()
        y = y - h - 14
    end
    for i = #mine + 1, #self.rows do self.rows[i]:Hide() end
    f:SetHeight(-y + 50)
end

-- After an answer: show it, and close once nothing is left to answer if this
-- window opened by itself
function BM:Answered()
    if self.byItself and not self:Needed() then
        self.frame:Hide()
        return
    end
    self:Refresh()
end

function BM:Open(byItself)
    if InCombatLockdown and InCombatLockdown() then return end
    if not self.frame then self:Build() end
    self.byItself = byItself or false
    self:Refresh()
    self.frame:Show()
    self.frame:Raise()
end

-- A little after every login and /reload, while one is unanswered; and once
-- for each bank character listed later (the guild's settings arriving late,
-- or the Guild Master adding one while you're online). Same waits as Get
-- Connected: the Welcome tour done and not showing, not in combat, and not
-- while the sync is still catching up. Not Now holds it off until the next
-- login.
function BM:Init()
    local function try(tries)
        if not (ns.DB:Guild() and BM:Needed()) then return end
        local st = ns.DB:Settings()
        if not st.welcomeDone or (ns.Welcome and ns.Welcome.frame and ns.Welcome.frame:IsShown()) then return end
        if (ns.ConnectGuide and ns.ConnectGuide.frame and ns.ConnectGuide.frame:IsShown()) or (InCombatLockdown and InCombatLockdown()) then
            if tries < 6 then C_Timer.After(20, function() try(tries + 1) end) end
            return
        end
        if ns.GuildRules and ns.GuildRules.Settling and ns.GuildRules:Settling() then
            if tries < 6 then C_Timer.After(20, function() try(tries + 1) end) end
            return
        end
        BM:Open(true)
    end
    -- after Get Connected's own wait (15 s), so the two don't open together
    C_Timer.After(20, function() try(0) end)
    local asked = {}
    local function late()
        if not BM:Needed() then return end
        local fresh = false
        for _, m in ipairs(ns.Bank:UnaskedMine()) do
            if not asked[m.name] then asked[m.name] = true fresh = true end
        end
        if fresh and not (BM.frame and BM.frame:IsShown()) then try(6) end
    end
    local function Later() ns.Debounce("bankmulesask", 5, late) end
    ns:On("BANK_CHANGED", Later)
    ns:On("GUILD_SETTINGS_CHANGED", Later)
end
