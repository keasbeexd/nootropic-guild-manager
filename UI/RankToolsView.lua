--[[
    Nootropic Guild Manager - Rank Tools window (3.5, docs/RANKS.md)
    Three views: Suggestions (what the auto-rank rules say, and quiet
    members' notices), Selected members (any rank, kick or ban for many at
    once, starting from Find's list) and Rules (the auto-rank rules and
    settings, shared with NGM Peon; the officer channel lives on NGM Peon
    only). Every change goes out through the game's own slash commands in a
    secure macro button the player clicks (Services/RankTools.lua): Apply
    sends up to 10 lines a click and says how many clicks are left.
]]
local _, ns = ...
local W = ns.Widgets
local RV = {}
ns.RankToolsView = RV

local WIDTH, HEIGHT, ROW_H = 620, 560, 22
local GOLD, GRAY = "|cffffd100", "|cff9d9d9d"

RV.view = "suggestions"
RV.ticked = {}     -- [full] = true (Suggestions)
RV.selected = {}   -- [full] = true (Selected members)
RV.queue = {}      -- macro lines still to run
RV.target = nil    -- rank index for Set rank to

local RT = function() return ns.RankTools end

local function RankName(i)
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

    -- the three views
    self.tabs = {}
    local x = 16
    for _, t in ipairs({ { "suggestions", "Suggestions" }, { "selected", "Selected Members" }, { "rules", "Auto-Rank Rules" } }) do
        local b = W.Button(f, t[2], 150, 22, "alt")
        b:SetPoint("TOPLEFT", x, -30)
        b:SetScript("OnClick", function() RV.view = t[1]; RV:Refresh() end)
        self.tabs[t[1]] = b
        x = x + 156
    end

    self.intro = f:CreateFontString(nil, "OVERLAY", "NGMFontDimSmall")
    self.intro:SetPoint("TOPLEFT", 18, -60)
    self.intro:SetPoint("RIGHT", -18, 0)
    self.intro:SetJustifyH("LEFT")

    -- the list
    local scroll = W.TryCreate("ScrollFrame", nil, f, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -96)
    scroll:SetPoint("BOTTOMRIGHT", -32, 92)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 50, 10)
    scroll:SetScrollChild(content)
    self.content, self.rows, self.widgets = content, {}, {}

    -- the view's own buttons (above the Apply bar)
    self.tools = CreateFrame("Frame", nil, f)
    self.tools:SetPoint("BOTTOMLEFT", 14, 56)
    self.tools:SetPoint("BOTTOMRIGHT", -14, 56)
    self.tools:SetHeight(28)

    -- Apply: a secure button over a normal one (W.SecureOverlay)
    self.status = f:CreateFontString(nil, "OVERLAY", "NGMFontTextSmall")
    self.status:SetPoint("BOTTOMLEFT", 18, 22)
    self.status:SetPoint("RIGHT", -230, 0)
    self.status:SetJustifyH("LEFT")
    self.apply = W.Button(f, "Apply", 200, 26)
    self.apply:SetPoint("BOTTOMRIGHT", -16, 16)
    W.Tooltip(self.apply, "Apply", "Runs the next changes (up to 10 a click) with the game's own /gpromote, /gdemote and /gremove. Click again until none are left.")
    self.secure = W.SecureOverlay(self.apply, {
        macro = function() return table.concat(RT().PeekBatch(RV.queue), "\n") end,
        post = function() RV:Ran() end,
    })
    self.cancel = W.Button(f, "Clear", 70, 26, "alt")
    self.cancel:SetPoint("RIGHT", self.apply, "LEFT", -6, 0)
    self.cancel:SetScript("OnClick", function() wipe(RV.queue); RV:Refresh() end)

    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function() f:Hide() end) -- never in combat
    ns:On("RANKS_CHANGED", function() if f:IsShown() then ns.Debounce("rankview", 0.3, function() RV:Refresh() end) end end)
    ns:On("ROSTER_UPDATED", function() if f:IsShown() then ns.Debounce("rankview", 0.5, function() RV:Refresh() end) end end)
    f:SetScript("OnShow", function() RV:Refresh(); RV:FindChanged() end)
    f:SetScript("OnHide", function() RV:FindChanged() end)
    return f
end

-- While Rank Tools is open, Find's rows have tick boxes (UI/RosterView.lua)
function RV:Picking() return self.frame ~= nil and self.frame:IsShown() end

function RV:FindChanged()
    if ns.RosterView and ns.RosterView.PickingChanged then ns.RosterView:PickingChanged() end
end

-- Ticked or unticked, on Find or here
function RV:SetPicked(full, on)
    self.selected[full] = on and true or nil
    if on and self.view ~= "selected" then self.view = "selected" end
    self:Refresh()
    self:FindChanged()
end

function RV:Open(view)
    if not RT():MayUse() then ns:Print("Only ranks the Guild Master allows (Permissions: Use the rank tools).") return end
    if InCombatLockdown and InCombatLockdown() then ns:Print("Not in combat.") return end
    self:Build()
    if view then self.view = view end
    -- beside the main window the first time, so Find stays in view for ticking
    local main = ns.UI and ns.UI.frame
    if not self.placed and main and main:IsShown() then
        self.placed = true
        self.frame:ClearAllPoints()
        self.frame:SetPoint("TOPLEFT", main, "TOPRIGHT", 40, 0)
    end
    self.frame:Show()
    self:Refresh()
end

------------------------------------------------------------------------
-- Rows and small widgets (rebuilt for each view)
------------------------------------------------------------------------
local function Clear(self)
    for _, r in ipairs(self.rows) do r:Hide() end
    for _, w in ipairs(self.widgets) do w:Hide() end
    for _, b in ipairs(self.toolButtons or {}) do b:Hide() end
    self.used, self.toolsUsed = 0, 0
end

-- A row: optional tick, text, optional right-click menu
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
        r.Text:SetPoint("LEFT", 28, 0)
        r.Text:SetPoint("RIGHT", -6, 0)
        r.Text:SetJustifyH("LEFT")
        r.Text:SetWordWrap(false)
        if ns.Gamepad then ns.Gamepad:Menu(r) end
        self.rows[self.used] = r
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(self.used - 1) * ROW_H)
    r:SetPoint("RIGHT", self.content, "RIGHT", 0, 0)
    r.Text:SetText(text)
    r.Tick:SetShown(opts and opts.tick ~= nil)
    if opts and opts.tick ~= nil then
        r.Tick:SetChecked(opts.tick)
        r.Tick:SetScript("OnClick", function(b) if opts.onTick then opts.onTick(b:GetChecked()) end end)
        r.Text:SetPoint("LEFT", 28, 0)
    else
        r.Text:SetPoint("LEFT", 6, 0)
    end
    r:SetScript("OnClick", function(_, button)
        if button == "RightButton" and opts and opts.menu then W.ShowMenu(r, opts.menu())
        elseif opts and opts.tick ~= nil then r.Tick:Click() end
    end)
    r:Show()
    return r
end

function RV:Heading(text) return self:Row(GOLD .. text .. "|r") end

-- A button in the view's tool bar, left to right
function RV:Tool(text, width, onClick, tip)
    self.toolX = self.toolX or 0
    self.toolButtons = self.toolButtons or {}
    self.toolsUsed = (self.toolsUsed or 0) + 1
    local b = self.toolButtons[self.toolsUsed]
    if not b then
        b = W.Button(self.tools, "", width, 22, "alt")
        -- hooked, so the theme's own hover look stays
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

local function Num(box)
    local s = (box:GetText() or ""):gsub("%s", "")
    if s == "" then return nil end
    return tonumber(s) or false
end

------------------------------------------------------------------------
-- The views
------------------------------------------------------------------------
function RV:Refresh()
    if not (self.frame and self.frame:IsShown()) then return end
    Clear(self)
    self.toolX = 0
    for key, b in pairs(self.tabs) do b:SetEnabled(key ~= self.view) end
    local n = 0
    for _ in pairs(self.selected) do n = n + 1 end
    self.tabs.selected:SetText(n > 0 and ("Selected Members (%d)"):format(n) or "Selected Members")
    if self.view == "selected" then self:ShowSelected()
    elseif self.view == "rules" then self:ShowRules()
    else self:ShowSuggestions() end
    self.content:SetHeight(math.max(10, self.used * ROW_H))
    self:RefreshApply()
end

function RV:ShowSuggestions()
    local rt = RT()
    local s = rt:Settings()
    local ev = rt:Evaluate()
    self.intro:SetText(s.enabled and "What the auto-rank rules say now. Tick who to change, then Prepare and Apply. Right-click someone to keep them as they are."
        or "Promotions are off (Auto-Rank Rules). Quiet members are still listed when that's on.")
    self:Heading(("Changes (%d)"):format(#ev.suggestions))
    for _, sg in ipairs(ev.suggestions) do
        local full = sg.e.full
        if self.ticked[full] == nil then self.ticked[full] = true end
        local can = rt:CanMove(sg.e, sg.to)
        local text = ("%s: %s -> %s%s  %s(%s)|r"):format(sg.e.short, sg.e.rank, RankName(sg.to), can and "" or (GRAY .. " (above what you may change)|r"), GRAY, sg.why)
        self:Row(text, { tick = can and self.ticked[full] or false, onTick = function(on) RV.ticked[full] = on end,
            menu = function() return { { text = sg.e.short, isTitle = true }, { text = "Keep as is (the rules skip them)", func = function() rt:SetKept(full, true) end } } end })
    end
    if #ev.suggestions == 0 then self:Row(GRAY .. "Nobody to change." .. "|r") end
    self:Heading(("Quiet (%d)"):format(#ev.notices))
    for _, n in ipairs(ev.notices) do self:Row(rt.NoticeLine(n)) end
    if #ev.notices == 0 then self:Row(GRAY .. "Nobody quiet." .. "|r") end
    -- kept as is
    local kept = {}
    for _, e in ipairs(ns.Roster.members or {}) do if rt:Kept(e.full) then kept[#kept + 1] = e end end
    if #kept > 0 then
        self:Heading(("Kept as is (%d)"):format(#kept))
        for _, e in ipairs(kept) do
            self:Row(("%s (%s)"):format(e.short, e.rank), { menu = function() return { { text = e.short, isTitle = true }, { text = "Stop keeping as is", func = function() rt:SetKept(e.full, false) end } } end })
        end
    end
    self:Tool("Prepare Ticked", 130, function()
        local changes = {}
        for _, sg in ipairs(ev.suggestions) do if RV.ticked[sg.e.full] and rt:CanMove(sg.e, sg.to) then changes[#changes + 1] = sg end end
        RV:Prepare(rt:LinesFor(changes))
    end, "Lines up the ticked changes for Apply.")
end

function RV:ShowSelected()
    local rt = RT()
    self.intro:SetText("Tick members on Find (the boxes at the left of each row while Rank Tools is open), or tick everyone Find shows. Then set a rank, kick or ban.")
    local list = {}
    for _, e in ipairs(ns.Roster.members or {}) do if self.selected[e.full] then list[#list + 1] = e end end
    table.sort(list, function(a, b) return a.short < b.short end)
    self:Heading(("Members (%d)"):format(#list))
    for _, e in ipairs(list) do
        local full = e.full
        self:Row(("%s  %s%s, level %d|r"):format(e.short, GRAY, e.rank, e.level or 0), { tick = true, onTick = function(on) RV:SetPicked(full, on) end })
    end
    if #list == 0 then self:Row(GRAY .. "Nobody ticked yet: tick them on Find." .. "|r") end
    local function Ticked() return list end
    self:Tool("Tick All on Find", 130, function()
        local find = ns.RosterView and ns.RosterView.lastList or {}
        local mine = rt:MyRank()
        for _, e in ipairs(find) do if e.rankIndex > mine then RV.selected[e.full] = true end end
        RV:Refresh()
        RV:FindChanged()
    end, "Ticks everyone Find shows right now (search and filter there first).")
    self:Tool("Untick All", 90, function() wipe(RV.selected); RV:Refresh(); RV:FindChanged() end)
    local setTo = self:Tool(self.target and ("Set Rank to: " .. RankName(self.target)) or "Set Rank to...", 170, function(b)
        local items = { { text = "Set rank to", isTitle = true } }
        if #Ticked() == 0 then ns:Print("Rank Tools: tick someone first.") return end
        for _, r in ipairs(ns.DB:GuildRanks()) do
            if r.index > rt:MyRank() then
                items[#items + 1] = { text = r.name, func = function()
                    RV.target = r.index
                    local changes = {}
                    for _, e in ipairs(Ticked()) do changes[#changes + 1] = { e = e, to = r.index } end
                    RV:Prepare(rt:LinesFor(changes))
                end }
            end
        end
        if #items == 1 then ns:Print(("Rank Tools: no rank below yours to give (your rank: %s)."):format(RankName(rt:MyRank()))) return end
        W.ShowMenu(b, items)
    end, "Any rank below your own, for everyone ticked.")
    setTo:SetEnabled(#list > 0)
    self:Tool("Kick", 60, function()
        local who = Ticked()
        if #who == 0 then return end
        W.Confirm(("Kick %d member%s from the guild?"):format(#who, #who == 1 and "" or "s"), function() RV:Prepare(rt:KickLines(who)) end)
    end, "Removes everyone ticked from the guild (the game's /gremove).")
    self:Tool("Ban", 60, function()
        local who = Ticked()
        if #who == 0 then return end
        W.Prompt(("Ban %d member%s (with all their characters), then kick them? Reason:"):format(#who, #who == 1 and "" or "s"), "", function(reason)
            local kick, failed = {}, 0
            for _, e in ipairs(who) do
                local ok = ns.Bans:Ban(e.full, reason)
                if ok then
                    local root = ns.DB:RootOf(e.full)
                    for _, m in ipairs(ns.Roster.members or {}) do
                        if ns.DB:RootOf(m.full) == root then kick[m.full] = m end
                    end
                else failed = failed + 1 end
            end
            local list2 = {}
            for _, m in pairs(kick) do list2[#list2 + 1] = m end
            if failed > 0 then ns:Print(("%d couldn't be banned (your rank, or the Guild Master)."):format(failed)) end
            RV:Prepare(rt:KickLines(list2))
        end, 200)
    end, "Bans the ticked players with all their characters (the ban list), then lines up kicking those in the guild.")
end

function RV:ShowRules()
    local rt = RT()
    local may = rt:MayUse()
    local s = rt:Settings()
    local peon = ns.Sync.PeonGuild and ns.Sync:PeonGuild()
    self.intro:SetText("The same rules as NGM Peon's dashboard: changed here or there, both follow." .. (peon and " Where NGM Peon posts its notices is set on its dashboard." or ""))
    self:Heading("Settings")
    self:Row("Suggest promotions (the rules below)", { tick = s.enabled, onTick = function(on)
        local ok, err = rt:SaveSettings(on, rt:Settings().quietDays)
        if not ok and err then ns:Print(err) end
    end })
    self:Row(("List quiet members after %s days%s"):format(s.quietDays and tostring(s.quietDays) or "-", s.quietDays and "" or " (off)"), {
        menu = function()
            local items = { { text = "Quiet members", isTitle = true } }
            for _, d in ipairs({ 0, 7, 14, 21, 30, 45, 60, 90 }) do
                items[#items + 1] = { text = d == 0 and "Off" or (d .. " days"), radio = true, checked = function() return (rt:Settings().quietDays or 0) == d end,
                    func = function() local ok, err = rt:SaveSettings(rt:Settings().enabled, d > 0 and d or nil) if not ok and err then ns:Print(err) end end }
            end
            return items
        end })
    self:Heading("Rules")
    local rules = rt:Rules()
    for _, r in ipairs(rules) do
        local text
        if r.kind == "alts" then
            text = ("Alts of mains on %s -> %s"):format(r.hi == r.lo and RankName(r.hi) or (RankName(r.hi) .. " to " .. RankName(r.lo)), RankName(r.to))
        else
            local parts = {}
            if r.days then parts[#parts + 1] = r.days .. "+ days in the guild" end
            if r.level then parts[#parts + 1] = "level " .. r.level .. "+" end
            if r.hours then parts[#parts + 1] = r.hours .. "+ Social Butterfly hours (30 days)" end
            if r.link then parts[#parts + 1] = "linked to Discord" end
            text = ("%s -> %s  %s%s|r"):format(RankName(r.from), RankName(r.to), GRAY, #parts > 0 and table.concat(parts, ", ") or "no conditions")
        end
        self:Row(text, { menu = may and function() return { { text = "Rule", isTitle = true }, { text = "Delete", func = function() rt:DeleteRule(r.id) end } } end or nil })
    end
    if #rules == 0 then self:Row(GRAY .. "No rules yet." .. "|r") end
    self:Row(GRAY .. "Right-click a rule to delete it." .. "|r")
    if not may then return end
    -- adding rules
    self:Tool("Add Member Rule...", 150, function(b) RV:AddMemberRule(b) end, "Someone on one rank goes to a higher one after days in the guild, a level" .. (peon and ", Social Butterfly hours or being linked (NGM Peon judges those)." or "."))
    self:Tool("Add Alts Rule...", 140, function(b) RV:AddAltsRule(b) end, "Alts whose main is on one of a run of ranks go on a rank.")
end

-- Picking ranks through menus, one after the other
local function PickRank(owner, title, after, filter)
    local items = { { text = title, isTitle = true } }
    for _, r in ipairs(ns.DB:GuildRanks()) do
        if not filter or filter(r.index) then items[#items + 1] = { text = r.name, func = function() after(r.index) end } end
    end
    W.ShowMenu(owner, items)
end

function RV:AddMemberRule(owner)
    local rt = RT()
    PickRank(owner, "From rank", function(from)
        PickRank(owner, "To rank (higher)", function(to)
            W.Prompt("Days in the guild (empty: any):", "", function(days)
                W.Prompt("Level (empty: any):", "", function(level)
                    local r = { kind = "members", from = from, to = to, days = tonumber(days), level = tonumber(level), link = false }
                    local ok, err = rt:AddRule(r)
                    if not ok and err then ns:Print(err) end
                end, 3)
            end, 3)
        end, function(i) return i < from and i ~= 0 end)
    end, function(i) return i ~= 0 end)
end

function RV:AddAltsRule(owner)
    local rt = RT()
    PickRank(owner, "Alts of mains from rank (highest)", function(hi)
        PickRank(owner, "to rank (lowest)", function(lo)
            PickRank(owner, "Go on rank", function(to)
                local ok, err = rt:AddRule({ kind = "alts", hi = hi, lo = lo, to = to })
                if not ok and err then ns:Print(err) end
            end, function(i) return i ~= 0 end)
        end, function(i) return i >= hi end)
    end)
end

------------------------------------------------------------------------
-- Apply
------------------------------------------------------------------------
function RV:Prepare(lines, skipped)
    wipe(self.queue)
    for _, l in ipairs(lines) do self.queue[#self.queue + 1] = l end
    if skipped and skipped > 0 then ns:Print(("Rank Tools: %d left out: above what your rank may change (your rank: %s)."):format(skipped, RankName(RT():MyRank()))) end
    if #self.queue > 0 then
        ns:Print(("Rank Tools: %d change%s lined up. Click Apply (%d click%s)."):format(#self.queue, #self.queue == 1 and "" or "s", self:Clicks(), self:Clicks() == 1 and "" or "s"))
    elseif not (skipped and skipped > 0) then
        ns:Print("Rank Tools: nothing to change.")
    end
    if not self.secure then ns:Print("|cffff2020Rank Tools: the game gave no secure button, so Apply can't run.|r") end
    self:RefreshApply()
end

-- After a click ran its lines
function RV:Ran()
    local ran = RT().TakeBatch(self.queue)
    if #ran > 0 then ns:Print(("Rank Tools: sent %s."):format(table.concat(ran, ", "))) end
    self:RefreshApply()
    if #self.queue == 0 then
        ns:Print("Rank Tools: all done.")
        if ns.Roster.Request then ns.Roster:Request() end
    end
end

function RV:Clicks()
    local q, n = {}, 0
    for i, l in ipairs(self.queue) do q[i] = l end
    while #q > 0 do RT().TakeBatch(q); n = n + 1 end
    return n
end

function RV:RefreshApply()
    if not self.apply then return end
    local left = #self.queue
    local clicks = self:Clicks()
    self.apply:SetText(left > 0 and ("Apply (%d click%s left)"):format(clicks, clicks == 1 and "" or "s") or "Apply")
    self.apply:SetEnabled(left > 0)
    if self.secure and self.secure.Update then self.secure.Update() end
    self.status:SetText(left > 0 and ("%d change%s lined up, up to 10 a click."):format(left, left == 1 and "" or "s")
        or (GRAY .. "Nothing lined up." .. "|r"))
    self.cancel:SetShown(left > 0)
end
