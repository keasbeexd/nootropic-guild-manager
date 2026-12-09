--[[
    Nootropic Guild Manager - My bank characters (3.6, docs/RELEASE-3.6.md)
    The guild's bank characters that are yours: whether their stock is shared
    with the guild. Opens by itself once when the Guild Master has listed one of
    yours and you haven't answered, and any time from Options or /ngm mules.
]]
local _, ns = ...
local W = ns.Widgets
local BM = {}
ns.BankMules = BM

local WIDTH, ROW_H = 520, 30

function BM:Build()
    local f = CreateFrame("Frame", "NootropicGMBankMules", UIParent, "BasicFrameTemplateWithInset")
    ns.Theme:Skin(f)
    W.CombatSafeClose(f)
    f:SetSize(WIDTH, 200)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "NootropicGMBankMules")
    ns.Gamepad:Register(f, "window")
    W.SetTitle(f, "My bank characters")
    self.frame = f

    local intro = f:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    intro:SetPoint("TOPLEFT", 16, -32)
    intro:SetPoint("RIGHT", -16, 0)
    intro:SetJustifyH("LEFT")
    intro:SetText("Your guild lists these characters of yours as bank characters. Share lets guildmates see what they hold (item and count, only what the Guild Master set them to read). Log in on each one to update it.")
    self.intro = intro
    self.rows = {}
    f:SetScript("OnShow", function() BM:Refresh() end)
end

function BM:Row(i)
    local r = self.rows[i]
    if r then return r end
    r = {}
    r.name = self.frame:CreateFontString(nil, "OVERLAY", "NGMFontText")
    r.name:SetPoint("TOPLEFT", 20, -88 - (i - 1) * ROW_H)
    r.state = self.frame:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    r.state:SetPoint("LEFT", r.name, "RIGHT", 12, 0)
    r.share = W.Button(self.frame, "Share", 110, 22)
    r.share:SetPoint("TOPRIGHT", -20, -84 - (i - 1) * ROW_H)
    self.rows[i] = r
    return r
end

function BM:Refresh()
    local f = self.frame
    local mine = {}
    for _, m in ipairs(ns.Bank:Mules()) do
        if ns.Sync:BankOwns(ns.PlayerFullName(), m.name) then mine[#mine + 1] = m end
    end
    for i, m in ipairs(mine) do
        local r = self:Row(i)
        local c = ns.Bank:Consent(m.name)
        r.name:SetText(ns.ShortName(m.name))
        r.state:SetText(c == "1" and "shared" or c == "0" and "not shared" or "not answered yet")
        r.share:SetText(c == "1" and "Stop sharing" or "Share")
        r.share:SetScript("OnClick", function()
            ns.Bank:SetConsent(m.name, c ~= "1")
            BM:Refresh()
        end)
        r.name:Show() r.state:Show() r.share:Show()
    end
    for i = #mine + 1, #self.rows do
        local r = self.rows[i]
        r.name:Hide() r.state:Hide() r.share:Hide()
    end
    if #mine == 0 then
        self.intro:SetText("None of your characters is a bank character of this guild. The Guild Master adds them in the Guild Bank tab's Settings.")
    end
    f:SetHeight(100 + math.max(1, #mine) * ROW_H + 24)
end

function BM:Open()
    if not self.frame then self:Build() end
    self.frame:Show()
    self.frame:Raise()
end

-- Ask once per session, a while after login, when one of mine is unanswered
C_Timer.After(60, function()
    if ns.DB:Guild() and ns.Bank and ns.Bank:On() and #ns.Bank:UnaskedMine() > 0 then BM:Open() end
end)
