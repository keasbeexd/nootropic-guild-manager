--[[
    Nootropic Guild Manager - Rank Tools window (3.5, docs/RANKS.md)
    Three views:
      Suggestions       what the auto-rank rules say (ticked: Apply does
                        those), quiet members, and who's kept as is
      Selected Members  ticked on Find (tick boxes while this is open): set
                        any rank, kick or ban
      Auto-Rank Rules   the rules and settings, shared with NGM Peon (its
                        officer channel is set on its dashboard only)
    What's ticked is what Apply does: no separate step. Apply is a secure
    button running the game's own /gpromote, /gdemote, /gremove (addons may
    not change ranks any other way): up to 10 lines a click, and it says how
    many clicks are left. The button's macro text is set before the click
    (never during it), and moves on to the next lines after the click ran.
]]
local _, ns = ...
local W = ns.Widgets
local RV = {}
ns.RankToolsView = RV

local WIDTH, HEIGHT, ROW_H = 640, 580, 22
local GOLD, GRAY = "|cffffd100", "|cff9d9d9d"

RV.view = "suggestions"
RV.ticked = {}    -- [full] = false when unticked on Suggestions (ticked by default)
RV.selected = {}  -- [full] = true, ticked on Find
RV.action = nil   -- Selected Members: { kind = "rank", to = n } or { kind = "kick", members = {...} }
RV.queue = {}     -- macro lines still to run
RV.running = false
RV.form = {}      -- the rule forms' picks
RV.pending = {}   -- [full] = { to =, at = }: just changed, until the roster shows it
RV.PENDING_WAIT = 60
RV.CLICK_GAP = 1.5 -- seconds before Apply takes another click: each step lands first

local RT = function() return ns.RankTools end

local function RankName(i)
    if i == nil then return "Pick..." end
    for _, r in ipairs(ns.DB:GuildRanks()) do if r.index == i then return r.name end end
    return "Rank " .. (i + 1)
end

------------------------------------------------------------------------
-- Building
------------------------------------------------------------------------
function RV:Build()
    if self.frame then return self.frame end
    local f = CreateFrame("Frame", "NootropicGMRankTools", UIParent, "BasicFrameTemplateWithInset")
    ns.Theme:Skin(f)
    W.CombatSafeClose(f)
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())
    ns.Gamepad:Register(f, "window")
    W.SetTitle(f, "Rank Tools")
    self.frame = f

    self.tabs = {}
    local x = 16
    for _, t in ipairs({ { "suggestions", "Suggestions" }, { "selected", "Selected Members" }, { "rules", "Auto-Rank Rules" } }) do
        local b = W.Button(f, t[2], 160, 22, "alt")
        b:SetPoint("TOPLEFT", x, -30)
        b:SetScript("OnClick", function() RV.view = t[1]; RV:Refresh() end)
        self.tabs[t[1]] = b
        x = x + 166
    end

    self.intro = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.intro:SetPoint("TOPLEFT", 18, -60)
    self.intro:SetPoint("RIGHT", -18, 0)
    self.intro:SetJustifyH("LEFT")

    local scroll = W.TryCreate("ScrollFrame", nil, f, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -92)
    scroll:SetPoint("BOTTOMRIGHT", -32, 90)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 50, 10)
    scroll:SetScrollChild(content)
    self.content, self.rows = content, {}

    self.tools = CreateFrame("Frame", nil, f)
    self.tools:SetPoint("BOTTOMLEFT", 14, 56)
    self.tools:SetPoint("BOTTOMRIGHT", -14, 56)
    self.tools:SetHeight(28)

    self.status = f:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    self.status:SetPoint("BOTTOMLEFT", 18, 24)
    self.status:SetPoint("RIGHT", -300, 0)
    self.status:SetJustifyH("LEFT")

    -- Apply: the secure button itself, as in the 3.5.0-test5/6 checks
    local ok, apply = pcall(CreateFrame, "Button", "NootropicGMRankApply", f, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    if ok and apply then
        apply:SetSize(220, 26)
        apply:SetPoint("BOTTOMRIGHT", -16, 16)
        apply:RegisterForClicks("AnyUp", "AnyDown")
        apply:SetAttribute("type", "macro")
        apply:SetAttribute("macrotext", "")
        -- the game runs the macro on one half of the click (the release, for
        -- a mouse); move on only after the release, when it has run
        -- what the button held when it was pressed (the macro it ran), to compare in Ran
        apply:HookScript("PreClick", function(btn)
            RV.heldText = btn:GetAttribute("macrotext") or ""
        end)
        apply:HookScript("PostClick", function(_, _, down) if not down then RV:Ran() end end)
        W.Tooltip(apply, "Apply", "Runs the next changes, up to 10 a click, with the game's own /gpromote, /gdemote and /gremove. Click again until none are left.")
        self.apply = apply
    else
        ns:Print("|cffff2020Rank Tools: the game gave no secure button, so Apply can't run.|r")
    end
    self.clear = W.Button(f, "Stop", 70, 26, "alt")
    self.clear:SetPoint("BOTTOMRIGHT", -242, 16)
    self.clear:SetScript("OnClick", function() RV:Stop() end)
    W.Tooltip(self.clear, "Stop", "Drops the changes not sent yet.")

    self:BuildRuleForm()

    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function() f:Hide() end) -- never in combat
    ns:On("RANKS_CHANGED", function() if f:IsShown() then ns.Debounce("rankview", 0.3, function() RV:Refresh() end) end end)
    ns:On("ROSTER_UPDATED", function() if f:IsShown() then ns.Debounce("rankview", 0.5, function() RV:Refresh() end) end end)
    f:SetScript("OnShow", function() RV:Refresh(); RV:FindChanged() end)
    f:SetScript("OnHide", function() RV:FindChanged() end)
    return f
end

function RV:Open(view)
    if not RT():MayUse() then ns:Print("Only ranks the Guild Master allows (Permissions: Use the rank tools).") return end
    if InCombatLockdown and InCombatLockdown() then ns:Print("Not in combat.") return end
    self:Build()
    if view then self.view = view end
    local main = ns.UI and ns.UI.frame
    if not self.placed and main and main:IsShown() then
        self.placed = true
        self.frame:ClearAllPoints()
        self.frame:SetPoint("TOPLEFT", main, "TOPRIGHT", 40, 0)
    end
    self.frame:Show()
end

-- While Rank Tools is open, Find's rows have tick boxes (UI/RosterView.lua)
function RV:Picking() return self.frame ~= nil and self.frame:IsShown() end

function RV:FindChanged()
    if ns.RosterView and ns.RosterView.PickingChanged then ns.RosterView:PickingChanged() end
end

-- From the right-click menu (UI/MemberMenu.lua, 3.5.4): Rank Tools with
-- just this member ticked and the change filled in; Apply is clicked here.
-- action: { kind = "rank", to = n } or { kind = "kick", members = { entries } }
-- (members: who to kick, e.g. every character of someone just banned; default: them)
function RV:OpenFor(full, action)
    if not RT():MayUse() then ns:Print("Only ranks the Guild Master allows (Permissions: Use the rank tools).") return end
    if InCombatLockdown and InCombatLockdown() then ns:Print("Not in combat.") return end
    local e = ns.Roster.byName[full]
    if not e then return end
    wipe(self.selected)
    self.selected[full] = true
    for _, m in ipairs(action.members or {}) do self.selected[m.full] = true end
    self.view = "selected"
    if action.kind == "kick" then self.action = { kind = "kick", members = action.members or { e } }
    else self.action = { kind = "rank", to = action.to } end
    self:Open("selected")
    self:Refresh()
    self:FindChanged()
end

function RV:SetPicked(full, on)
    self.selected[full] = on and true or nil
    if on and self.view ~= "selected" then self.view = "selected" end
    self:Refresh()
    self:FindChanged()
end

------------------------------------------------------------------------
-- A rank picker that stays where it is: a button that opens a menu
------------------------------------------------------------------------
local function Picker(parent, width, title, get, set, filter)
    local b = W.Button(parent, "", width, 22, "alt")
    b:SetScript("OnClick", function(btn)
        local items = { { text = title, isTitle = true } }
        for _, r in ipairs(ns.DB:GuildRanks()) do
            if not filter or filter(r.index) then
                items[#items + 1] = { text = r.name, radio = true, checked = function() return get() == r.index end,
                    func = function() set(r.index); btn:SetText(RankName(r.index)) end }
            end
        end
        W.ShowMenu(btn, items)
    end)
    b.Update = function() b:SetText(RankName(get())) end
    return b
end

local function Label(parent, text)
    local l = parent:CreateFontString(nil, "OVERLAY", "NGMFontText")
    l:SetText(text)
    return l
end

local function NumberBox(parent, width)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width, 20)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(3)
    return e
end

-- The Auto-Rank Rules view's form: built once, so nothing moves while picking
function RV:BuildRuleForm()
    local rt = RT()
    local F = self.form
    local p = CreateFrame("Frame", nil, self.content)
    p:SetPoint("TOPLEFT", 0, 0)
    p:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    p:SetHeight(222)
    p:Hide()
    self.ruleForm = p

    local function Head(text, y)
        local h = p:CreateFontString(nil, "OVERLAY", "NGMFontLabel")
        h:SetPoint("TOPLEFT", 4, y)
        h:SetText(GOLD .. text .. "|r")
        return h
    end

    -- settings
    Head("Settings", -2)
    local promote = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    promote:SetSize(22, 22)
    promote:SetPoint("TOPLEFT", 2, -20)
    promote:SetScript("OnClick", function(b)
        local ok, err = rt:SaveSettings(b:GetChecked() and true or false, rt:Settings().quietDays)
        if not ok and err then ns:Print(err) end
    end)
    local pl = Label(p, "Suggest changes from the rules below")
    pl:SetPoint("LEFT", promote, "RIGHT", 4, 0)
    self.promoteCheck = promote

    local ql = Label(p, "List quiet members after")
    ql:SetPoint("TOPLEFT", 8, -50)
    local quiet = W.Button(p, "", 110, 22, "alt")
    quiet:SetPoint("LEFT", ql, "RIGHT", 8, 0)
    quiet:SetScript("OnClick", function(btn)
        local items = { { text = "Quiet members", isTitle = true } }
        for _, d in ipairs({ 0, 7, 14, 21, 30, 45, 60, 90 }) do
            items[#items + 1] = { text = d == 0 and "Off" or (d .. " days"), radio = true,
                checked = function() return (rt:Settings().quietDays or 0) == d end,
                func = function()
                    local ok, err = rt:SaveSettings(rt:Settings().enabled, d > 0 and d or nil)
                    if not ok and err then ns:Print(err) end
                end }
        end
        W.ShowMenu(btn, items)
    end)
    self.quietBtn = quiet
    local qh = p:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    qh:SetPoint("LEFT", quiet, "RIGHT", 8, 0)
    qh:SetPoint("RIGHT", -4, 0)
    qh:SetJustifyH("LEFT")
    qh:SetText("Away this long: listed under Quiet on Suggestions, no rank suggested.")

    -- a member rule: lowest rank first, then the one they go to
    Head("Add a member rule", -82)
    local mFrom = Picker(p, 120, "From rank", function() return F.mFrom end, function(i) F.mFrom = i end, function(i) return i ~= 0 end)
    mFrom:SetPoint("TOPLEFT", 8, -100)
    local mtl = Label(p, "up to")
    mtl:SetPoint("LEFT", mFrom, "RIGHT", 6, 0)
    local mTo = Picker(p, 120, "Up to rank", function() return F.mTo end, function(i) F.mTo = i end, function(i) return i ~= 0 end)
    mTo:SetPoint("LEFT", mtl, "RIGHT", 6, 0)
    local dl = Label(p, "days")
    dl:SetPoint("LEFT", mTo, "RIGHT", 10, 0)
    local days = NumberBox(p, 34)
    days:SetPoint("LEFT", dl, "RIGHT", 8, 0)
    local ll = Label(p, "level")
    ll:SetPoint("LEFT", days, "RIGHT", 8, 0)
    local level = NumberBox(p, 30)
    level:SetPoint("LEFT", ll, "RIGHT", 8, 0)
    -- what only NGM Peon knows: Social Butterfly hours and linked (shown with it)
    local hl = Label(p, "Social Butterfly hours (30 days)")
    hl:SetPoint("TOPLEFT", 8, -130)
    local hours = NumberBox(p, 30)
    hours:SetPoint("LEFT", hl, "RIGHT", 8, 0)
    local linked = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    linked:SetSize(22, 22)
    linked:SetPoint("LEFT", hours, "RIGHT", 14, 0)
    local lkl = Label(p, "Must be linked")
    lkl:SetPoint("LEFT", linked, "RIGHT", 4, 0)
    self.peonOnly = { hl, hours, linked, lkl }
    local addM = W.Button(p, "Add", 54, 22)
    addM:SetPoint("LEFT", level, "RIGHT", 8, 0)
    addM:SetScript("OnClick", function()
        if not (F.mFrom and F.mTo) or F.mTo >= F.mFrom then ns:Print("Rank Tools: pick a lower rank first, then the higher one they go up to.") return end
        local ok, err = rt:AddRule({ kind = "members", from = F.mFrom, to = F.mTo, days = tonumber(days:GetText()), level = tonumber(level:GetText()),
            hours = hl:IsShown() and tonumber(hours:GetText()) or nil, link = hl:IsShown() and linked:GetChecked() and true or false })
        if not ok and err then ns:Print(err) return end
        days:SetText(""); level:SetText(""); hours:SetText(""); linked:SetChecked(false)
    end)
    local mh = p:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    mh:SetPoint("TOPLEFT", 8, -152)
    mh:SetText("Goes up once every filled-in condition is met (empty: any). Hours and linked need NGM Peon.")
    self.mFrom, self.mTo = mFrom, mTo

    -- an alts rule: highest rank first, like the saved rule (either order works)
    Head("Add an alts rule", -176)
    local al = Label(p, "Alts of mains on")
    al:SetPoint("TOPLEFT", 8, -198)
    local aHi = Picker(p, 110, "Mains from rank (highest)", function() return F.aHi end, function(i) F.aHi = i end)
    aHi:SetPoint("LEFT", al, "RIGHT", 6, 0)
    local atl = Label(p, "to")
    atl:SetPoint("LEFT", aHi, "RIGHT", 6, 0)
    local aLo = Picker(p, 110, "To rank (lowest)", function() return F.aLo end, function(i) F.aLo = i end)
    aLo:SetPoint("LEFT", atl, "RIGHT", 6, 0)
    local gl = Label(p, "go on")
    gl:SetPoint("LEFT", aLo, "RIGHT", 6, 0)
    local aTo = Picker(p, 100, "Their alts go on", function() return F.aTo end, function(i) F.aTo = i end, function(i) return i ~= 0 end)
    aTo:SetPoint("LEFT", gl, "RIGHT", 6, 0)
    local addA = W.Button(p, "Add", 54, 22)
    addA:SetPoint("LEFT", aTo, "RIGHT", 8, 0)
    addA:SetScript("OnClick", function()
        if not (F.aLo and F.aHi and F.aTo) then ns:Print("Rank Tools: pick the mains' two ranks, then the alts' rank.") return end
        local ok, err = rt:AddRule({ kind = "alts", hi = math.min(F.aHi, F.aLo), lo = math.max(F.aHi, F.aLo), to = F.aTo })
        if not ok and err then ns:Print(err) end
    end)
    self.aLo, self.aHi, self.aTo = aLo, aHi, aTo
end

------------------------------------------------------------------------
-- Rows (pooled)
------------------------------------------------------------------------
function RV:Row(text, opts)
    self.used = self.used + 1
    local r = self.rows[self.used]
    if not r then
        r = CreateFrame("Button", nil, self.content)
        r:SetHeight(ROW_H)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        r:GetHighlightTexture():SetAlpha(0.25)
        r.Tick = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
        r.Tick:SetSize(20, 20)
        r.Tick:SetPoint("LEFT", 2, 0)
        r.Text = r:CreateFontString(nil, "OVERLAY", "NGMFontText")
        r.Text:SetJustifyH("LEFT")
        r.Text:SetWordWrap(false)
        r.Btn = W.Button(r, "", 70, 18, "alt")
        r.Btn:SetPoint("RIGHT", -4, 0)
        if ns.Gamepad then ns.Gamepad:Menu(r) end
        self.rows[self.used] = r
    end
    opts = opts or {}
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(self.rowTop + (self.used - 1) * ROW_H))
    r:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    r.Text:ClearAllPoints()
    r.Text:SetPoint("LEFT", opts.tick ~= nil and 28 or 6, 0)
    r.Text:SetPoint("RIGHT", opts.button and -80 or -6, 0)
    r.Text:SetText(text)
    r.Tick:SetShown(opts.tick ~= nil)
    if opts.tick ~= nil then
        r.Tick:SetChecked(opts.tick)
        r.Tick:SetEnabled(opts.enabled ~= false)
        r.Tick:SetScript("OnClick", function(b) if opts.onTick then opts.onTick(b:GetChecked() and true or false) end end)
    end
    r.Btn:SetShown(opts.button ~= nil)
    if opts.button then
        r.Btn:SetText(opts.button.text)
        r.Btn:SetScript("OnClick", opts.button.func)
    end
    r:SetScript("OnClick", function(_, button)
        if button == "RightButton" and opts.menu then W.ShowMenu(r, opts.menu())
        elseif opts.tick ~= nil and opts.enabled ~= false then r.Tick:Click() end
    end)
    r:Show()
    return r
end

function RV:Heading(text) return self:Row(GOLD .. text .. "|r") end

function RV:Tool(text, width, onClick, tip)
    self.toolButtons = self.toolButtons or {}
    self.toolsUsed = self.toolsUsed + 1
    local b = self.toolButtons[self.toolsUsed]
    if not b then
        b = W.Button(self.tools, "", width, 22, "alt")
        b:HookScript("OnEnter", function(btn)
            if not btn.tip then return end
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:AddLine(btn:GetText())
            GameTooltip:AddLine(btn.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        self.toolButtons[self.toolsUsed] = b
    end
    b:ClearAllPoints()
    b:SetPoint("LEFT", self.toolX, 0)
    b:SetWidth(width)
    b:SetText(text)
    b:SetEnabled(true)
    b:SetScript("OnClick", onClick)
    b.tip = tip
    b:Show()
    self.toolX = self.toolX + width + 6
    return b
end

------------------------------------------------------------------------
-- The views
------------------------------------------------------------------------
function RV:Refresh()
    if not (self.frame and self.frame:IsShown()) then return end
    for _, r in ipairs(self.rows) do r:Hide() end
    for _, b in ipairs(self.toolButtons or {}) do b:Hide() end
    self.used, self.toolsUsed, self.toolX, self.rowTop = 0, 0, 0, 0
    self.ruleForm:SetShown(self.view == "rules")
    for key, b in pairs(self.tabs) do b:SetEnabled(key ~= self.view) end
    local n = 0
    for _ in pairs(self.selected) do n = n + 1 end
    self.tabs.selected:SetText(n > 0 and ("Selected Members (%d)"):format(n) or "Selected Members")
    local lines
    if self.view == "selected" then lines = self:ShowSelected()
    elseif self.view == "rules" then lines = self:ShowRules()
    else lines = self:ShowSuggestions() end
    self.content:SetHeight(math.max(10, self.rowTop + self.used * ROW_H))
    -- what's ticked is what Apply does (unless a run is under way)
    if not self.running then
        wipe(self.queue)
        for _, l in ipairs(lines or {}) do self.queue[#self.queue + 1] = l end
    end
    self:RefreshApply()
end

function RV:ShowSuggestions()
    local rt = RT()
    local s = rt:Settings()
    local ev = rt:Evaluate()
    self.intro:SetText("Ticked changes are what Apply does. Untick anyone to leave them; right-click someone to keep them as they are for good.")
    self:Heading(("Changes from the rules (%d)"):format(#ev.suggestions))
    local changes = {}
    local now = GetTime and GetTime() or 0
    for _, sg in ipairs(ev.suggestions) do
        local full = sg.e.full
        local can = rt:CanMove(sg.e, sg.to)
        local on = can and self.ticked[full] ~= false
        -- just changed: not again until the roster shows it (or a minute passed)
        local p = self.pending[full]
        if p and (sg.e.rankIndex == p.to or now - p.at > self.PENDING_WAIT) then self.pending[full], p = nil, nil end
        if p then on = false end
        if on then changes[#changes + 1] = sg end
        self:Row(("%s: %s to %s  %s(%s)|r%s"):format(sg.e.short, sg.e.rank, RankName(sg.to), GRAY, sg.why, can and "" or (GRAY .. ", above what you may change|r")), {
            tick = on, enabled = can, onTick = function(v) RV.ticked[full] = v; RV:Refresh() end,
            menu = function() return { { text = sg.e.short, isTitle = true }, { text = "Keep as is (the rules skip them)", func = function() rt:SetKept(full, true) end } } end })
    end
    if #ev.suggestions == 0 then self:Row(GRAY .. (s.enabled and "Nobody to change." or "Off: the Guild Master turns it on under Auto-Rank Rules.") .. "|r") end
    self:Heading(("Quiet (%d)"):format(#ev.notices))
    for _, nt in ipairs(ev.notices) do self:Row(rt.NoticeLine(nt)) end
    if #ev.notices == 0 then self:Row(GRAY .. (s.quietDays and "Nobody quiet." or "Off: the Guild Master sets the days under Auto-Rank Rules.") .. "|r") end
    local kept = {}
    for _, e in ipairs(ns.Roster.members or {}) do if rt:Kept(e.full) then kept[#kept + 1] = e end end
    if #kept > 0 then
        self:Heading(("Kept as is (%d)"):format(#kept))
        for _, e in ipairs(kept) do
            self:Row(("%s (%s)"):format(e.short, e.rank), { button = { text = "Release", func = function() rt:SetKept(e.full, false) end } })
        end
    end
    self.queued = changes
    return (rt:LinesFor(changes))
end

function RV:ShowSelected()
    local rt = RT()
    self.intro:SetText("Tick members on Find (the boxes at the left of its rows while Rank Tools is open). Pick what to do with them, then Apply.")
    local list = {}
    for _, e in ipairs(ns.Roster.members or {}) do if self.selected[e.full] then list[#list + 1] = e end end
    table.sort(list, function(a, b) return a.short < b.short end)
    local act = self.action
    self:Heading(("Ticked (%d)"):format(#list))
    for _, e in ipairs(list) do
        local full = e.full
        self:Row(("%s  %s%s, level %d|r"):format(e.short, GRAY, e.rank, e.level or 0), { tick = true, onTick = function(on) RV:SetPicked(full, on) end })
    end
    if #list == 0 then self:Row(GRAY .. "Nobody ticked yet." .. "|r") end
    self:Tool("Tick All on Find", 128, function()
        local mine = rt:MyRank()
        for _, e in ipairs(ns.RosterView and ns.RosterView.lastList or {}) do if e.rankIndex > mine then RV.selected[e.full] = true end end
        RV:Refresh(); RV:FindChanged()
    end, "Ticks everyone Find shows right now (search and filter there first).")
    self:Tool("Untick All", 84, function() wipe(RV.selected); RV.action = nil; RV:Refresh(); RV:FindChanged() end)
    local setTo = self:Tool(act and act.kind == "rank" and ("Set Rank: " .. RankName(act.to)) or "Set Rank to...", 160, function(b)
        local items = { { text = "Set their rank to", isTitle = true } }
        for _, r in ipairs(ns.DB:GuildRanks()) do
            if r.index > rt:MyRank() then
                items[#items + 1] = { text = r.name, radio = true, checked = function() return RV.action and RV.action.kind == "rank" and RV.action.to == r.index end,
                    func = function() RV.action = { kind = "rank", to = r.index }; RV:Refresh() end }
            end
        end
        if #items == 1 then ns:Print(("Rank Tools: no rank below yours to give (your rank: %s)."):format(RankName(rt:MyRank()))) return end
        W.ShowMenu(b, items)
    end, "Any rank below your own, for everyone ticked. Then Apply.")
    setTo:SetEnabled(#list > 0)
    local kick = self:Tool(act and act.kind == "kick" and "Kick: chosen" or "Kick", 96, function()
        W.Confirm(("Kick %d member%s from the guild? Then click Apply."):format(#list, #list == 1 and "" or "s"), function()
            RV.action = { kind = "kick", members = list }; RV:Refresh()
        end)
    end, "Removes everyone ticked from the guild with the game's /gremove (after you click Apply).")
    kick:SetEnabled(#list > 0)
    local ban = self:Tool("Ban", 60, function()
        W.Prompt(("Ban %d member%s with all their characters, then kick them with Apply? Reason:"):format(#list, #list == 1 and "" or "s"), "", function(reason)
            local kickList, seen, failed = {}, {}, 0
            for _, e in ipairs(list) do
                if ns.Bans:Ban(e.full, reason) then
                    local root = ns.DB:RootOf(e.full)
                    for _, m in ipairs(ns.Roster.members or {}) do
                        if ns.DB:RootOf(m.full) == root and not seen[m.full] then seen[m.full] = true; kickList[#kickList + 1] = m end
                    end
                else failed = failed + 1 end
            end
            if failed > 0 then ns:Print(("Rank Tools: %d couldn't be banned (your rank, or the Guild Master)."):format(failed)) end
            RV.action = { kind = "kick", members = kickList }
            RV:Refresh()
        end, 200)
    end, "Bans the ticked players with all their characters (the ban list), then Apply kicks those in the guild.")
    ban:SetEnabled(#list > 0)
    self.queued = nil
    if not act then return {} end
    if act.kind == "kick" then return (rt:KickLines(act.members or list)) end
    local changes = {}
    for _, e in ipairs(list) do changes[#changes + 1] = { e = e, to = act.to } end
    self.queued = changes
    return (rt:LinesFor(changes))
end

function RV:ShowRules()
    local rt = RT()
    local s = rt:Settings()
    local peon = ns.Sync.PeonGuild and ns.Sync:PeonGuild()
    self.intro:SetText("The same rules as NGM Peon's dashboard: changed here or there, both follow. Only the Guild Master changes them." .. (peon and " Where NGM Peon posts its notices is set on its dashboard." or ""))
    local may = rt:MayEdit()
    self.promoteCheck:SetChecked(s.enabled)
    self.quietBtn:SetText(s.quietDays and (s.quietDays .. " days") or "Off")
    for _, b in ipairs({ self.mFrom, self.mTo, self.aLo, self.aHi, self.aTo }) do b.Update() end
    for _, w in ipairs({ self.promoteCheck, self.quietBtn }) do w:SetEnabled(may) end
    for _, w in ipairs(self.peonOnly) do w:SetShown(peon and true or false) end
    self.rowTop = 226
    self:Heading("Rules")
    local rules = rt:Rules()
    for _, r in ipairs(rules) do
        local text
        if r.kind == "alts" then
            text = ("Alts of mains on %s go on %s"):format(r.hi == r.lo and RankName(r.lo) or (RankName(r.hi) .. " to " .. RankName(r.lo)), RankName(r.to))
        else
            local parts = {}
            if r.days then parts[#parts + 1] = r.days .. "+ days" end
            if r.level then parts[#parts + 1] = "level " .. r.level .. "+" end
            if r.hours then parts[#parts + 1] = r.hours .. "+ Social Butterfly hours" end
            if r.link then parts[#parts + 1] = "linked" end
            text = ("%s up to %s  %s%s|r"):format(RankName(r.from), RankName(r.to), GRAY, #parts > 0 and table.concat(parts, ", ") or "no conditions")
        end
        self:Row(text, { button = may and { text = "Delete", func = function() rt:DeleteRule(r.id) end } or nil })
    end
    if #rules == 0 then self:Row(GRAY .. "No rules yet." .. "|r") end
    return {}
end

------------------------------------------------------------------------
-- Apply
------------------------------------------------------------------------
-- The button's macro: the next lines (set outside the click, outside combat)
function RV:SyncMacro()
    if not self.apply or (InCombatLockdown and InCombatLockdown()) then return end
    self.apply:SetAttribute("macrotext", table.concat(RT().PeekBatch(self.queue), "\n"))
end

-- 3.6.11: for 4 seconds after a click, say what the game answered (its error
-- text or system message), since the server may refuse a step without a word in chat.
local listenUntil = 0
local listening = false
function RV:ListenForReply()
    listenUntil = (GetTime and GetTime() or 0) + 4
    if listening then return end
    local function say(_, ...)
        if (GetTime and GetTime() or 0) > listenUntil then return end
        local msg
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if type(v) == "string" and v ~= "" and not v:match("^%d+$") then msg = v break end
        end
        if msg then ns:Print("Rank Tools: the game said: " .. msg) end
    end
    local a = ns:RegisterEvent("UI_ERROR_MESSAGE", say)
    local b = ns:RegisterEvent("CHAT_MSG_SYSTEM", say)
    listening = a or b
end

-- After a click ran its lines
function RV:Ran()
    -- 3.6.11: the lines may be reported as sent only if the button really held them
    local expected = table.concat(RT().PeekBatch(self.queue), "\n")
    if expected ~= "" and (self.heldText or "") ~= expected then
        ns:Print(("|cffff2020Rank Tools: nothing was sent: the button held %d characters, not the %d expected. Click Apply again.|r"):format(#(self.heldText or ""), #expected))
        self:SyncMacro()
        return
    end
    local ran = RT().TakeBatch(self.queue)
    if #ran == 0 then return end
    ns:Print(("Rank Tools: sent %s."):format(table.concat(ran, ", ")))
    self:ListenForReply()
    -- a moment before the next click, so these land before the next step
    self.waitUntil = (GetTime and GetTime() or 0) + self.CLICK_GAP
    if C_Timer then C_Timer.After(self.CLICK_GAP + 0.05, function() RV:RefreshApply() end) end
    -- the first click of a run: hold those members back until the roster shows them
    if not self.running then
        local now = GetTime and GetTime() or 0
        for _, c in ipairs(self.queued or {}) do self.pending[c.e.full] = { to = c.to, at = now } end
    end
    self.running = #self.queue > 0
    if not self.running then
        ns:Print("Rank Tools: all done.")
        if self.view == "selected" then self.action = nil end
        if ns.Roster.Request then ns.Roster:Request() end
    end
    self:RefreshApply()
end

function RV:Stop()
    self.running = false
    self.action = nil
    wipe(self.queue)
    self:Refresh()
end

function RV:Clicks()
    local q, n = {}, 0
    for i, l in ipairs(self.queue) do q[i] = l end
    while #q > 0 do RT().TakeBatch(q); n = n + 1 end
    return n
end

function RV:RefreshApply()
    local left = #self.queue
    local clicks = self:Clicks()
    local waiting = self.waitUntil and (GetTime and GetTime() or 0) < self.waitUntil
    if self.apply and not (InCombatLockdown and InCombatLockdown()) then
        self.apply:SetText(waiting and "Wait..." or left > 0 and ("Apply %d change%s (%d click%s)"):format(left, left == 1 and "" or "s", clicks, clicks == 1 and "" or "s") or "Apply")
        self.apply:SetEnabled(left > 0 and not waiting)
        self:SyncMacro()
    end
    self.status:SetText(self.running and ("%sStill to send: %d (keep clicking Apply).|r"):format(GOLD, left)
        or left > 0 and ("%d change%s ready."):format(left, left == 1 and "" or "s")
        or (GRAY .. (self.view == "selected" and "Tick members, then pick Set Rank, Kick or Ban." or "Nothing to apply.") .. "|r"))
    self.clear:SetShown(self.running)
end
