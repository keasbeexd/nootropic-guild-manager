--[[
    Nootropic Guild Manager - Main window
    Blizzard portrait frame with icon tabs down the right side (Find,
    Play Together, Overview, Hall of Fame, Recruitment, Audit),
    a status line, and the member detail flyout.
]]
local _, ns = ...
local W = ns.Widgets
local UI = {}
ns.UI = UI

local FRAME_W, FRAME_H = 1000, 580
local MIN_W, MIN_H, MAX_W, MAX_H = 640, 520, 1800, 1100
local TAB_LABELS = { "Find", "Play Together", "Recruitment", "Audit", "Overview", "Hall of Fame", "Upcoming Events", "Guild Bank" }
UI.TAB_ROSTER, UI.TAB_TOGETHER, UI.TAB_RECRUIT, UI.TAB_AUDIT, UI.TAB_OVERVIEW, UI.TAB_HOF, UI.TAB_EVENTS, UI.TAB_BANK = 1, 2, 3, 4, 5, 6, 7, 8
-- the order the tabs run down the window (ids stay stable for saved settings)
-- as the dashboard: everyone's tabs first (Find, then Upcoming Events,
-- Overview, Hall of Fame as there; Play Together has no twin), then the
-- ones for recruiters and officers after a wider gap (the dashboard's
-- manager tabs)
local TAB_ORDER = { 1, 7, 8, 5, 6, 2, 3, 4 }
local GROUP_START = { [3] = true } -- a wider gap above this tab
local OFFICER_TABS = { [4] = true } -- Audit

------------------------------------------------------------------------
-- Creation
------------------------------------------------------------------------
function UI:Create()
    if self.frame then return self.frame end

    local f = CreateFrame("Frame", "NootropicGMFrame", UIParent, "ButtonFrameTemplate")

    ns.Theme:Skin(f)

    W.CombatSafeClose(f)
    self.frame = f
    local size = ns.DB:Settings().frameSize or {}
    f:SetSize(math.max(MIN_W, math.min(MAX_W, size.w or FRAME_W)), math.max(MIN_H, math.min(MAX_H, size.h or FRAME_H)))
    f:SetToplevel(true)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        UI:SavePosition()
    end)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    -- The Hall of Fame's Post buttons are secure, which makes the whole window
    -- protected: the game blocks showing, hiding or moving it in combat. So it
    -- closes as combat starts (still allowed at that moment) and stays shut.
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function(self) self:Hide() end)
    ns.Gamepad:Register(f, "window", {
        tabs = function(step) UI:CycleTab(step) end,
        search = function() return UI:SearchBox() end,
        menu = true,
        legend = true,
        -- the legend sits where the version is
        onLegend = function(shown) if UI.version then UI.version:SetShown(not shown) end end,
    })

    self:UpdateTitle()
    self:BuildPortrait(f)
    self:RestorePosition()

    -- Status line along the bottom edge
    self.status = f:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    self.status:SetPoint("BOTTOMLEFT", 14, 8)
    self:BuildAddonCount(f)
    self.version = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.version:SetPoint("BOTTOMRIGHT", -14, 8)
    self.version:SetText("v" .. ns.version)
    self:BuildSyncDot(f)
    self:BuildReloadSync(f)

    ns.RosterView.LIST_WIDTH = math.floor(f:GetWidth() - ns.RosterView.LIST_INSET)
    ns.RosterView:Build(f)
    ns.TogetherView:Build(f)
    ns.RecruitView:Build(f)
    ns.AuditView:Build(f)
    ns.OverviewView:Build(f)
    ns.HallOfFameView:Build(f)
    ns.EventsView:Build(f)
    ns.BankView:Build(f)
    ns.DetailPanel:Build()
    self:BuildTabs(f)
    self:BuildResizeGrip(f)

    f:SetScript("OnShow", ns.Safe(function()
        ns.PlaySound("IG_CHARACTER_INFO_OPEN")
        ns.CheckOfficer()
        UI:LayoutTabs()
        ns.Roster:Request()
        UI:RefreshStatus()
        ns.RosterView:Refresh()
    end, "opening the window"))
    f:SetScript("OnHide", ns.Safe(function()
        ns.PlaySound("IG_CHARACTER_INFO_CLOSE")
    end, "closing the window"))
    ns:On("OFFICER_CHANGED", function()
        UI:LayoutTabs()
        if f:IsShown() then ns.RosterView:Relayout(); ns.RosterView:Refresh() end
    end)

    ns:On("ROSTER_UPDATED", function()
        UI:UpdateTitle() -- the guild name may have just arrived
        if f:IsShown() then
            UI:RefreshStatus()
            UI:LayoutTabs() -- your rank may have changed
        end
    end)
    ns:On("SETTINGS_CHANGED", function()
        UI:UpdateTitle()
        UI:RefreshStatus()
    end)
    ns:On("GUILD_SETTINGS_CHANGED", function() UI:LayoutTabs() end)

    self:SelectTab(1)
    return f
end

-- The portrait shows the addon icon (mug, stein or guild emblem).
function UI:BuildPortrait(f)
    self.portrait = ns.Brand:AttachPortrait(f)
end

function UI:BuildResizeGrip(f)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    else
        if f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
        if f.SetMaxResize then f:SetMaxResize(MAX_W, MAX_H) end
    end

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(f:GetFrameLevel() + 20)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        UI:SavePosition()
        UI:SaveSize()
    end)
    W.Tooltip(grip, "Drag to resize")
    ns.Gamepad:Ignore(grip) -- no resizing with a controller
    self.resizeGrip = grip

    self.version:ClearAllPoints()
    self.version:SetPoint("BOTTOMRIGHT", -22, 8)

    f:SetScript("OnSizeChanged", function(self, w)
        ns.RosterView:SetListWidth((w or self:GetWidth()) - ns.RosterView.LIST_INSET)
        ns.RecruitView:OnResize()
        ns.AuditView:OnResize()
    end)
end

function UI:SaveSize()
    local f = self.frame
    ns.DB:Settings().frameSize = { w = math.floor(f:GetWidth()), h = math.floor(f:GetHeight()) }
end

------------------------------------------------------------------------
-- Tabs: icon tabs down the right side of the window, built exactly like
-- the character panel's (CharacterFrameModeTab1..: a 55x55 frame, the
-- common-sidetab art at 55x60, a 50x50 icon nudged 4 left, the
-- common-sidetab-selected art when chosen, common-sidetab-hover on hover,
-- each tab 2 below the last). Hover one for its title. The open tab's glow
-- takes the theme's accent. Clients without that art get the spellbook's.
------------------------------------------------------------------------
local TAB_SIZE, TAB_GAP = 55, 2
UI.TAB_OUTSIDE = 55 -- how far the tabs reach past the window's right edge

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end


-- An icon file if this client has it, else the fallback.
local function IconIfPresent(path, fallback)
    if GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, path)
        if ok and id then return path end
        if ok then return fallback end
    end
    return path
end

-- Each tab's icon.
UI.DEFAULT_TAB_ICONS = {
    -- a group of people, as on the Guild & Communities window's roster tab
    IconIfPresent("Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", "Interface\\Icons\\Spell_Holy_PrayerOfFortitude"), -- Roster
    "Interface\\Icons\\Ability_Mount_RidingHorse",    -- Play Together
    "Interface\\Icons\\Ability_Warrior_BattleShout",  -- Recruitment
    "Interface\\Icons\\INV_Misc_Spyglass_02",         -- Audit
    IconIfPresent("Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Book_09"), -- Overview
    IconIfPresent("Interface\\Icons\\INV_Misc_Trophy_Argent", "Interface\\Icons\\INV_Misc_Gem_Pearl_04"), -- Hall of Fame
    IconIfPresent("Interface\\Icons\\INV_Misc_PocketWatch_01", "Interface\\Icons\\INV_Misc_Note_01"), -- Upcoming Events
    IconIfPresent("Interface\\Icons\\INV_Misc_Bag_10_Blue", "Interface\\Icons\\INV_Misc_Bag_08"), -- Guild Bank
}

-- Flips a texture left to right (keeps an atlas's own coordinates).
local function Mirror(tex)
    local ulx, uly, llx, lly, urx, ury, lrx, lry = tex:GetTexCoord()
    tex:SetTexCoord(urx, ury, lrx, lry, ulx, uly, llx, lly)
end

-- The tabs always run down the window's right side.
function UI:TabSide()
    return "right"
end

local function CreateSideTab(f, i)
    local tab = CreateFrame("CheckButton", "NootropicGMFrameTab" .. i, f)
    if HasAtlas("common-sidetab") then
        -- the character panel's tabs
        tab:SetSize(TAB_SIZE, TAB_SIZE)
        tab.Bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.Bg:SetAtlas("common-sidetab")
        tab.Bg:SetSize(55, 60)
        tab.Bg:SetPoint("CENTER")
        tab.Icon = tab:CreateTexture(nil, "ARTWORK")
        tab.Icon:SetSize(50, 50)
        tab.Icon:SetPoint("CENTER", -4, 0)
        tab.iconCoords = { 0.031, 0.969, 0.031, 0.969 }
        -- trims the icon to the tab's beveled shape (the same mask Blizzard uses)
        if HasAtlas("common-sidetab-mask") and tab.CreateMaskTexture then
            local mask = tab:CreateMaskTexture()
            mask:SetAtlas("common-sidetab-mask", false)
            mask:SetSize(55, 60)
            mask:SetPoint("CENTER")
            tab.Icon:AddMaskTexture(mask)
            tab.Mask = mask
        end
        tab.Selected = tab:CreateTexture(nil, "OVERLAY")
        tab.Selected:SetAtlas("common-sidetab-selected")
        tab.Selected:SetSize(55, 60)
        tab.Selected:SetPoint("CENTER")
        tab.Selected:Hide()
        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAtlas("common-sidetab-hover")
        hl:SetSize(55, 60)
        hl:SetPoint("CENTER")
        tab.Hl = hl
        tab.atlases = { Bg = "common-sidetab", Selected = "common-sidetab-selected", Hl = "common-sidetab-hover", Mask = "common-sidetab-mask" }
        tab.iconX = 4
        tab.gap = TAB_GAP
    else
        -- older clients: the spellbook's skill line tab
        tab:SetSize(32, 32)
        tab.Bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.Bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
        tab.Bg:SetSize(64, 64)
        tab.Bg:SetPoint("TOPLEFT", -3, 11)
        tab.Icon = tab:CreateTexture(nil, "ARTWORK")
        tab.Icon:SetAllPoints()
        tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        tab.Selected = tab:CreateTexture(nil, "OVERLAY")
        tab.Selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        tab.Selected:SetBlendMode("ADD")
        tab.Selected:SetAllPoints()
        tab.Selected:Hide()
        tab.gap = 17
    end
    tab:SetID(i)
    -- shows or hides the selected art (instead of a checked texture)
    function tab:SetSelected(on) self.Selected:SetShown(on and true or false) end
    -- Puts the tab's art the right way round for where it is ("right",
    -- "left" or "bottom"): the art opens toward the window. On the left it's
    -- mirrored; at the bottom it's turned a quarter so it opens upward. The
    -- icon itself is never flipped or turned.
    function tab:SetSide(side)
        if self.side == side then return end
        self.side = side
        local left, bottom = side == "left", side == "bottom"
        if self.atlases then
            -- frame, selected border, hover glow
            for key, atlas in pairs(self.atlases) do
                local tex = self[key]
                if tex and key ~= "Mask" then
                    tex:SetAtlas(atlas)
                    if tex.SetRotation then pcall(tex.SetRotation, tex, bottom and -math.pi / 2 or 0) end
                    if left then pcall(Mirror, tex) end
                end
            end
            -- The shaped trim can't be mirrored (the game then hides the whole
            -- icon), but it can be turned: the tab is the same shape top and
            -- bottom, so half a turn gives the left-side shape, and a quarter
            -- turn the bottom one. Where turning isn't possible, the icon goes
            -- untrimmed and a little smaller.
            if self.Mask then
                self.Mask:SetAtlas(self.atlases.Mask, false)
                local angle = left and math.pi or bottom and -math.pi / 2 or 0
                local turned = angle == 0
                if self.Mask.SetRotation then
                    local ok = pcall(self.Mask.SetRotation, self.Mask, angle)
                    turned = turned or ok
                end
                self.Icon:RemoveMaskTexture(self.Mask)
                if turned then
                    self.Icon:AddMaskTexture(self.Mask)
                    self.Icon:SetSize(50, 50)
                else
                    self.Icon:SetSize(44, 44)
                end
            end
            -- the icon sits a little toward the window
            self.Icon:ClearAllPoints()
            if bottom then
                self.Icon:SetPoint("CENTER", 0, self.iconX)
            else
                self.Icon:SetPoint("CENTER", left and self.iconX or -self.iconX, 0)
            end
        else
            self.Bg:SetTexCoord(left and 1 or 0, left and 0 or 1, 0, 1)
            if self.Bg.SetRotation then self.Bg:SetRotation(bottom and -math.pi / 2 or 0) end
            self.Bg:ClearAllPoints()
            if left then self.Bg:SetPoint("TOPRIGHT", 3, 11) else self.Bg:SetPoint("TOPLEFT", -3, 11) end
        end
    end
    -- the open tab's glow in the theme's accent (gold, or the guild's)
    if tab.Selected and ns.Theme then
        local function Tint() tab.Selected:SetVertexColor(ns.Theme.C.yellow[1], ns.Theme.C.yellow[2], ns.Theme.C.yellow[3]) end
        Tint()
        ns.Theme:OnAccent(Tint)
    end
    tab:SetScript("OnClick", function(self)
        UI:SelectTab(self:GetID())
        ns.PlaySound("IG_CHARACTER_INFO_TAB")
    end)
    tab:SetScript("OnEnter", function(self)
        local id = self:GetID()
        GameTooltip:SetOwner(self, self.side == "left" and "ANCHOR_LEFT" or self.side == "bottom" and "ANCHOR_BOTTOM" or "ANCHOR_RIGHT")
        GameTooltip:AddLine(UI:TabTitle(id) .. (OFFICER_TABS[id] and " |cff9d9d9d(officers only)|r" or ""))
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return tab
end

function UI:BuildTabs(f)
    f.Tabs = {}
    for i in ipairs(TAB_LABELS) do f.Tabs[i] = CreateSideTab(f, i) end
    self:LayoutTabs()
end

function UI:TabIcon(id)
    return self.DEFAULT_TAB_ICONS[id]
end

-- The Guild Master's Permissions page and feature switches decide (3.2,
-- docs/PERMISSIONS.md): recruiting by its row (by default the game's Invite
-- Member ranks), Audit by its row (officers only), and the whole-guild switches.
function UI:IsTabAvailable(id)
    if id == UI.TAB_RECRUIT then return ns.Recruit and ns.Recruit:MayRecruit() or false end
    if id == UI.TAB_TOGETHER then return ns.DB:FeatureOn("together") end
    if id == UI.TAB_EVENTS then return ns.DB:FeatureOn("events") end
    if id == UI.TAB_OVERVIEW then return ns.DB:FeatureOn("overview") end
    if id == UI.TAB_HOF then return ns.DB:FeatureOn("fame") end
    if id == UI.TAB_AUDIT then return ns.DB:HasPerm("audit") end
    if id == UI.TAB_BANK then return ns.Bank ~= nil and ((ns.Bank:On() and ns.DB:HasPerm("bankview")) or ns.Bank:MayManage()) end
    return not OFFICER_TABS[id] or ns.IsOfficer()
end

function UI:TabTitle(id)
    return TAB_LABELS[id]
end

-- Shows only the tabs this player may use: down the chosen side, or along
-- the bottom (left to right).
function UI:LayoutTabs()
    local f = self.frame
    if not (f and f.Tabs) then return end
    -- The window is protected (see Create) and shut in combat: a rank or guild
    -- setting that changes mid-fight is laid out once the fight ends.
    if InCombatLockdown and InCombatLockdown() then
        if not self.layoutWaiting then
            self.layoutWaiting = true
            if not self.layoutWatch then
                self.layoutWatch = true
                ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
                    if UI.layoutWaiting then
                        UI.layoutWaiting = nil
                        UI:LayoutTabs()
                    end
                end)
            end
        end
        return
    end
    self.layoutWaiting = nil
    local side = self:TabSide()
    local left, bottom = side == "left", side == "bottom"
    -- keep the tabs on screen when the window is dragged to that edge
    if f.SetClampRectInsets then
        if bottom then
            f:SetClampRectInsets(0, 0, 0, -UI.TAB_OUTSIDE)
        elseif left then
            f:SetClampRectInsets(-UI.TAB_OUTSIDE, 0, 0, 0)
        else
            f:SetClampRectInsets(0, UI.TAB_OUTSIDE, 0, 0)
        end
    end
    local prev
    for _, i in ipairs(TAB_ORDER) do
        local tab = f.Tabs[i]
        tab:SetSide(side)
        W.SetIcon(tab.Icon, self:TabIcon(i))
        if tab.iconCoords then tab.Icon:SetTexCoord(unpack(tab.iconCoords)) end
        tab:ClearAllPoints()
        if self:IsTabAvailable(i) then
            if prev then
                if bottom then
                    -- turned, the art is a little wider than the tab
                    tab:SetPoint("TOPLEFT", prev, "TOPRIGHT", tab.gap + 5, 0)
                elseif left then
                    tab:SetPoint("TOPRIGHT", prev, "BOTTOMRIGHT", 0, -tab.gap)
                else
                    tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -(GROUP_START[i] and tab.gap + 10 or tab.gap))
                end
            elseif bottom then
                -- under the window, starting near its left corner
                tab:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 24, 2)
            elseif left then
                -- below the round portrait in the top-left corner
                tab:SetPoint("TOPRIGHT", f, "TOPLEFT", 2, -72)
            else
                tab:SetPoint("TOPLEFT", f, "TOPRIGHT", -2, -48)
            end
            tab:SetSelected(i == self.tab)
            tab:Show()
            prev = tab
        else
            tab:Hide()
        end
    end
    if self.tab and not self:IsTabAvailable(self.tab) then self:SelectTab(UI.TAB_ROSTER) end
    self:UpdateTitle()
end

function UI:SelectTab(id)
    if self:InCombat(true) then return end
    local f = self.frame
    if not self:IsTabAvailable(id) then id = UI.TAB_ROSTER end
    self.tab = id
    for i, tab in ipairs(f.Tabs or {}) do tab:SetSelected(i == id) end
    self:UpdateTitle()

    -- Roster and Recruitment need room above the inset for a second toolbar row.
    f.Inset:ClearAllPoints()
    f.Inset:SetPoint("TOPLEFT", 4, (id == UI.TAB_ROSTER or id == UI.TAB_RECRUIT) and -86 or -64)
    f.Inset:SetPoint("BOTTOMRIGHT", -6, 26)

    ns.RosterView.page:SetShown(id == UI.TAB_ROSTER)
    ns.TogetherView.page:SetShown(id == UI.TAB_TOGETHER)
    ns.RecruitView.page:SetShown(id == UI.TAB_RECRUIT)
    ns.AuditView.page:SetShown(id == UI.TAB_AUDIT)
    ns.OverviewView.page:SetShown(id == UI.TAB_OVERVIEW)
    ns.HallOfFameView.page:SetShown(id == UI.TAB_HOF)
    ns.EventsView.page:SetShown(id == UI.TAB_EVENTS)
    ns.BankView.page:SetShown(id == UI.TAB_BANK)
    if id ~= UI.TAB_ROSTER and ns.DetailPanel.host == f then ns.DetailPanel:Hide() end
    if f.ngmGamepad then ns.Gamepad:Legend(f) end
end

-- Controller shoulders: the previous / next tab this player can use, in the
-- order they run down the window, wrapping around.
function UI:CycleTab(step)
    local shown = {}
    for _, i in ipairs(TAB_ORDER) do
        if self:IsTabAvailable(i) then shown[#shown + 1] = i end
    end
    if #shown == 0 then return end
    local at = 1
    for n, i in ipairs(shown) do
        if i == self.tab then at = n end
    end
    local id = shown[(at - 1 + step) % #shown + 1]
    ns.PlaySound("IG_CHARACTER_INFO_TAB")
    self:SelectTab(id)
end

-- The search box on the tab that's showing, if it has one.
function UI:SearchBox()
    if self.tab == UI.TAB_ROSTER then return ns.RosterView.searchBox end
    if self.tab == UI.TAB_AUDIT then return ns.AuditView.searchBox end
    return nil
end

------------------------------------------------------------------------
-- Status
------------------------------------------------------------------------
function UI:Title() return "Nootropic Guild Manager" end

-- The window title, with the open tab's name ("Nootropic Guild Manager - Insights").
function UI:UpdateTitle()
    if not self.frame then return end
    local title = self:Title()
    if self.tab and self.frame.Tabs then title = title .. "  |cffffffff-  " .. self:TabTitle(self.tab) .. "|r" end
    W.SetTitle(self.frame, title)
end

-- The status line's links: "34 members" (everyone), "8 online" (online
-- only), "x using <title>" (who runs it, with versions). Each opens Find.
local function StatusLink(f, anchor, title, text, onClick, gap)
    local b = CreateFrame("Button", nil, f)
    b:SetHeight(16)
    b:SetPoint("LEFT", anchor, "RIGHT", gap or 0, 0)
    b.Text = b:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    b.Text:SetPoint("LEFT", 0, 0)
    b.Underline = b:CreateTexture(nil, "OVERLAY")
    b.Underline:SetHeight(1)
    ns.Theme:Paint(b.Underline, ns.Theme.C.yellow, 0.8)
    b.Underline:Hide()
    b:SetScript("OnEnter", function(self)
        self.Underline:ClearAllPoints()
        self.Underline:SetPoint("TOPLEFT", self.Text, "BOTTOMLEFT", self.dashWidth or 0, -1)
        self.Underline:SetPoint("TOPRIGHT", self.Text, "BOTTOMRIGHT", 0, -1)
        self.Underline:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.Underline:Hide()
        GameTooltip:Hide()
    end)
    b:SetScript("OnClick", onClick)
    -- text, with a lead-in ("  -  ") that isn't underlined
    function b:SetLink(lead, label)
        self.Text:SetText(lead)
        self.dashWidth = lead ~= "" and self.Text:GetStringWidth() or 0
        self.Text:SetText(lead .. label)
        self:SetWidth(math.ceil(self.Text:GetStringWidth()) + 2)
    end
    return b
end

function UI:BuildAddonCount(f)
    self.membersLink = StatusLink(f, self.status, "Everyone in the guild", "Click to list every guildmate (clears the search and filters).",
        function() UI:ShowRoster(false) end, 10)
    self.onlineLink = StatusLink(f, self.membersLink, "Who's online", "Click to list only guildmates online now.",
        function() UI:ShowRoster(true) end)
    self.addonCount = StatusLink(f, self.onlineLink, "Who uses the NGM Addon?", "Click to list guildmates running it, with the version each one has.",
        function() UI:ShowAddonUsers() end)
end

-- Find, with every guildmate (onlineOnly: only those online)
function UI:ShowRoster(onlineOnly)
    self:Show()
    self:SelectTab(UI.TAB_ROSTER)
    local RV = ns.RosterView
    RV:SetSearch("")
    RV:ClearFilters()
    if onlineOnly then
        ns.DB:Settings().onlineOnly = true
        if RV.filterPanel and RV.filterPanel:IsShown() then RV:RefreshFilterPanel() end
        RV:Refresh()
    end
    ns.PlaySound("IG_CHARACTER_INFO_TAB")
end

-- A dot by the version: green in sync, yellow working on it, grey nobody to
-- compare with, red a problem. Hover for details; click to check now.
local DOT_COLOR = { ok = { 0.25, 1, 0.25 }, busy = { 1, 0.82, 0 }, alone = { 0.55, 0.55, 0.55 }, problem = { 1, 0.3, 0.3 } }

function UI:BuildSyncDot(f)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(12, 12)
    b:SetPoint("RIGHT", self.version, "LEFT", -6, 0)
    b.Dot = b:CreateTexture(nil, "OVERLAY")
    b.Dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
    b.Dot:SetAllPoints()
    b:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_TOPLEFT")
        GameTooltip:AddLine("Sync")
        for _, line in ipairs(ns.Sync:StatusLines()) do GameTooltip:AddLine(line, 1, 1, 1, true) end
        GameTooltip:AddLine("Click to check now.", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
        if ns.Sync:CheckAll() then ns.Sync.reportLane = "guild" end
    end)
    self.syncDot = b
    local function refresh()
        local c = DOT_COLOR[(ns.Sync:Health())] or DOT_COLOR.alone
        b.Dot:SetVertexColor(c[1], c[2], c[3])
    end
    ns:On("SYNC_STATUS", refresh)
    refresh()
end

-- Reload and Sync: only with NGM Desktop installed (its companion addon).
-- Says plainly that it reloads the UI.
function UI:BuildReloadSync(f)
    if not ns.DiscordCode:DesktopInstalled() then return end
    local b = ns.Widgets.Button(f, "Reload and Sync", 118, 18)
    b:SetPoint("RIGHT", self.syncDot, "LEFT", -8, 0)
    ns.Widgets.Tooltip(b, "Reload and Sync",
        "Reloads your UI (the same as /reload), which:\n- sends your changes to NGM Peon (through NGM Desktop)\n- brings in NGM Peon's newest events, mains, roles and Hall of Fame\n\nTakes a few seconds. Not in combat.")
    b:SetScript("OnClick", function() ns.DiscordCode:ReloadAndSync() end)
    self.reloadSync = b
end

-- Roster tab, Version column on, only members running the addon.
function UI:ShowAddonUsers()
    local hidden = ns.DB:Settings().hiddenColumns
    if hidden.version ~= false then hidden.version = false end
    self:Show()
    self:SelectTab(UI.TAB_ROSTER)
    ns.RosterView:Relayout()
    ns.RosterView:ShowAddonUsers() -- Filter > Only guildmates using the addon
    ns.PlaySound("IG_CHARACTER_INFO_TAB")
end

function UI:RefreshStatus()
    if not self.status then return end
    local count = self.addonCount
    if not IsInGuild() then
        self.status:SetText("Not in a guild")
        self.membersLink:Hide()
        self.onlineLink:Hide()
        count:Hide()
        return
    end
    local guild = GetGuildInfo("player") or "Guild"
    local total, online, withAddon = ns.Roster:Stats()
    self.status:SetText(ns.GOLD .. guild .. "|r")
    self.membersLink:SetLink("", total == 1 and "1 member" or (total .. " members"))
    self.onlineLink:SetLink("  -  ", ("|cff20ff20%d online|r"):format(online))
    self.membersLink:Show()
    self.onlineLink:Show()
    if ns.DB:Settings().showAddonCount == false then
        count:Hide()
        return
    end
    count:SetLink("  -  ", ("%d using the NGM Addon"):format(withAddon))
    count:Show()
end

------------------------------------------------------------------------
-- Position
------------------------------------------------------------------------
function UI:SavePosition()
    local point, _, relPoint, x, y = self.frame:GetPoint(1)
    ns.DB:Settings().framePos = { point = point, relPoint = relPoint, x = x, y = y }
end

function UI:RestorePosition()
    local f, pos = self.frame, ns.DB:Settings().framePos
    f:ClearAllPoints()
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", -120, 40)
    end
end

function UI:ResetPosition()
    if self:InCombat() then return false end
    local s = ns.DB:Settings()
    s.framePos = nil
    s.frameSize = { w = FRAME_W, h = FRAME_H }
    if self.frame then
        self.frame:SetSize(FRAME_W, FRAME_H)
        self:RestorePosition()
    end
    return true
end

------------------------------------------------------------------------
-- Public
------------------------------------------------------------------------
-- True in combat, after saying so: the window is protected (see Create).
function UI:InCombat(quiet)
    if not (InCombatLockdown and InCombatLockdown()) then return false end
    if not quiet then ns:Print("Not in combat. Try again after the fight.") end
    return true
end

function UI:Show()
    if self:InCombat() then return end
    self:Create():Show()
end

function UI:Hide()
    if self.frame and not self:InCombat(true) then self.frame:Hide() end
end

-- Opens the window on a tab (and refreshes it right away). If the window is
-- already showing that tab, closes it instead, so one click toggles.
function UI:OpenTab(id, toggle)
    if self:InCombat() then return end
    local f = self:Create()
    if toggle and f:IsShown() and self.tab == id then
        f:Hide()
        return
    end
    f:Show()
    self:SelectTab(id)
    if id == UI.TAB_ROSTER then ns.RosterView:Refresh() end
end

function UI:Toggle()
    if self:InCombat() then return end
    local f = self:Create()
    f:SetShown(not f:IsShown())
end

-- Key bindings (Bindings.xml): one per tab. A tab's key opens the window
-- on it, or closes the window when that tab is already showing. The header
-- is the title of their section in the game's Key Bindings.
BINDING_HEADER_NOOTROPICGM = "Nootropic Guild Manager"
for i, label in ipairs(TAB_LABELS) do _G["BINDING_NAME_NOOTROPICGM_TAB" .. i] = label .. " tab" end

function NootropicGuildManager_OpenTab(id)
    if not TAB_LABELS[id] then return end
    if not UI:IsTabAvailable(id) then
        ns:Print(("The %s tab isn't open to your rank."):format(UI:TabTitle(id)))
        return
    end
    UI:OpenTab(id, true)
end

function UI:SetSearch(text)
    if self:InCombat(true) then return end
    self:Create()
    self:SelectTab(1)
    ns.RosterView:SetSearch(text)
end
